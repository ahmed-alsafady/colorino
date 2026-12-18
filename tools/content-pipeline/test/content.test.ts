import { cpSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { CONTENT_DIR } from '../src/paths.js';
import { findIllustrationDirs, validateIllustrationDir } from '../src/validate-illustration.js';
import { checkCatalog } from '../src/catalog.js';
import { validator } from '../src/schemas.js';

const copy = (id: string) => {
  const dir = path.join(mkdtempSync(path.join(os.tmpdir(), 'colorino-')), id);
  cpSync(path.join(CONTENT_DIR, id), dir, { recursive: true });
  return dir;
};
const editManifest = (dir: string, edit: (m: any) => void) => {
  const file = path.join(dir, 'manifest.json');
  const m = JSON.parse(readFileSync(file, 'utf8'));
  edit(m);
  writeFileSync(file, JSON.stringify(m));
};
const codes = (dir: string, previous?: string) => validateIllustrationDir(dir, previous).issues.errors.map((e) => e.code);

describe('content/illustrations', () => {
  const dirs = findIllustrationDirs(CONTENT_DIR);

  it('contains the dinosaur, the stress page and the starter pages', () => {
    const ids = dirs.map((d) => path.basename(d));
    expect(ids).toEqual(expect.arrayContaining(['dinosaur_001', 'stress_001', 'cat_001', 'rocket_001']));
    expect(ids.length).toBeGreaterThanOrEqual(27);
  });

  it.each(dirs.map((d) => [path.basename(d), d]))('%s passes validation', (_name, dir) => {
    expect(validateIllustrationDir(dir).issues.errors).toEqual([]);
  });

  it('dinosaur_001 has the regions Milestone 01 asks for, plus belly and spots', () => {
    const report = validateIllustrationDir(path.join(CONTENT_DIR, 'dinosaur_001'));
    expect(report.document?.regions.map((r) => r.id)).toEqual(['tail', 'body', 'belly', 'spots', 'feet', 'head', 'eyes']);
    expect(report.document?.regions.find((r) => r.id === 'body')?.subpaths).toHaveLength(3);
  });

  it('stress_001 triggers the tiny and thin warnings', () => {
    const warnings = validateIllustrationDir(path.join(CONTENT_DIR, 'stress_001')).issues.warnings;
    expect(warnings.filter((w) => w.code === 'region.tiny').map((w) => w.where)).toEqual(['tiny', 'thin']);
    expect(warnings.filter((w) => w.code === 'region.thin').map((w) => w.where)).toEqual(['tiny', 'thin']);
  });
});

describe('manifest cross-checks', () => {
  it('detects a changed SVG through the hash', () => {
    const dir = copy('dinosaur_001');
    const svg = path.join(dir, 'dinosaur_001.svg');
    writeFileSync(svg, readFileSync(svg, 'utf8').replace('<title>Friendly Dinosaur</title>', '<title>Changed</title>'));
    expect(codes(dir)).toContain('manifest.sha256_mismatch');
  });

  it('detects id, version and viewBox mismatches', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      m.illustration_id = 'dinosaur_002';
      m.version = 2;
      m.view_box = [0, 0, 1200, 1700];
    });
    expect(codes(dir)).toEqual(expect.arrayContaining(['manifest.id_mismatch', 'manifest.version_mismatch', 'manifest.view_box_mismatch']));
  });

  it('detects regions missing on either side and duplicates', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      m.regions = m.regions.filter((r: any) => r.id !== 'tail');
      m.regions.push({ ...m.regions[0], id: 'wings' }, { ...m.regions[0] });
    });
    expect(codes(dir)).toEqual(
      expect.arrayContaining(['manifest.region_missing_in_manifest', 'manifest.region_missing_in_svg', 'manifest.duplicate_region']),
    );
  });

  it('requires both English and Arabic labels', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      m.regions[0].label.ar = '';
    });
    expect(codes(dir)).toContain('manifest.schema');
  });

  it('flags a region that disappeared since the previous version', () => {
    const previous = copy('dinosaur_001');
    const dir = copy('dinosaur_001');
    editManifest(previous, (m) => {
      m.regions.push({ id: 'wings', default_color: '#FFFFFF', label: { en: 'Wings', ar: 'الأجنحة' } });
    });
    expect(codes(dir, path.join(previous, 'manifest.json'))).toContain('manifest.region_removed');
    editManifest(dir, (m) => {
      m.retired_regions = ['wings'];
    });
    expect(codes(dir, path.join(previous, 'manifest.json'))).not.toContain('manifest.region_removed');
  });

  it('requires a version bump when the SVG changes', () => {
    const previous = copy('dinosaur_001');
    editManifest(previous, (m) => {
      m.svg_sha256 = '0'.repeat(64);
    });
    const dir = copy('dinosaur_001');
    expect(codes(dir, path.join(previous, 'manifest.json'))).toContain('manifest.version_not_incremented');
  });
});

describe('color ideas (spec §13.1)', () => {
  const warnings = (dir: string) => validateIllustrationDir(dir).issues.warnings.map((w) => w.code);

  it('accepts a page with a color idea for every region and the background', () => {
    const dir = copy('dinosaur_001');
    expect(codes(dir)).toEqual([]);
    expect(warnings(dir)).not.toContain('manifest.suggestions_incomplete');
  });

  it('accepts a page with no color ideas at all', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      for (const r of m.regions) delete r.suggested_color;
      delete m.suggested_background;
    });
    expect(codes(dir)).toEqual([]);
    expect(warnings(dir)).not.toContain('manifest.suggestions_incomplete');
  });

  it('warns when only some regions have one', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      delete m.regions[2].suggested_color;
    });
    expect(codes(dir)).toEqual([]);
    expect(warnings(dir)).toContain('manifest.suggestions_incomplete');
  });

  it('rejects a color that is not #RRGGBB', () => {
    const dir = copy('dinosaur_001');
    editManifest(dir, (m) => {
      m.regions[0].suggested_color = 'green';
    });
    expect(codes(dir)).toContain('manifest.schema');
    const bg = copy('dinosaur_001');
    editManifest(bg, (m) => {
      m.suggested_background = '#12345';
    });
    expect(codes(bg)).toContain('manifest.schema');
  });
});

describe('content/catalog.json', () => {
  const catalog = JSON.parse(readFileSync(path.join(CONTENT_DIR, '..', 'catalog.json'), 'utf8'));
  const installed = new Set(findIllustrationDirs(CONTENT_DIR).map((d) => path.basename(d)));

  it('matches the catalog schema', () => {
    const validate = validator('catalog-v1');
    expect(validate(catalog), JSON.stringify(validate.errors)).toBe(true);
  });

  it('gives every child page a color idea for each region', () => {
    const pages: string[] = catalog.books.flatMap((b: { pages: string[] }) => b.pages);
    for (const page of pages) {
      const m = JSON.parse(readFileSync(path.join(CONTENT_DIR, page, 'manifest.json'), 'utf8'));
      const missing = m.regions.filter((r: { suggested_color?: string }) => !r.suggested_color).map((r: { id: string }) => r.id);
      expect(missing, page).toEqual([]);
    }
  });

  it('has unique book ids, and every page is an installed illustration in one book only', () => {
    const bookIds = catalog.books.map((b: { book_id: string }) => b.book_id);
    expect(new Set(bookIds).size).toBe(bookIds.length);
    const pages: string[] = catalog.books.flatMap((b: { pages: string[] }) => b.pages);
    expect(new Set(pages).size).toBe(pages.length);
    for (const page of pages) expect(installed.has(page), page).toBe(true);
  });

  it('follows the catalog rules (spec/catalog-v1.md §2)', () => {
    expect(checkCatalog(catalog)).toEqual([]);
  });

  it('marks every pack as sample art while the repository is public (ADR 013)', () => {
    for (const pack of catalog.packs) expect(pack.sample, pack.pack_id).toBe(true);
    for (const book of catalog.books.filter((b: { pack?: string }) => b.pack)) {
      for (const page of book.pages) {
        const manifest = JSON.parse(readFileSync(path.join(CONTENT_DIR, page, 'manifest.json'), 'utf8'));
        expect(manifest.license.notes, page).toMatch(/SAMPLE art/);
      }
    }
  });

  it('never lists the engine stress page', () => {
    expect(catalog.books.flatMap((b: { pages: string[] }) => b.pages)).not.toContain('stress_001');
  });

  it('lists every child page that is installed', () => {
    const pages = new Set(catalog.books.flatMap((b: { pages: string[] }) => b.pages));
    for (const id of installed) if (id !== 'stress_001') expect(pages.has(id), id).toBe(true);
  });
});
