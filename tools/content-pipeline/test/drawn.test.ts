import { describe, expect, it } from 'vitest';
import { drawnRegions, labelCells, type PenLine } from '../src/drawn/regions.js';
import { parseProfilePathData } from '../src/profile/path-data.js';
import { buildHitRegion, hitTestExact } from '../src/geometry/hittest.js';
import { fixture, readJson } from './helpers.js';

interface DrawnFixture {
  cases: Array<{ name: string; lines: PenLine[]; expected: { cell: number; regions: Array<{ id: string; d: string }> } }>;
}

const fx = readJson<DrawnFixture>(fixture('drawn', 'regions.json'));
const byName = (name: string) => fx.cases.find((c) => c.name === name)!;

function regionAt(name: string, x: number, y: number): string | null {
  const regions = byName(name).expected.regions.map((r) => {
    const parsed = parseProfilePathData(r.d);
    if (parsed.issues.length > 0) throw new Error(`${name}/${r.id}: ${JSON.stringify(parsed.issues)}`);
    return buildHitRegion(r.id, 'nonzero', parsed.subpaths);
  });
  return hitTestExact(regions, { x, y });
}

describe('drawn page regions (spec/fixtures/drawn/regions.json)', () => {
  for (const c of fx.cases) {
    it(`${c.name} matches the fixture`, () => {
      const out = drawnRegions(c.lines);
      expect(out.cell).toBe(c.expected.cell);
      expect(out.regions.map(({ id, d }) => ({ id, d }))).toEqual(c.expected.regions);
    });
  }

  it('every region path is valid profile path data', () => {
    for (const c of fx.cases) {
      for (const r of c.expected.regions) expect(parseProfilePathData(r.d).issues, `${c.name}/${r.id}`).toEqual([]);
    }
  });

  it('puts the inside of a closed shape in a region and leaves the outside to the page', () => {
    expect(regionAt('square', 600, 600)).toBe('shape_01');
    expect(regionAt('square', 100, 100)).toBeNull();
    expect(regionAt('square_small_gap', 600, 600)).toBe('shape_01');
    expect(regionAt('square_wide_gap', 600, 600)).toBeNull();
  });

  it('cuts a hole for a shape inside another', () => {
    expect(regionAt('ring', 600, 800)).toBe('shape_02');
    expect(regionAt('ring', 600, 500)).toBe('shape_01');
  });

  it('finds every part of the house', () => {
    const parts = new Set([
      regionAt('house', 400, 1100), // walls
      regionAt('house', 600, 700), // roof
      regionAt('house', 600, 1200), // door
      regionAt('house', 830, 955), // window
      regionAt('house', 980, 260), // sun
    ]);
    expect(parts.size).toBe(5);
    expect(parts.has(null)).toBe(false);
  });

  it('labels every cell, and regions never overlap', () => {
    const grid = labelCells(byName('house').lines);
    expect(grid.labels.every((l) => l >= 0)).toBe(true);
    expect(grid.regionCount).toBe(5);
  });
});

describe('drawing.json schema', () => {
  const valid = {
    drawing_version: 1,
    page_id: 'drawn_3f9a0c1d2e4b',
    page_version: 2,
    lines: [{ width: 12, points: [[300, 300], [900, 300], [900, 900]] }],
    built_lines: [{ width: 12, points: [[300, 300], [900, 300]] }],
    created_at: '2026-12-18T18:00:00Z',
    updated_at: '2026-12-18T18:05:00Z',
  };

  it('accepts the spec example, with and without built_lines', async () => {
    const { validator } = await import('../src/schemas.js');
    const check = validator('drawing-v1');
    expect(check(valid)).toBe(true);
    const { built_lines: _unused, ...first } = valid;
    expect(check({ ...first, page_version: 0 })).toBe(true);
  });

  it('rejects a pen width the app never uses in built_lines too', async () => {
    const { validator } = await import('../src/schemas.js');
    const check = validator('drawing-v1');
    expect(check({ ...valid, built_lines: [{ width: 7, points: [[1, 1]]}] })).toBe(false);
  });
});
