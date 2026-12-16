import type { Point, Polygon, Subpath } from './types.js';

const dist = (a: Point, b: Point) => Math.hypot(a.x - b.x, a.y - b.y);

/**
 * Number of uniform parameter steps that keep a Bezier curve within
 * `tolerance` of its chord polyline (Wang's formula). Using a closed formula
 * rather than recursive subdivision keeps the result identical on every
 * platform that ports it.
 */
export function wangSteps(points: Point[], tolerance: number): number {
  const degree = points.length - 1;
  let m = 0;
  for (let i = 0; i + 2 < points.length; i++) {
    const a = points[i]!;
    const b = points[i + 1]!;
    const c = points[i + 2]!;
    m = Math.max(m, Math.hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y));
  }
  if (m === 0) return 1;
  return Math.max(1, Math.ceil(Math.sqrt(((degree * (degree - 1)) / 8) * (m / tolerance))));
}

function quad(p0: Point, c: Point, p1: Point, t: number): Point {
  const u = 1 - t;
  return { x: u * u * p0.x + 2 * u * t * c.x + t * t * p1.x, y: u * u * p0.y + 2 * u * t * c.y + t * t * p1.y };
}

function cubic(p0: Point, c1: Point, c2: Point, p1: Point, t: number): Point {
  const u = 1 - t;
  const a = u * u * u;
  const b = 3 * u * u * t;
  const c = 3 * u * t * t;
  const d = t * t * t;
  return { x: a * p0.x + b * c1.x + c * c2.x + d * p1.x, y: a * p0.y + b * c1.y + c * c2.y + d * p1.y };
}

/** Flattens a closed subpath into a polygon (the closing edge is implicit). */
export function flattenSubpath(sp: Subpath, tolerance: number): Polygon {
  const out: Point[] = [sp.start];
  let cur = sp.start;
  for (const seg of sp.segments) {
    if (seg.type === 'L') {
      out.push(seg.to);
    } else if (seg.type === 'Q') {
      const n = wangSteps([cur, seg.c, seg.to], tolerance);
      for (let i = 1; i <= n; i++) out.push(quad(cur, seg.c, seg.to, i / n));
    } else {
      const n = wangSteps([cur, seg.c1, seg.c2, seg.to], tolerance);
      for (let i = 1; i <= n; i++) out.push(cubic(cur, seg.c1, seg.c2, seg.to, i / n));
    }
    cur = seg.to;
  }
  // Drop a final point that repeats the start (explicit closing segment).
  const last = out[out.length - 1]!;
  if (out.length > 1 && dist(last, sp.start) < 1e-9) out.pop();
  return out;
}
