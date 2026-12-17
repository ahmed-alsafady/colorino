import { describe, expect, it } from 'vitest';
import { hitTest, hitTestExact, pickTarget } from '../src/geometry/hittest.js';
import { boundaryDistance } from '../src/geometry/polygon.js';
import { screenToSvg, toleranceInSvgUnits, type Canvas, type ViewState } from '../src/geometry/transform.js';
import { fixture, loadIllustration, readJson } from './helpers.js';

interface ExactCase {
  id: string;
  point: [number, number];
  expected: string | null;
}

describe.each(['dinosaur_001', 'stress_001'])('exact hit-test fixture %s', (id) => {
  const { regions } = loadIllustration(id);
  const data = readJson<{ illustration_id: string; cases: ExactCase[] }>(fixture('hittest', `${id}.json`));

  it('belongs to this illustration', () => expect(data.illustration_id).toBe(id));

  it.each(data.cases.map((c) => [c.id, c]))('%s', (_id, c) => {
    const [x, y] = (c as ExactCase).point;
    expect(hitTestExact(regions, { x, y })).toBe((c as ExactCase).expected);
  });

  it('keeps every point at least 1.5 SVG units away from region edges', () => {
    for (const c of data.cases) {
      const [x, y] = c.point;
      for (const r of regions) expect(boundaryDistance(r.polygons, { x, y }), `${c.id} vs ${r.id}`).toBeGreaterThanOrEqual(1.5);
    }
  });
});

describe('screen-space hit-test fixture dinosaur_001_screen', () => {
  const { doc, regions } = loadIllustration('dinosaur_001');
  const data = readJson<{
    setups: Array<{ id: string; canvas: Canvas; view: ViewState }>;
    cases: Array<{ id: string; setup: string; touch: [number, number]; expected_svg_point: [number, number]; expected: string | null }>;
  }>(fixture('hittest', 'dinosaur_001_screen.json'));
  const setups = new Map(data.setups.map((s) => [s.id, s]));

  it('covers every setup', () => expect(new Set(data.cases.map((c) => c.setup)).size).toBe(data.setups.length));

  it.each(data.cases.map((c) => [c.id, c]))('%s', (_id, c) => {
    const s = setups.get(c.setup)!;
    const svg = screenToSvg(s.canvas, doc.viewBox, s.view, { x: c.touch[0], y: c.touch[1] });
    expect(svg.x).toBeCloseTo(c.expected_svg_point[0], 2);
    expect(svg.y).toBeCloseTo(c.expected_svg_point[1], 2);
    expect(hitTest(regions, svg, toleranceInSvgUnits(s.canvas, doc.viewBox, s.view))).toBe(c.expected);
  });

  it('tolerance shrinks with zoom: the same near miss hits at fit size and misses at 6x', () => {
    const near = { x: 930, y: 390 }; // 5 SVG units above the head
    const tablet = { width: 1000, height: 1200 };
    expect(hitTest(regions, near, toleranceInSvgUnits(tablet, doc.viewBox, { zoom: 1, panX: 0, panY: 0 }))).toBe('head');
    expect(hitTest(regions, near, toleranceInSvgUnits(tablet, doc.viewBox, { zoom: 6, panX: 0, panY: 0 }))).toBeNull();
  });
});

describe('page background fixture (spec/svg-profile-v1.md §8.1)', () => {
  const { doc, regions } = loadIllustration('dinosaur_001');
  const data = readJson<{
    illustration_id: string;
    setups: Array<{ id: string; canvas: Canvas; view: ViewState }>;
    cases: Array<{ id: string; setup: string; touch: [number, number]; expected_svg_point: [number, number]; expected: string | null }>;
  }>(fixture('hittest', 'background.json'));
  const setups = new Map(data.setups.map((s) => [s.id, s]));

  it('belongs to dinosaur_001', () => expect(data.illustration_id).toBe('dinosaur_001'));

  it('covers the background, a region, the fallback and outside the page', () => {
    const expected = new Set(data.cases.map((c) => c.expected));
    expect(expected).toEqual(new Set(['background', 'body', 'head', null]));
  });

  it.each(data.cases.map((c) => [c.id, c]))('%s', (_id, c) => {
    const s = setups.get(c.setup)!;
    const svg = screenToSvg(s.canvas, doc.viewBox, s.view, { x: c.touch[0], y: c.touch[1] });
    expect(svg.x).toBeCloseTo(c.expected_svg_point[0], 2);
    expect(svg.y).toBeCloseTo(c.expected_svg_point[1], 2);
    expect(pickTarget(regions, svg, toleranceInSvgUnits(s.canvas, doc.viewBox, s.view), doc.viewBox)).toBe(c.expected);
  });
});
