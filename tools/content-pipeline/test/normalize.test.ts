import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { formatNumber, normalizePathData, normalizeSvg } from '../src/normalize/normalize.js';
import { validateProfileSvg } from '../src/profile/validate-svg.js';
import { buildHitRegion, hitTestExact } from '../src/geometry/hittest.js';
import { validateManifestSchema } from '../src/manifest/validate-manifest.js';
import { IssueList } from '../src/issues.js';
import { fixture } from './helpers.js';

describe('normalizePathData', () => {
  it('converts relative, H/V, S/T and arcs to absolute M/L/Q/C/Z', () => {
    const { d } = normalizePathData('m 10 10 h 20 v 20 s 5 5 10 0 t 10 0 a 5 5 0 0 1 -10 0 z', '');
    expect(d).toMatch(/^M 10 10 L 30 10 L 30 30 C /);
    expect(d).not.toMatch(/[a-zHVSTA]/);
    expect(validateProfileSvg(wrap(d)).issues.errors).toEqual([]);
  });

  it('closes open subpaths and says so', () => {
    expect(normalizePathData('M 0 0 L 10 0 L 10 10', '')).toEqual({ d: 'M 0 0 L 10 0 L 10 10 Z', closedOpenSubpaths: true });
  });

  it('rounds to three decimals without trailing zeros', () => {
    expect([1.23456, 2.5, -0.0001, 3].map(formatNumber)).toEqual(['1.235', '2.5', '0', '3']);
  });
});

function wrap(d: string): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" data-colorino-id="t" data-colorino-version="1"><g id="regions"><path id="a" fill-rule="nonzero" d="${d}"/></g><g id="lineart"/></svg>`;
}

describe('normalizeSvg on an editor export', () => {
  const result = normalizeSvg(readFileSync(fixture('svg', 'normalize', 'editor_export.svg'), 'utf8'), {
    illustrationId: 'scene_001',
    version: 1,
  });

  it('produces a profile-valid SVG', () => {
    expect(result.issues.errors).toEqual([]);
    expect(validateProfileSvg(result.svg!).issues.errors).toEqual([]);
  });

  it('keeps visible regions in order and drops hidden ones', () => {
    expect(result.manifest!.regions.map((r) => r.id)).toEqual(['sky', 'sun', 'hill', 'pond']);
  });

  it('applies group transforms and moves the viewBox origin to 0,0', () => {
    const doc = validateProfileSvg(result.svg!).document!;
    expect(doc.viewBox).toEqual({ width: 200, height: 200 });
    const regions = doc.regions.map((r) => buildHitRegion(r.id, r.fillRule, r.subpaths));
    expect(hitTestExact(regions, { x: 160, y: 30 })).toBe('sun');
    expect(hitTestExact(regions, { x: 20, y: 140 })).toBe('hill');
    expect(hitTestExact(regions, { x: 70, y: 120 })).toBeNull(); // the hill's evenodd hole
    expect(hitTestExact(regions, { x: 80, y: 160 })).toBe('pond');
  });

  it('asks for Arabic labels instead of inventing them', () => {
    expect(result.issues.warnings.filter((w) => w.code === 'normalize.translation_needed')).toHaveLength(4);
    expect(validateManifestSchema(result.manifest, new IssueList())).toBeNull();
  });

  it('keeps labels from an existing manifest', () => {
    const previous = {
      ...result.manifest!,
      title: { en: 'Scene', ar: 'مشهد' },
      regions: result.manifest!.regions.map((r) => ({ ...r, label: { en: r.label.en, ar: 'نص' } })),
    };
    const again = normalizeSvg(readFileSync(fixture('svg', 'normalize', 'editor_export.svg'), 'utf8'), {
      illustrationId: 'scene_001',
      version: 2,
      previousManifest: previous,
    });
    expect(again.issues.warnings).toEqual([]);
    expect(validateManifestSchema(again.manifest, new IssueList())).not.toBeNull();
  });
});

describe('normalizeSvg color ideas', () => {
  it('keeps suggested colors and the suggested page background from an existing manifest', () => {
    const first = normalizeSvg(readFileSync(fixture('svg', 'normalize', 'editor_export.svg'), 'utf8'), { illustrationId: 'scene_001', version: 1 });
    const previous = {
      ...first.manifest!,
      regions: first.manifest!.regions.map((r) => ({ ...r, suggested_color: '#9BD770' })),
      suggested_background: '#A9DDF5',
    };
    const again = normalizeSvg(readFileSync(fixture('svg', 'normalize', 'editor_export.svg'), 'utf8'), {
      illustrationId: 'scene_001',
      version: 2,
      previousManifest: previous,
    });
    expect(again.manifest!.suggested_background).toBe('#A9DDF5');
    expect(again.manifest!.regions.every((r) => r.suggested_color === '#9BD770')).toBe(true);
  });
});

describe('normalizeSvg refusals', () => {
  it('refuses stroked line art', () => {
    const r = normalizeSvg(readFileSync(fixture('svg', 'normalize', 'stroked_lineart.svg'), 'utf8'), { illustrationId: 'box_001', version: 1 });
    expect(r.svg).toBeUndefined();
    expect(r.issues.errors.map((e) => e.code)).toContain('normalize.stroke_needs_expansion');
  });

  it('refuses entity declarations even in editor files', () => {
    const r = normalizeSvg('<!DOCTYPE svg [<!ENTITY a "b">]><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"/>', { illustrationId: 'x', version: 1 });
    expect(r.issues.errors.map((e) => e.code)).toContain('xml.doctype');
  });

  it('refuses files without regions and lineart groups', () => {
    const r = normalizeSvg('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><rect width="1" height="1"/></svg>', { illustrationId: 'x', version: 1 });
    expect(r.issues.errors.map((e) => e.code)).toContain('normalize.groups_missing');
  });
});
