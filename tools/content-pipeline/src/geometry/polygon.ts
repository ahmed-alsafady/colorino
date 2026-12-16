import type { FillRule, Point, Polygon, Rect } from './types.js';

export function signedArea(poly: Polygon): number {
  let a = 0;
  for (let i = 0; i < poly.length; i++) {
    const p = poly[i]!;
    const q = poly[(i + 1) % poly.length]!;
    a += p.x * q.y - q.x * p.y;
  }
  return a / 2;
}

export function perimeter(poly: Polygon): number {
  let l = 0;
  for (let i = 0; i < poly.length; i++) {
    const p = poly[i]!;
    const q = poly[(i + 1) % poly.length]!;
    l += Math.hypot(q.x - p.x, q.y - p.y);
  }
  return l;
}

export function bounds(polys: Polygon[]): Rect {
  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const poly of polys) {
    for (const p of poly) {
      minX = Math.min(minX, p.x);
      minY = Math.min(minY, p.y);
      maxX = Math.max(maxX, p.x);
      maxY = Math.max(maxY, p.y);
    }
  }
  return { minX, minY, maxX, maxY };
}

export function rectContains(r: Rect, p: Point): boolean {
  return p.x >= r.minX && p.x <= r.maxX && p.y >= r.minY && p.y <= r.maxY;
}

/** Winding number of `p` with respect to all polygons (Sunday's algorithm). */
export function windingNumber(polys: Polygon[], p: Point): number {
  let wn = 0;
  for (const poly of polys) {
    for (let i = 0; i < poly.length; i++) {
      const a = poly[i]!;
      const b = poly[(i + 1) % poly.length]!;
      const cross = (b.x - a.x) * (p.y - a.y) - (p.x - a.x) * (b.y - a.y);
      if (a.y <= p.y) {
        if (b.y > p.y && cross > 0) wn += 1;
      } else if (b.y <= p.y && cross < 0) {
        wn -= 1;
      }
    }
  }
  return wn;
}

export function containsPoint(polys: Polygon[], rule: FillRule, p: Point): boolean {
  const wn = windingNumber(polys, p);
  return rule === 'nonzero' ? wn !== 0 : Math.abs(wn) % 2 === 1;
}

function segmentDistance(p: Point, a: Point, b: Point): number {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  const len2 = dx * dx + dy * dy;
  let t = len2 === 0 ? 0 : ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2;
  t = Math.max(0, Math.min(1, t));
  return Math.hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy));
}

/** Shortest distance from `p` to any polygon edge. */
export function boundaryDistance(polys: Polygon[], p: Point): number {
  let best = Infinity;
  for (const poly of polys) {
    for (let i = 0; i < poly.length; i++) {
      best = Math.min(best, segmentDistance(p, poly[i]!, poly[(i + 1) % poly.length]!));
    }
  }
  return best;
}
