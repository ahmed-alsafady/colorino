/**
 * Reference implementation of stroke capture and finishing
 * (spec/artwork-format-v1.md §3.2–3.3). Both apps must produce exactly the
 * output recorded in spec/fixtures/strokes/finish.json.
 *
 * Points are flat arrays [x0, y0, x1, y1, ...] in SVG units.
 */

export const SIMPLIFY_TOLERANCE = 0.5;
export const MAX_STROKE_POINTS = 4000;

/**
 * Distance from p to the segment a–b (to a when a and b coincide).
 * Uses sqrt, which IEEE 754 rounds exactly on every platform (hypot does not).
 */
export function segmentDistance(px: number, py: number, ax: number, ay: number, bx: number, by: number): number {
  const dx = bx - ax;
  const dy = by - ay;
  const len2 = dx * dx + dy * dy;
  if (len2 === 0) return Math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay));
  const t = Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2));
  const ex = px - (ax + t * dx);
  const ey = py - (ay + t * dy);
  return Math.sqrt(ex * ex + ey * ey);
}

/**
 * Ramer–Douglas–Peucker. Between two kept points, the point farthest from
 * their segment is kept when its distance is greater than `tolerance`
 * (ties: the lowest index), and both halves are processed the same way.
 * The first and last points are always kept.
 */
export function simplify(points: readonly number[], tolerance = SIMPLIFY_TOLERANCE): number[] {
  const n = points.length / 2;
  if (n <= 2) return points.slice();
  const at = (i: number): number => points[i]!;
  const keep = new Array<boolean>(n).fill(false);
  keep[0] = true;
  keep[n - 1] = true;
  const stack: Array<[number, number]> = [[0, n - 1]];
  while (stack.length > 0) {
    const [first, last] = stack.pop()!;
    let index = -1;
    let max = tolerance;
    for (let i = first + 1; i < last; i++) {
      const d = segmentDistance(at(2 * i), at(2 * i + 1), at(2 * first), at(2 * first + 1), at(2 * last), at(2 * last + 1));
      if (d > max) {
        max = d;
        index = i;
      }
    }
    if (index >= 0) {
      keep[index] = true;
      stack.push([first, index], [index, last]);
    }
  }
  const out: number[] = [];
  for (let i = 0; i < n; i++) if (keep[i]) out.push(at(2 * i), at(2 * i + 1));
  return out;
}

/** Rounds to 2 decimals, halves away from zero; never returns -0. */
export function round2(v: number): number {
  const r = Math.sign(v) * Math.round(Math.abs(v) * 100) / 100;
  return r === 0 ? 0 : r;
}

/** Finger-up: simplify, then round (spec §3.3 steps 1–2). */
export function finishPoints(raw: readonly number[]): number[] {
  return simplify(raw).map(round2);
}

/**
 * Splits a long drag into strokes of at most `max` raw points. Each new
 * stroke starts at the last point of the previous one, so there is no gap.
 */
export function chunkPoints(raw: readonly number[], max = MAX_STROKE_POINTS): number[][] {
  const n = raw.length / 2;
  if (n <= max) return [raw.slice()];
  const chunks: number[][] = [];
  let start = 0;
  while (start < n - 1) {
    const end = Math.min(n, start + max);
    chunks.push(raw.slice(2 * start, 2 * end));
    if (end === n) break;
    start = end - 1;
  }
  return chunks;
}
