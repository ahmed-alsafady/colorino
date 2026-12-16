import { describe, expect, it } from 'vitest';
import { flattenSubpath, wangSteps } from '../src/geometry/flatten.js';
import { containsPoint, signedArea } from '../src/geometry/polygon.js';

describe('curve flattening', () => {
  it('uses one step for straight curves', () => {
    expect(wangSteps([{ x: 0, y: 0 }, { x: 1, y: 1 }, { x: 2, y: 2 }], 0.25)).toBe(1);
  });

  it('approximates a circle of radius 100 within the 0.25 tolerance', () => {
    const k = 0.5522847498 * 100;
    const poly = flattenSubpath(
      {
        start: { x: 100, y: 0 },
        closed: true,
        segments: [
          { type: 'C', c1: { x: 100, y: k }, c2: { x: k, y: 100 }, to: { x: 0, y: 100 } },
          { type: 'C', c1: { x: -k, y: 100 }, c2: { x: -100, y: k }, to: { x: -100, y: 0 } },
          { type: 'C', c1: { x: -100, y: -k }, c2: { x: -k, y: -100 }, to: { x: 0, y: -100 } },
          { type: 'C', c1: { x: k, y: -100 }, c2: { x: 100, y: -k }, to: { x: 100, y: 0 } },
        ],
      },
      0.25,
    );
    for (const p of poly) expect(Math.abs(Math.hypot(p.x, p.y) - 100)).toBeLessThan(0.1);
    expect(Math.abs(Math.abs(signedArea(poly)) / (Math.PI * 100 * 100) - 1)).toBeLessThan(0.005); // 2·tolerance/r: the area lost if every chord sat 0.25 units inside
  });

  it('applies nonzero and evenodd to overlapping subpaths', () => {
    const square = (o: number, s: number) => [
      { x: o, y: o },
      { x: o + s, y: o },
      { x: o + s, y: o + s },
      { x: o, y: o + s },
    ];
    const polys = [square(0, 10), square(2, 6)]; // same winding
    expect(containsPoint(polys, 'nonzero', { x: 5, y: 5 })).toBe(true);
    expect(containsPoint(polys, 'evenodd', { x: 5, y: 5 })).toBe(false);
  });
});
