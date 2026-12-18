/**
 * Writes the shared fixtures for drawn pages and trace pages from the
 * reference implementations, so both apps test against the same numbers:
 *
 * - spec/fixtures/drawn/regions.json (spec/drawn-pages-v1.md §4)
 * - spec/fixtures/trace/guides.json (spec/trace-pages-v1.md §4–§5)
 *
 * Run: npm run generate:drawn-fixtures
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { FIXTURE_DIR } from '../src/paths.js';
import { drawnRegions, type PenLine, type XY } from '../src/drawn/regions.js';
import { checkpoints, coveredCount, dots, isTraced, numberPositions, type GuideLine } from '../src/trace/trace.js';

const r1 = (v: number): number => Math.round(v * 10) / 10;

function circlePoints(cx: number, cy: number, r: number, n: number, wobble = 0): XY[] {
  return Array.from({ length: n + 1 }, (_, i) => {
    const a = (2 * Math.PI * i) / n;
    const rr = r + wobble * Math.sin(5 * a);
    return [r1(cx + rr * Math.cos(a)), r1(cy + rr * Math.sin(a))] as XY;
  });
}

const thin = (points: XY[]): PenLine => ({ width: 12, points });
const thick = (points: XY[]): PenLine => ({ width: 24, points });

const drawnCases: Array<{ name: string; note: string; lines: PenLine[] }> = [
  { name: 'empty', note: 'No lines: nothing to color but the page.', lines: [] },
  { name: 'dot', note: 'A single tap leaves a dot, which encloses nothing.', lines: [thick([[600, 800]])] },
  {
    name: 'square',
    note: 'One closed square: one region.',
    lines: [thin([[300, 300], [900, 300], [900, 900], [300, 900], [300, 300]])],
  },
  {
    name: 'square_small_gap',
    note: 'A 30-unit gap is closed for the child: still one region.',
    lines: [thin([[300, 330], [300, 300], [900, 300], [900, 900], [300, 900], [300, 360]])],
  },
  {
    name: 'square_wide_gap',
    note: 'A 200-unit gap leaves the square open: no region.',
    lines: [thin([[300, 500], [300, 300], [900, 300], [900, 900], [300, 900], [300, 700]])],
  },
  {
    name: 'tiny_loop',
    note: 'A loop too small to color is left out.',
    lines: [thin(circlePoints(600, 800, 26, 24))],
  },
  {
    name: 'ring',
    note: 'A circle inside a circle: the outer region has a hole.',
    lines: [thick(circlePoints(600, 800, 400, 96, 12)), thin(circlePoints(600, 800, 180, 64))],
  },
  {
    name: 'house',
    note: 'Walls, a roof, a door, a window and a sun drawn as separate lines.',
    lines: [
      thin([[200, 800], [200, 1300], [1000, 1300], [1000, 800], [200, 800]]),
      thin([[160, 820], [600, 420], [1040, 820]]),
      thick([[520, 1300], [520, 1060], [680, 1060], [680, 1300]]),
      thin([[760, 900], [900, 900], [900, 1010], [760, 1010], [760, 900]]),
      thin(circlePoints(980, 260, 110, 48, 6)),
    ],
  },
  {
    name: 'corner_touch',
    note: 'Two squares that meet at one corner stay two regions.',
    lines: [
      thin([[200, 200], [500, 200], [500, 500], [200, 500], [200, 200]]),
      thin([[500, 500], [800, 500], [800, 800], [500, 800], [500, 500]]),
    ],
  },
  {
    name: 'edge_of_page',
    note: 'A line across a corner of the page closes an area against the page edge; areas touching the edge belong to the page background.',
    lines: [thick([[0, 400], [400, 0]]), thin([[700, 1200], [1100, 1200], [1100, 1550], [700, 1550], [700, 1200]])],
  },
];

const drawn = {
  description:
    'Drawn pages (spec/drawn-pages-v1.md §4): pen lines in SVG units of the 1200 x 1600 viewBox, and the region paths both apps must produce exactly (same ids, same path data).',
  cases: drawnCases.map((c) => {
    const { cell, regions } = drawnRegions(c.lines);
    return { name: c.name, note: c.note, lines: c.lines, expected: { cell, regions: regions.map(({ id, d }) => ({ id, d })) } };
  }),
};

mkdirSync(path.join(FIXTURE_DIR, 'drawn'), { recursive: true });
writeFileSync(path.join(FIXTURE_DIR, 'drawn', 'regions.json'), `${JSON.stringify(drawn, null, 1)}\n`);
for (const c of drawn.cases) console.log(`drawn ${c.name}: ${c.expected.regions.length} regions`);

// ---------------------------------------------------------------------------

const round6 = (p: XY): XY => [Math.round(p[0] * 1e6) / 1e6, Math.round(p[1] * 1e6) / 1e6];

const guideCases: Array<{ name: string; line: GuideLine }> = [
  { name: 'open_straight', line: { closed: false, points: [[100, 100], [300, 100]] } },
  { name: 'open_with_end', line: { closed: false, points: [[100, 100], [100, 230]] } },
  { name: 'open_bent', line: { closed: false, points: [[200, 200], [400, 200], [400, 350]] } },
  { name: 'closed_square', line: { closed: true, points: [[300, 300], [500, 300], [500, 500], [300, 500]] } },
  { name: 'closed_triangle', line: { closed: true, points: [[600, 380], [950, 740], [250, 740]] } },
];

const coverageLine: GuideLine = { closed: false, points: [[200, 800], [1000, 800]] };
const coverageCases: Array<{ name: string; strokes: XY[][] }> = [
  { name: 'nothing', strokes: [] },
  { name: 'exact', strokes: [[[200, 800], [1000, 800]]] },
  { name: 'wobbly_inside_tolerance', strokes: [[[190, 830], [400, 770], [600, 835], [800, 765], [1010, 830]]] },
  { name: 'half', strokes: [[[200, 800], [600, 800]]] },
  { name: 'most_in_two_strokes', strokes: [[[200, 810], [560, 790]], [[600, 800], [920, 805]]] },
  { name: 'too_far', strokes: [[[200, 860], [1000, 860]]] },
  { name: 'taps', strokes: [[[200, 800]], [[600, 800]], [[1000, 800]]] },
];

const numberLines: GuideLine[] = [
  { closed: true, points: [[280, 900], [920, 900], [800, 1080], [400, 1080]] },
  { closed: true, points: [[620, 860], [620, 400], [900, 840]] },
];

const guides = {
  description:
    'Trace pages (spec/trace-pages-v1.md §4–§5): dot positions (tolerance 1e-6), checkpoint counts, number positions (tolerance 1e-6) and coverage of a guide by a child\'s strokes (exact counts).',
  dots: guideCases.map((c) => ({ name: c.name, line: c.line, dots: dots(c.line).map(round6), checkpoints: checkpoints(c.line).length })),
  numbers: { lines: numberLines, positions: numberPositions(numberLines).map(round6) },
  coverage: {
    line: coverageLine,
    cases: coverageCases.map((c) => ({ name: c.name, strokes: c.strokes, ...coveredCount(coverageLine, c.strokes), traced: isTraced(coverageLine, c.strokes) })),
  },
};

mkdirSync(path.join(FIXTURE_DIR, 'trace'), { recursive: true });
writeFileSync(path.join(FIXTURE_DIR, 'trace', 'guides.json'), `${JSON.stringify(guides, null, 1)}\n`);
for (const c of guides.coverage.cases) console.log(`coverage ${c.name}: ${c.covered}/${c.total} traced=${c.traced}`);
