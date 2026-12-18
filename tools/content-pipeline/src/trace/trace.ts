/**
 * Reference implementation of spec/trace-pages-v1.md §4–§5: where the dots
 * of a guide line go, where numbers sit, and when a line counts as traced.
 */

export type XY = [number, number];

export interface GuideLine {
  points: XY[];
  closed: boolean;
}

/** Spacing of the dots a child follows on a `dots` page, in SVG units. */
export const DOT_SPACING = 40;
/** Spacing of the hidden checkpoints on every guide line. */
export const SAMPLE_SPACING = 12;
/** A checkpoint counts when the child's line passes this close. */
export const TRACE_TOLERANCE = 40;
/** Share of checkpoints, in percent, that finishes a line. */
export const TRACE_DONE_PERCENT = 85;
/** Distance from a numbered stop to the middle of its number. */
export const NUMBER_OFFSET = 44;

/** The straight pieces of a guide line, the closing piece included. */
export function segments(line: GuideLine): Array<[XY, XY]> {
  const p = line.points;
  const out: Array<[XY, XY]> = [];
  for (let k = 1; k < p.length; k++) out.push([p[k - 1]!, p[k]!]);
  if (line.closed && p.length > 2) out.push([p[p.length - 1]!, p[0]!]);
  return out;
}

export function length(line: GuideLine): number {
  let l = 0;
  for (const [a, b] of segments(line)) l += Math.hypot(b[0] - a[0], b[1] - a[1]);
  return l;
}

/** The point at arc length `s` from the line's first point. */
export function pointAt(line: GuideLine, s: number): XY {
  let rest = s;
  const segs = segments(line);
  for (const [a, b] of segs) {
    const l = Math.hypot(b[0] - a[0], b[1] - a[1]);
    if (rest <= l && l > 0) {
      const t = rest / l;
      return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
    }
    rest -= l;
  }
  const last = segs.length > 0 ? segs[segs.length - 1]![1] : line.points[0]!;
  return [last[0], last[1]];
}

/**
 * Points every `spacing` along the line (spec §4.1): at arc lengths
 * k·spacing for k = 0 … floor(L / spacing). A closed line drops a last point
 * closer than spacing/2 to the start; an open line adds its end point when
 * the last one is at least spacing/2 short of it.
 */
export function spacedPoints(line: GuideLine, spacing: number): XY[] {
  const L = length(line);
  const n = Math.floor(L / spacing);
  const out: XY[] = [];
  for (let k = 0; k <= n; k++) {
    const s = k * spacing;
    if (line.closed && k > 0 && L - s < spacing / 2) break;
    out.push(pointAt(line, s));
  }
  if (!line.closed && L - n * spacing >= spacing / 2) {
    const end = line.points[line.points.length - 1]!;
    out.push([end[0], end[1]]);
  }
  return out;
}

export const dots = (line: GuideLine): XY[] => spacedPoints(line, DOT_SPACING);
export const checkpoints = (line: GuideLine): XY[] => spacedPoints(line, SAMPLE_SPACING);

/** How many checkpoints lie within the tolerance of the child's lines (spec §5). */
export function coveredCount(line: GuideLine, strokes: XY[][], tolerance = TRACE_TOLERANCE): { covered: number; total: number } {
  const samples = checkpoints(line);
  const t2 = tolerance * tolerance;
  let covered = 0;
  for (const [px, py] of samples) {
    if (strokes.some((s) => strokeDistance2(px, py, s) <= t2)) covered++;
  }
  return { covered, total: samples.length };
}

export function isTraced(line: GuideLine, strokes: XY[][], tolerance = TRACE_TOLERANCE): boolean {
  const { covered, total } = coveredCount(line, strokes, tolerance);
  return total > 0 && covered * 100 >= TRACE_DONE_PERCENT * total;
}

function strokeDistance2(px: number, py: number, s: XY[]): number {
  if (s.length === 0) return Infinity;
  if (s.length === 1) return (px - s[0]![0]) ** 2 + (py - s[0]![1]) ** 2;
  let best = Infinity;
  for (let k = 1; k < s.length; k++) {
    const a = s[k - 1]!;
    const b = s[k]!;
    const dx = b[0] - a[0];
    const dy = b[1] - a[1];
    const len2 = dx * dx + dy * dy;
    let t = 0;
    if (len2 > 0) t = Math.min(1, Math.max(0, ((px - a[0]) * dx + (py - a[1]) * dy) / len2));
    const ex = px - (a[0] + t * dx);
    const ey = py - (a[1] + t * dy);
    best = Math.min(best, ex * ex + ey * ey);
  }
  return best;
}

/**
 * Where each stop's number goes on a `numbers` page (spec §4.2): pushed
 * NUMBER_OFFSET away from the middle of all stops, or straight up from a
 * stop that sits on the middle.
 */
export function numberPositions(lines: GuideLine[]): XY[] {
  const stops = lines.flatMap((l) => l.points);
  const cx = stops.reduce((s, p) => s + p[0], 0) / stops.length;
  const cy = stops.reduce((s, p) => s + p[1], 0) / stops.length;
  return stops.map(([x, y]) => {
    const dx = x - cx;
    const dy = y - cy;
    const d = Math.hypot(dx, dy);
    if (d < 1e-9) return [x, y - NUMBER_OFFSET];
    return [x + (NUMBER_OFFSET * dx) / d, y + (NUMBER_OFFSET * dy) / d];
  });
}
