import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { drawnRegions, type PenLine } from '../src/drawn/regions.js';
import {
  BOOK_GAP, DEFAULT_SIZE, MIN_SIZE, flattenSubpath, insidePolygon, placementLines, pieceMap, r1,
  type PieceDef, type PieceLibrary, type Placement,
} from '../src/book/pieces.js';
import { REPO_ROOT } from '../src/paths.js';
import { fixture, readJson } from './helpers.js';

interface BookFixture {
  pieces: PieceDef[];
  cases: Array<{ name: string; placements: Placement[]; expected: { lines: PenLine[]; cell: number; region_ids: string[] } }>;
}

const fx = readJson<BookFixture>(fixture('book', 'lines.json'));
const library = JSON.parse(readFileSync(path.join(REPO_ROOT, 'content', 'book-pieces', 'pieces.json'), 'utf8')) as PieceLibrary;

describe('book page lines (spec/fixtures/book/lines.json)', () => {
  const map = new Map(fx.pieces.map((p) => [p.id, p]));
  for (const c of fx.cases) {
    it(`${c.name} matches the fixture`, () => {
      const lines = placementLines(c.placements, map);
      expect(lines).toEqual(c.expected.lines);
      const regions = drawnRegions(lines, undefined, BOOK_GAP);
      expect(regions.cell).toBe(c.expected.cell);
      expect(regions.regions.map((r) => r.id)).toEqual(c.expected.region_ids);
    });
  }

  it('the fixture pieces are the ones in the library', () => {
    const lib = pieceMap(library);
    for (const p of fx.pieces) expect(lib.get(p.id)).toEqual(p);
  });

  it('hides the outline of a picture behind the one in front', () => {
    const c = fx.cases.find((x) => x.name === 'balloon_over_cloud')!;
    const alone = placementLines([c.placements[0]!], map);
    const covered = c.expected.lines.slice(0, c.expected.lines.length - 3);
    expect(covered.length).toBeGreaterThan(alone.length);
    const count = (ls: PenLine[]) => ls.reduce((s, l) => s + l.points.length, 0);
    expect(count(covered)).toBeLessThan(count(alone));
  });
});

describe('the piece library (content/book-pieces/pieces.json)', () => {
  const map = pieceMap(library);

  it('every piece parses and stays in its 100 box', () => {
    for (const p of library.pieces) for (const d of p.paths) expect(() => flattenSubpath(d), p.id).not.toThrow();
  });

  it('every category lists known pieces, and every piece is in a category', () => {
    const listed = new Set(library.categories.flatMap((c) => c.pieces));
    for (const id of listed) expect(map.has(id), id).toBe(true);
    for (const p of library.pieces) expect(listed.has(p.id), p.id).toBe(true);
    expect(new Set(library.pieces.map((p) => p.id)).size).toBe(library.pieces.length);
  });

  it('every piece has something to color at the smallest and the default size', () => {
    for (const p of library.pieces) {
      for (const size of [MIN_SIZE, DEFAULT_SIZE]) {
        const lines = placementLines([{ piece: p.id, x: 600, y: 800, size, turn: 0, flip: false }], map);
        expect(drawnRegions(lines, undefined, BOOK_GAP).regions.length, `${p.id} at ${size}`).toBeGreaterThan(0);
      }
    }
  });

  it('every piece has English and Arabic names', () => {
    for (const p of [...library.pieces, ...library.categories]) {
      expect(p.title.en.length).toBeGreaterThan(0);
      expect(p.title.ar).toMatch(/[\u0600-\u06FF]/);
    }
  });
});

describe('book page helpers', () => {
  it('rounds half up to 1 decimal', () => {
    expect(r1(1.25)).toBe(1.3);
    expect(r1(-1.25)).toBe(-1.2);
    expect(r1(2)).toBe(2);
  });

  it('rejects path data outside the profile of pieces', () => {
    expect(() => flattenSubpath('M0 0 Q10 10 20 20')).toThrow();
    expect(() => flattenSubpath('M0 0 L120 0')).toThrow();
    expect(() => flattenSubpath('L0 0')).toThrow();
  });

  it('tests inside with the even-odd rule', () => {
    const square = { points: [[0, 0], [10, 0], [10, 10], [0, 10], [0, 0]] as Array<[number, number]>, minX: 0, minY: 0, maxX: 10, maxY: 10 };
    expect(insidePolygon(square, [5, 5])).toBe(true);
    expect(insidePolygon(square, [15, 5])).toBe(false);
  });
});
