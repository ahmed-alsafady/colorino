/**
 * Reference implementation of name layout (spec/name-pages-v1.md §4): picks
 * one or two lines and the scale that fits a name in its box, and where each
 * line goes. Pure arithmetic on ink boxes reported by the platform's text
 * system, so iOS and Android place letters identically
 * (spec/fixtures/names/layout.json).
 */

/** `[minX, minY, maxX, maxY]` in font units at an em of 1000, baseline at y = 0, y down. */
export type InkBox = [number, number, number, number];

/** `[x, y, w, h]` in SVG units. */
export type Box = [number, number, number, number];

export interface LayoutParams {
  line_width: number;
  max_em: number;
  min_em: number;
  line_pitch: number;
}

export interface CandidateLine {
  text: string;
  ink: InkBox;
}

export type LayoutResult =
  | { ok: true; candidate: number; lines: string[]; scale: number; origins: Array<[number, number]> }
  | { ok: false; code: 'name.too_long' };

const EM = 1000;
const TIE = 1e-9;

function fit(lines: CandidateLine[], box: Box, p: LayoutParams): { scale: number; top: number; bottom: number } {
  const pitch = p.line_pitch * EM;
  const width = Math.max(...lines.map((l) => l.ink[2] - l.ink[0]));
  const top = Math.min(...lines.map((l, i) => l.ink[1] + i * pitch));
  const bottom = Math.max(...lines.map((l, i) => l.ink[3] + i * pitch));
  const [, , w, h] = box;
  const scale = Math.min((w - p.line_width) / width, (h - p.line_width) / (bottom - top), p.max_em / EM);
  return { scale, top, bottom };
}

/** Lays out one name. `candidates[0]` is the one-line candidate (see `lineCandidates`). */
export function layoutName(candidates: CandidateLine[][], box: Box, p: LayoutParams): LayoutResult {
  let best = -1;
  let bestFit = { scale: -Infinity, top: 0, bottom: 0 };
  candidates.forEach((lines, i) => {
    const f = fit(lines, box, p);
    if (f.scale > bestFit.scale + TIE) {
      best = i;
      bestFit = f;
    }
  });
  if (best < 0 || bestFit.scale * EM < p.min_em) return { ok: false, code: 'name.too_long' };

  const lines = candidates[best]!;
  const { scale: s, top, bottom } = bestFit;
  const [x, y, w, h] = box;
  const pitch = p.line_pitch * EM;
  const origins = lines.map((l, i): [number, number] => [
    x + w / 2 - (s * (l.ink[0] + l.ink[2])) / 2,
    y + h / 2 - (s * (top + bottom)) / 2 + s * i * pitch,
  ]);
  return { ok: true, candidate: best, lines: lines.map((l) => l.text), scale: s, origins };
}

// ---------------------------------------------------------------------------
// Arc (spec/name-pages-v1.md §4.1)
// ---------------------------------------------------------------------------

/** Bends a placed point onto the arch of an `arc` template's box. */
export function bendPoint([px, py]: [number, number], box: Box, radius: number): [number, number] {
  const [x, y, w, h] = box;
  const cx = x + w / 2;
  const oy = y + h / 2 + radius;
  const theta = (px - cx) / radius;
  const rho = oy - py;
  return [cx + rho * Math.sin(theta), oy - rho * Math.cos(theta)];
}

/** Bounding box `[minX, minY, maxX, maxY]` of a box after bending, before growing by the line width. */
export function bentBox(box: Box, radius: number): [number, number, number, number] {
  const [x, y, w, h] = box;
  const cx = x + w / 2;
  const oy = y + h / 2 + radius;
  const ro = radius + h / 2;
  const ri = radius - h / 2;
  const tm = w / (2 * radius);
  return [cx - ro * Math.sin(tm), oy - ro, cx + ro * Math.sin(tm), oy - ri * Math.cos(tm)];
}

// ---------------------------------------------------------------------------
// Letter balloons (spec/name-pages-v1.md §4.2)
// ---------------------------------------------------------------------------

export interface BalloonParams {
  line_width: number;
  max_em: number;
  min_em: number;
}

export interface Balloon {
  /** Centre of the body. */
  center: [number, number];
  /** Row of the balloon, from 0. */
  row: number;
  /** Where the letter's origin goes. */
  origin: [number, number];
  /** y where the string ends. */
  string_end: number;
}

export type BalloonResult =
  | { ok: true; rows: number; per_row: number; cell: [number, number]; rx: number; ry: number; scale: number; balloons: Balloon[] }
  | { ok: false; code: 'name.too_long' };

/** Lays out one balloon per letter. `inks` are the letters' ink boxes in reading order. */
export function layoutBalloons(inks: InkBox[], box: Box, p: BalloonParams, rtl: boolean): BalloonResult {
  const [x, y, w, h] = box;
  const n = inks.length;
  if (n === 0) return { ok: false, code: 'name.too_long' };
  let best: { r: number; c: number; cw: number; ch: number; rx: number } | undefined;
  for (let r = 1; r <= Math.min(4, n); r++) {
    const c = Math.ceil(n / r);
    const cw = w / c;
    const ch = h / r;
    const rx = Math.min(0.42 * cw, 0.3 * ch);
    if (!best || rx > best.rx + TIE) best = { r, c, cw, ch, rx };
  }
  const { r, c, cw, ch, rx } = best!;
  const ry = 1.2 * rx;
  const lw = p.line_width;
  const L = 1.24 * rx;
  const Lh = 1.24 * ry;
  let s = p.max_em / EM;
  for (const b of inks) s = Math.min(s, (L - lw) / (b[2] - b[0]), (Lh - lw) / (b[3] - b[1]));
  if (s * EM < p.min_em) return { ok: false, code: 'name.too_long' };

  const balloons = inks.map((b, j): Balloon => {
    const i = Math.floor(j / c);
    const q = j - i * c;
    const m = i === r - 1 ? n - i * c : c;
    const rowStart = x + (w - m * cw) / 2;
    const slot = rtl ? m - 1 - q : q;
    const bx = rowStart + (slot + 0.5) * cw;
    const by = y + i * ch + lw / 2 + ry + (q % 2 === 1 ? 0.05 * ch : 0);
    return {
      center: [bx, by],
      row: i,
      origin: [bx - (s * (b[0] + b[2])) / 2, by - (s * (b[1] + b[3])) / 2],
      string_end: y + (i + 1) * ch - lw / 2,
    };
  });
  return { ok: true, rows: r, per_row: c, cell: [cw, ch], rx, ry, scale: s, balloons };
}
