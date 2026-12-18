import { describe, expect, it } from 'vitest';
import { CONTENT_DIR } from '../src/paths.js';
import { measureTouchSpots } from '../src/measure.js';
import { validateProfileSvg } from '../src/profile/validate-svg.js';
import { findIllustrationDirs, validateIllustrationDir } from '../src/validate-illustration.js';

/** A page the size of the reference canvas, so 1 SVG unit is 1 pt. */
function page(regions: string[], lineart: string[] = []) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 360 520" data-colorino-id="measure_001" data-colorino-version="1">
  <g id="regions">${regions.join('')}</g>
  <g id="lineart">${lineart.join('')}</g>
</svg>`;
  const result = validateProfileSvg(svg);
  if (!result.document) throw new Error(JSON.stringify(result.issues.errors));
  return measureTouchSpots(result.document);
}
const rect = (id: string, x: number, y: number, w: number, h: number) =>
  `<path id="${id}" fill-rule="nonzero" d="M ${x} ${y} L ${x + w} ${y} L ${x + w} ${y + h} L ${x} ${y + h} Z"/>`;
const line = (x: number, y: number, w: number, h: number) =>
  `<path fill="#3E3654" fill-rule="nonzero" d="M ${x} ${y} L ${x + w} ${y} L ${x + w} ${y + h} L ${x} ${y + h} Z"/>`;
const spot = (report: ReturnType<typeof page>, id: string) => report.regions.find((r) => r.id === id)!.diameterPt;

describe('finger-size report', () => {
  it('measures the largest circle that fits in a region', () => {
    const report = page([rect('square', 100, 100, 100, 100), rect('bar', 20, 300, 200, 30)]);
    expect(spot(report, 'square')).toBeCloseTo(100, 0);
    expect(spot(report, 'bar')).toBeCloseTo(30, 0);
    expect(report.smallest?.id).toBe('bar');
    expect(report.underTarget).toBe(0);
    expect(report.zoomNeeded).toBe(1);
    expect(report.suggestedMinAge).toBe(2);
  });

  it('leaves out the parts covered by later regions and by line art', () => {
    // A 10 pt line across the middle leaves two 45 pt halves.
    const split = page([rect('square', 100, 100, 100, 100)], [line(100, 145, 100, 10)]);
    expect(spot(split, 'square')).toBeCloseTo(45, 0);

    // A later region on top: the head keeps the strip beside the eye.
    const eye = page([rect('head', 100, 100, 100, 100), rect('eye', 100, 100, 60, 100)]);
    expect(spot(eye, 'eye')).toBeCloseTo(60, 0);
    expect(spot(eye, 'head')).toBeCloseTo(40, 0);
  });

  it('reports a region with nothing left to tap', () => {
    const report = page([rect('hidden', 100, 100, 20, 20), rect('cover', 90, 90, 40, 40)]);
    expect(spot(report, 'hidden')).toBe(0);
    expect(report.smallest?.id).toBe('hidden');
    expect(report.zoomNeeded).toBe(Infinity);
  });

  it('suggests older ages as small spots add up', () => {
    const big = rect('big', 0, 0, 200, 200);
    const small = (n: number) => Array.from({ length: n }, (_, i) => rect(`small_${i}`, 220, 20 + i * 40, 8, 8));
    expect(page([big, ...small(1)]).suggestedMinAge).toBe(2);
    expect(page([big, ...small(2)]).suggestedMinAge).toBe(4);
    expect(page([big, ...small(3)]).suggestedMinAge).toBe(4);
    const busy = page([big, ...small(4)]);
    expect(busy.suggestedMinAge).toBe(6);
    expect(busy.smallSpots).toBe(4);
    expect(busy.zoomNeeded).toBeCloseTo(3, 1);
  });

  it('finds a spot to tap in every region of every bundled page', () => {
    for (const dir of findIllustrationDirs(CONTENT_DIR)) {
      const { document } = validateIllustrationDir(dir);
      const report = measureTouchSpots(document!);
      const covered = report.regions.filter((r) => r.diameterPt <= 0).map((r) => r.id);
      expect(covered, dir).toEqual([]);
    }
  }, 120_000);
});
