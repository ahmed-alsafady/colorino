/**
 * Reference implementation of spec/book-pages-v1.md §3–§4: turning the
 * pictures a child placed on a book page into pen lines. The lines then go
 * through the drawn-page steps (spec/drawn-pages-v1.md §4–§6) unchanged.
 *
 * Every step uses only +, −, ×, ÷, square root and floor on doubles, in the
 * order written in the spec, so both apps produce exactly the same points
 * (fixtures: spec/fixtures/book/lines.json).
 */
import type { PenLine, XY } from '../drawn/regions.js';

export interface LocalizedText {
  en: string;
  ar: string;
}

/** One picture in the library: outlines in a 100 × 100 box (spec §2). */
export interface PieceDef {
  id: string;
  title: LocalizedText;
  /** One subpath each: absolute `M`, `L`, `C`, optional final `Z`. */
  paths: string[];
}

export interface PieceCategory {
  id: string;
  title: LocalizedText;
  pieces: string[];
}

export interface PieceLibrary {
  pieces_version: 1;
  categories: PieceCategory[];
  pieces: PieceDef[];
}

/** A picture on a page (spec §3). */
export interface Placement {
  piece: string;
  /** Centre, in page units. */
  x: number;
  y: number;
  /** Side of the picture's square box, in page units. */
  size: number;
  /** Turns of 45° clockwise, 0–7. */
  turn: number;
  /** Mirrored left to right before turning. */
  flip: boolean;
}

export const BOOK_LINE_WIDTH = 12;
export const BOX = 100;
export const CURVE_STEPS = 16;
export const MAX_STEP = 8;
export const BISECT_STEPS = 12;
/** Extra closing radius for book pages (spec §5): outlines are closed already. */
export const BOOK_GAP = 4;
export const MIN_SIZE = 300;
export const DEFAULT_SIZE = 450;
export const MAX_SIZE = 1100;
export const MAX_PLACEMENTS = 40;
export const MAX_LINES = 500;
export const MAX_POINTS = 2000;

const H = 0.7071067811865476;
/** cos and sin of each turn (spec §4.2). Exact table, no trigonometry. */
export const TURNS: Array<[number, number]> = [
  [1, 0], [H, H], [0, 1], [-H, H], [-1, 0], [-H, -H], [0, -1], [H, -H],
];

/** Rounds to 1 decimal: floor(v · 10 + 0.5) / 10 (spec §4.1). */
export const r1 = (v: number): number => Math.floor(v * 10 + 0.5) / 10;

export interface LocalSubpath {
  points: XY[];
  closed: boolean;
}

export class PieceError extends Error {}

/** Parses and flattens one subpath of a piece (spec §2, §4.1). */
export function flattenSubpath(d: string): LocalSubpath {
  const tokens = d.trim().match(/[MLCZ]|-?\d+(?:\.\d+)?/g) ?? [];
  if (tokens.join('').replace(/\s/g, '') !== d.replace(/[\s,]+/g, '')) throw new PieceError(`unexpected characters in "${d}"`);
  let i = 0;
  const num = (): number => {
    const t = tokens[i++];
    if (t === undefined || !/^-?\d/.test(t)) throw new PieceError(`number expected in "${d}"`);
    const v = Number(t);
    if (v < 0 || v > BOX) throw new PieceError(`coordinate ${v} outside the 100 box in "${d}"`);
    return v;
  };
  if (tokens[i++] !== 'M') throw new PieceError(`subpath must start with M: "${d}"`);
  const points: XY[] = [[num(), num()]];
  let closed = false;
  while (i < tokens.length) {
    const cmd = tokens[i++];
    if (closed) throw new PieceError(`Z must be last: "${d}"`);
    if (cmd === 'L') {
      points.push([num(), num()]);
    } else if (cmd === 'C') {
      const [x0, y0] = points[points.length - 1]!;
      const x1 = num(), y1 = num(), x2 = num(), y2 = num(), x3 = num(), y3 = num();
      for (let k = 1; k <= CURVE_STEPS; k++) {
        const t = k / CURVE_STEPS;
        const u = 1 - t;
        const x = u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3;
        const y = u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3;
        points.push([x, y]);
      }
    } else if (cmd === 'Z') {
      closed = true;
      const first = points[0]!;
      const last = points[points.length - 1]!;
      if (first[0] !== last[0] || first[1] !== last[1]) points.push([first[0], first[1]]);
    } else {
      throw new PieceError(`unsupported command ${cmd} in "${d}"`);
    }
  }
  if (points.length < 2) throw new PieceError(`subpath needs at least two points: "${d}"`);
  return { points, closed };
}

/** Moves a point of the 100 box onto the page (spec §4.2), rounded. */
export function placePoint(p: XY, pl: Placement): XY {
  const [c, s] = TURNS[pl.turn]!;
  const dx = pl.flip ? 50 - p[0] : p[0] - 50;
  const dy = p[1] - 50;
  const rx = dx * c - dy * s;
  const ry = dx * s + dy * c;
  const k = pl.size / BOX;
  return [r1(pl.x + rx * k), r1(pl.y + ry * k)];
}

function dedupe(points: XY[]): XY[] {
  const out: XY[] = [];
  for (const p of points) {
    const last = out[out.length - 1];
    if (!last || last[0] !== p[0] || last[1] !== p[1]) out.push(p);
  }
  return out;
}

/** Adds points so no step is longer than 8 units (spec §4.3). */
export function resample(points: XY[]): XY[] {
  const out: XY[] = points.length > 0 ? [points[0]!] : [];
  for (let k = 1; k < points.length; k++) {
    const a = points[k - 1]!;
    const b = points[k]!;
    const dx = b[0] - a[0];
    const dy = b[1] - a[1];
    const n = Math.ceil(Math.sqrt(dx * dx + dy * dy) / MAX_STEP);
    for (let m = 1; m < n; m++) out.push([r1(a[0] + (dx * m) / n), r1(a[1] + (dy * m) / n)]);
    out.push(b);
  }
  return dedupe(out);
}

interface Polygon {
  points: XY[];
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
}

function polygon(points: XY[]): Polygon {
  let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
  for (const [x, y] of points) {
    if (x < minX) minX = x;
    if (y < minY) minY = y;
    if (x > maxX) maxX = x;
    if (y > maxY) maxY = y;
  }
  return { points, minX, minY, maxX, maxY };
}

/** Even-odd crossing test (spec §4.4). */
export function insidePolygon(poly: Polygon, p: XY): boolean {
  if (p[0] < poly.minX || p[0] > poly.maxX || p[1] < poly.minY || p[1] > poly.maxY) return false;
  const pts = poly.points;
  let inside = false;
  for (let k = 0, m = pts.length - 1; k < pts.length; m = k++) {
    const a = pts[k]!;
    const b = pts[m]!;
    if (a[1] > p[1] !== b[1] > p[1] && p[0] < ((b[0] - a[0]) * (p[1] - a[1])) / (b[1] - a[1]) + a[0]) inside = !inside;
  }
  return inside;
}

/** Splits a long line so no line has more than 2000 points (spec §4.5). */
function capPoints(points: XY[]): XY[][] {
  const out: XY[][] = [];
  let start = 0;
  while (points.length - start > MAX_POINTS) {
    out.push(points.slice(start, start + MAX_POINTS));
    start += MAX_POINTS - 1;
  }
  out.push(points.slice(start));
  return out;
}

/**
 * The pen lines of a book page (spec §4): every outline of every picture,
 * on the page, with the parts hidden behind pictures in front left out.
 */
export function placementLines(placements: Placement[], library: Map<string, PieceDef>): PenLine[] {
  const placed = placements.slice(0, MAX_PLACEMENTS).map((pl) => {
    const def = library.get(pl.piece);
    if (!def) return { subpaths: [] as Array<{ points: XY[]; closed: boolean }> };
    return {
      subpaths: def.paths.map((d) => {
        const local = flattenSubpath(d);
        return { points: dedupe(local.points.map((p) => placePoint(p, pl))), closed: local.closed };
      }),
    };
  });
  const silhouettes: Polygon[][] = placed.map((p) => p.subpaths.filter((s) => s.closed && s.points.length >= 3).map((s) => polygon(s.points)));
  const lines: PenLine[] = [];
  placed.forEach((p, index) => {
    const front = silhouettes.slice(index + 1).flat();
    const hidden = (q: XY): boolean => front.some((poly) => insidePolygon(poly, q));
    const boundary = (visible: XY, covered: XY): XY => {
      let lo = visible;
      let hi = covered;
      for (let k = 0; k < BISECT_STEPS; k++) {
        const mid: XY = [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2];
        if (hidden(mid)) hi = mid;
        else lo = mid;
      }
      return [r1(lo[0]), r1(lo[1])];
    };
    for (const sub of p.subpaths) {
      const pts = resample(sub.points);
      const shown = pts.map((q) => !hidden(q));
      let current: XY[] = [];
      const finish = () => {
        const kept = dedupe(current);
        if (kept.length >= 2) for (const chunk of capPoints(kept)) lines.push({ width: BOOK_LINE_WIDTH, points: chunk });
        current = [];
      };
      for (let k = 0; k < pts.length; k++) {
        if (shown[k]) {
          if (k > 0 && !shown[k - 1]) current.push(boundary(pts[k]!, pts[k - 1]!));
          current.push(pts[k]!);
        } else if (k > 0 && shown[k - 1]) {
          current.push(boundary(pts[k - 1]!, pts[k]!));
          finish();
        }
      }
      finish();
    }
  });
  return lines.slice(0, MAX_LINES);
}

export function pieceMap(library: PieceLibrary): Map<string, PieceDef> {
  return new Map(library.pieces.map((p) => [p.id, p]));
}
