/**
 * Writes spec/fixtures/book/lines.json from the reference implementation
 * (spec/book-pages-v1.md §4–§5), so both apps test against the same numbers.
 *
 * Run: npm run generate:book-fixtures
 */
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { FIXTURE_DIR, REPO_ROOT } from '../src/paths.js';
import { drawnRegions } from '../src/drawn/regions.js';
import { BOOK_GAP, placementLines, pieceMap, type PieceLibrary, type Placement } from '../src/book/pieces.js';

const library = JSON.parse(readFileSync(path.join(REPO_ROOT, 'content', 'book-pieces', 'pieces.json'), 'utf8')) as PieceLibrary;
const used = ['car', 'star', 'balloon', 'cloud', 'sun', 'heart', 'square'];
const pieces = library.pieces.filter((p) => used.includes(p.id));
const map = pieceMap(library);

const at = (piece: string, x: number, y: number, size: number, turn = 0, flip = false): Placement => ({ piece, x, y, size, turn, flip });

const cases: Array<{ name: string; note: string; placements: Placement[] }> = [
  { name: 'empty', note: 'No pictures: no lines.', placements: [] },
  { name: 'square', note: 'One square, straight lines only, resampled to steps of at most 8.', placements: [at('square', 600, 800, 400)] },
  { name: 'heart', note: 'Cubic curves flattened in 16 steps.', placements: [at('heart', 600, 800, 500)] },
  { name: 'star_turned_flipped', note: 'A quarter and an eighth turn, and a mirror image.', placements: [at('star', 400, 500, 360, 1, false), at('star', 800, 1100, 360, 2, true)] },
  { name: 'car_flipped', note: 'A car facing the other way: closed shapes inside closed shapes.', placements: [at('car', 600, 800, 700, 0, true)] },
  { name: 'balloon_over_cloud', note: 'The balloon is in front: the cloud outline stops where the balloon covers it.', placements: [at('cloud', 600, 800, 600), at('balloon', 700, 760, 400)] },
  { name: 'sun_open_lines', note: 'Open lines (rays) hide nothing behind them; the square behind the sun disc is cut.', placements: [at('square', 600, 800, 300), at('sun', 600, 800, 500)] },
  { name: 'off_the_page', note: 'A picture partly past the edge of the page.', placements: [at('heart', 80, 100, 400, 0, false)] },
];

const out = {
  description:
    'Book pages (spec/book-pages-v1.md §4): pictures placed on a page, and the pen lines both apps must produce exactly. The lines then make regions as in spec/drawn-pages-v1.md §4 with gap 4; region counts are given as a check.',
  pieces,
  cases: cases.map((c) => {
    const lines = placementLines(c.placements, map);
    const regions = drawnRegions(lines, undefined, BOOK_GAP);
    return { ...c, expected: { lines, cell: regions.cell, region_ids: regions.regions.map((r) => r.id) } };
  }),
};
const dir = path.join(FIXTURE_DIR, 'book');
mkdirSync(dir, { recursive: true });
writeFileSync(path.join(dir, 'lines.json'), JSON.stringify(out) + '\n');
for (const c of out.cases) console.log(c.name, c.expected.lines.length, 'lines', c.expected.region_ids.length, 'regions');
