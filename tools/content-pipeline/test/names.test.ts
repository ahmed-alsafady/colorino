import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { checkName, lineCandidates, matchForm } from '../src/names/name-rules.js';
import { bendPoint, bentBox, layoutBalloons, layoutName, type BalloonParams, type Box, type CandidateLine, type InkBox, type LayoutParams } from '../src/names/layout.js';
import { checkFreeNames, checkTemplateDir, loadBlocklist, NAMES_DIR, templateDirs, type NameTemplate } from '../src/names/templates.js';
import { fixture, readJson } from './helpers.js';

interface RulesFixture {
  cases: Array<{ name: string; input: string; names: 1 | 2; expect: { name: string; script: string; letters: number } | { error: string } }>;
}

interface LayoutFixture {
  cases: Array<{
    name: string;
    box: Box;
    params: LayoutParams;
    candidates: CandidateLine[][];
    expect: { candidate: number; lines: string[]; scale: number; origins: Array<[number, number]> } | { error: string };
  }>;
}

const blocklist = loadBlocklist();

describe('name rules (spec/fixtures/names/rules.json)', () => {
  for (const c of readJson<RulesFixture>(fixture('names', 'rules.json')).cases) {
    it(c.name, () => {
      const r = checkName(c.input, c.names, blocklist);
      expect(r.ok ? { name: r.name, script: r.script, letters: r.letters } : { error: r.code }).toEqual(c.expect);
    });
  }

  it('every blocklist word is already in match form', () => {
    for (const w of blocklist) expect(matchForm(w), w).toBe(w);
  });

  it('line candidates break at spaces (dropped) and hyphens (kept)', () => {
    expect(lineCandidates('Dima')).toEqual([['Dima']]);
    expect(lineCandidates('Anna-Lena Sophie')).toEqual([['Anna-Lena Sophie'], ['Anna-', 'Lena Sophie'], ['Anna-Lena', 'Sophie']]);
  });
});

describe('name layout (spec/fixtures/names/layout.json)', () => {
  for (const c of readJson<LayoutFixture>(fixture('names', 'layout.json')).cases) {
    it(c.name, () => {
      const r = layoutName(c.candidates, c.box, c.params);
      if ('error' in c.expect) {
        expect(r).toEqual({ ok: false, code: c.expect.error });
        return;
      }
      const want = c.expect;
      expect(r.ok).toBe(true);
      if (!r.ok) return;
      expect(r.candidate).toBe(want.candidate);
      expect(r.lines).toEqual(want.lines);
      expect(r.scale).toBeCloseTo(want.scale, 6);
      r.origins.forEach((o, i) => {
        expect(o[0]).toBeCloseTo(want.origins[i]![0], 6);
        expect(o[1]).toBeCloseTo(want.origins[i]![1], 6);
      });
    });
  }

  it('the outline always stays inside the box', () => {
    for (const c of readJson<LayoutFixture>(fixture('names', 'layout.json')).cases) {
      const r = layoutName(c.candidates, c.box, c.params);
      if (!r.ok) continue;
      const lines = c.candidates[r.candidate]!;
      const half = c.params.line_width / 2;
      lines.forEach((l, i) => {
        const [tx, ty] = r.origins[i]!;
        expect(tx + r.scale * l.ink[0] - half).toBeGreaterThanOrEqual(c.box[0] - 1e-6);
        expect(tx + r.scale * l.ink[2] + half).toBeLessThanOrEqual(c.box[0] + c.box[2] + 1e-6);
        expect(ty + r.scale * l.ink[1] - half).toBeGreaterThanOrEqual(c.box[1] - 1e-6);
        expect(ty + r.scale * l.ink[3] + half).toBeLessThanOrEqual(c.box[1] + c.box[3] + 1e-6);
      });
    }
  });
});

interface BendFixture {
  cases: Array<{ name: string; box: Box; radius: number; points: Array<[number, number]>; expect: Array<[number, number]> }>;
}

interface BalloonFixture {
  cases: Array<{
    name: string;
    box: Box;
    params: BalloonParams;
    rtl: boolean;
    inks: InkBox[];
    expect:
      | { rows: number; per_row: number; rx: number; ry: number; scale: number; balloons: Array<{ center: number[]; row: number; origin: number[]; string_end: number }> }
      | { error: string };
  }>;
}

describe('arc bending (spec/fixtures/names/bend.json)', () => {
  for (const c of readJson<BendFixture>(fixture('names', 'bend.json')).cases) {
    it(c.name, () => {
      c.points.forEach((p, i) => {
        const [x, y] = bendPoint(p, c.box, c.radius);
        expect(x).toBeCloseTo(c.expect[i]![0], 6);
        expect(y).toBeCloseTo(c.expect[i]![1], 6);
      });
    });
  }

  it('every point of the box lands inside the bent box', () => {
    const box: Box = [120, 330, 960, 380];
    const [minX, minY, maxX, maxY] = bentBox(box, 900);
    for (let i = 0; i <= 20; i++) {
      for (let j = 0; j <= 20; j++) {
        const [x, y] = bendPoint([box[0] + (box[2] * i) / 20, box[1] + (box[3] * j) / 20], box, 900);
        expect(x).toBeGreaterThanOrEqual(minX - 1e-9);
        expect(x).toBeLessThanOrEqual(maxX + 1e-9);
        expect(y).toBeGreaterThanOrEqual(minY - 1e-9);
        expect(y).toBeLessThanOrEqual(maxY + 1e-9);
      }
    }
  });
});

describe('letter balloons (spec/fixtures/names/balloons.json)', () => {
  for (const c of readJson<BalloonFixture>(fixture('names', 'balloons.json')).cases) {
    it(c.name, () => {
      const r = layoutBalloons(c.inks, c.box, c.params, c.rtl);
      if ('error' in c.expect) {
        expect(r).toEqual({ ok: false, code: c.expect.error });
        return;
      }
      const want = c.expect;
      expect(r.ok).toBe(true);
      if (!r.ok) return;
      expect([r.rows, r.per_row]).toEqual([want.rows, want.per_row]);
      expect(r.rx).toBeCloseTo(want.rx, 6);
      expect(r.ry).toBeCloseTo(want.ry, 6);
      expect(r.scale).toBeCloseTo(want.scale, 6);
      r.balloons.forEach((b, i) => {
        const w = want.balloons[i]!;
        expect(b.row).toBe(w.row);
        expect(b.center[0]).toBeCloseTo(w.center[0]!, 6);
        expect(b.center[1]).toBeCloseTo(w.center[1]!, 6);
        expect(b.origin[0]).toBeCloseTo(w.origin[0]!, 6);
        expect(b.origin[1]).toBeCloseTo(w.origin[1]!, 6);
        expect(b.string_end).toBeCloseTo(w.string_end, 6);
      });
    });
  }

  it('balloons, knots, strings and letters stay inside the box and their own cell', () => {
    for (const c of readJson<BalloonFixture>(fixture('names', 'balloons.json')).cases) {
      const r = layoutBalloons(c.inks, c.box, c.params, c.rtl);
      if (!r.ok) continue;
      const [x, y, w, h] = c.box;
      const half = c.params.line_width / 2;
      r.balloons.forEach((b, j) => {
        const [bx, by] = b.center;
        expect(bx - r.rx - half).toBeGreaterThanOrEqual(x - 1e-6);
        expect(bx + r.rx + half).toBeLessThanOrEqual(x + w + 1e-6);
        expect(by - r.ry - half).toBeGreaterThanOrEqual(y + b.row * r.cell[1] - 1e-6);
        const knotBottom = by + r.ry + 0.18 * r.rx;
        expect(knotBottom).toBeLessThan(b.string_end);
        expect(b.string_end + half).toBeLessThanOrEqual(y + h + 1e-6);
        const ink = c.inks[j]!;
        expect(Math.abs(b.origin[0] + (r.scale * (ink[0] + ink[2])) / 2 - bx)).toBeLessThan(1e-6);
        expect(r.scale * (ink[2] - ink[0]) + c.params.line_width).toBeLessThanOrEqual(1.24 * r.rx + 1e-6);
      });
    }
  });
});

describe('name page templates and free names (content/)', () => {
  const dirs = templateDirs();
  const templates = new Map<string, NameTemplate>();

  it('there are one-name and two-name templates', () => {
    expect(dirs.length).toBeGreaterThanOrEqual(2);
  });

  for (const dir of dirs) {
    it(`template ${path.basename(dir)} is valid`, () => {
      const { template, issues } = checkTemplateDir(dir);
      expect(issues).toEqual([]);
      templates.set(template!.template_id, template!);
    });
  }

  it('both page sizes are covered', () => {
    expect(new Set([...templates.values()].map((t) => t.names))).toEqual(new Set([1, 2]));
  });

  it('free-names.json is valid', () => {
    const doc = JSON.parse(readFileSync(path.join(NAMES_DIR, 'free-names.json'), 'utf8'));
    expect(checkFreeNames(doc, templates, blocklist)).toEqual([]);
    expect(doc.pages.map((p: { names: string[] }) => p.names[0])).toEqual(['Dima', 'Eyad', 'Layan', 'ديما', 'إياد', 'ليان']);
  });
});

describe('template checks catch broken templates', () => {
  it('a box over a decoration, outside the page, and a wrong box count', async () => {
    const { mkdtempSync, cpSync, writeFileSync } = await import('node:fs');
    const { tmpdir } = await import('node:os');
    const src = templateDirs().find((d) => d.endsWith('name_stars'))!;
    const dir = path.join(mkdtempSync(path.join(tmpdir(), 'tpl-')), 'name_stars');
    cpSync(src, dir, { recursive: true });
    const t = JSON.parse(readFileSync(path.join(dir, 'name-template.json'), 'utf8'));
    writeFileSync(path.join(dir, 'name-template.json'), JSON.stringify({ ...t, boxes: [[80, 100, 1040, 560], [1000, 1500, 400, 200]] }));
    const codes = [...new Set(checkTemplateDir(dir).issues.map((i) => i.code))].sort();
    expect(codes).toEqual(['template.box_count', 'template.box_outside', 'template.box_overlap']);
  });

  it('an arc that folds, a bent box over decorations, and a two-name balloon page', async () => {
    const { mkdtempSync, cpSync, writeFileSync } = await import('node:fs');
    const { tmpdir } = await import('node:os');
    const src = templateDirs().find((d) => d.endsWith('name_space'))!;
    const dir = path.join(mkdtempSync(path.join(tmpdir(), 'tpl-')), 'name_space');
    cpSync(src, dir, { recursive: true });
    const file = path.join(dir, 'name-template.json');
    const t = JSON.parse(readFileSync(file, 'utf8'));
    writeFileSync(file, JSON.stringify({ ...t, arc_radius: 150 }));
    expect(checkTemplateDir(dir).issues.map((i) => i.code)).toContain('template.arc');
    writeFileSync(file, JSON.stringify({ ...t, arc_radius: 400 }));
    expect(checkTemplateDir(dir).issues.map((i) => i.code)).toContain('template.box_overlap');
    writeFileSync(file, JSON.stringify({ ...t, style: 'letter_balloons', arc_radius: undefined, names: 2, boxes: [[120, 330, 960, 100], [120, 600, 960, 100]] }));
    expect(checkTemplateDir(dir).issues.map((i) => i.code)).toContain('template.style');
    writeFileSync(file, JSON.stringify({ ...t, style: 'plain' }));
    expect(checkTemplateDir(dir).issues.map((i) => i.code)).toContain('template.schema');
  });
});
