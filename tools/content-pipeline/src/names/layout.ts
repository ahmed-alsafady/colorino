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
