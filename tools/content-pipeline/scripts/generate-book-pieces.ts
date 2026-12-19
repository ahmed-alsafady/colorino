/**
 * Writes content/book-pieces/pieces.json: the pictures children place on
 * their book pages (spec/book-pages-v1.md §2). Every outline is drawn here
 * by hand in a 100 × 100 box with M, L, C and Z only.
 *
 * Run: npm run generate:book-pieces
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { REPO_ROOT } from '../src/paths.js';
import type { PieceLibrary } from '../src/book/pieces.js';

const f = (v: number): string => String(Math.round(v * 10) / 10);

/** A circle as four cubic Béziers. */
function circle(cx: number, cy: number, r: number): string {
  const k = r * 0.5523;
  return [
    `M${f(cx)} ${f(cy - r)}`,
    `C${f(cx + k)} ${f(cy - r)} ${f(cx + r)} ${f(cy - k)} ${f(cx + r)} ${f(cy)}`,
    `C${f(cx + r)} ${f(cy + k)} ${f(cx + k)} ${f(cy + r)} ${f(cx)} ${f(cy + r)}`,
    `C${f(cx - k)} ${f(cy + r)} ${f(cx - r)} ${f(cy + k)} ${f(cx - r)} ${f(cy)}`,
    `C${f(cx - r)} ${f(cy - k)} ${f(cx - k)} ${f(cy - r)} ${f(cx)} ${f(cy - r)}`,
    'Z',
  ].join(' ');
}

function poly(points: Array<[number, number]>, closed = true): string {
  return points.map(([x, y], i) => `${i === 0 ? 'M' : 'L'}${f(x)} ${f(y)}`).join(' ') + (closed ? ' Z' : '');
}

/** A rectangle with rounded corners of radius r. */
function roundRect(x: number, y: number, w: number, h: number, r: number): string {
  const k = r * 0.4477;
  const x1 = x + w, y1 = y + h;
  return [
    `M${f(x + r)} ${f(y)}`, `L${f(x1 - r)} ${f(y)}`, `C${f(x1 - k)} ${f(y)} ${f(x1)} ${f(y + k)} ${f(x1)} ${f(y + r)}`,
    `L${f(x1)} ${f(y1 - r)}`, `C${f(x1)} ${f(y1 - k)} ${f(x1 - k)} ${f(y1)} ${f(x1 - r)} ${f(y1)}`,
    `L${f(x + r)} ${f(y1)}`, `C${f(x + k)} ${f(y1)} ${f(x)} ${f(y1 - k)} ${f(x)} ${f(y1 - r)}`,
    `L${f(x)} ${f(y + r)}`, `C${f(x)} ${f(y + k)} ${f(x + k)} ${f(y)} ${f(x + r)} ${f(y)}`, 'Z',
  ].join(' ');
}

/** A flower head: `n` round petals between valleys at radius r0, reaching out to about r1. */
function petals(cx: number, cy: number, r0: number, r1: number, n: number): string {
  const at = (deg: number, r: number) => [cx + r * Math.cos((deg * Math.PI) / 180), cy + r * Math.sin((deg * Math.PI) / 180)] as const;
  const step = 360 / n;
  const start = -90 - step / 2;
  const [sx, sy] = at(start, r0);
  const parts = [`M${f(sx)} ${f(sy)}`];
  for (let i = 0; i < n; i++) {
    const a0 = start + i * step;
    const a1 = a0 + step;
    const [c1x, c1y] = at(a0 - 6, r1);
    const [c2x, c2y] = at(a1 + 6, r1);
    const [ex, ey] = at(a1, r0);
    parts.push(`C${f(c1x)} ${f(c1y)} ${f(c2x)} ${f(c2y)} ${f(ex)} ${f(ey)}`);
  }
  return parts.join(' ') + ' Z';
}

const rect = (x: number, y: number, w: number, h: number) => poly([[x, y], [x + w, y], [x + w, y + h], [x, y + h]]);

const library: PieceLibrary = {
  pieces_version: 1,
  categories: [
    { id: 'go', title: { en: 'Go', ar: 'مركبات' }, pieces: ['car', 'bus', 'truck', 'rocket', 'boat'] },
    { id: 'sky', title: { en: 'Sky', ar: 'السماء' }, pieces: ['balloon', 'cloud', 'sun', 'moon', 'star'] },
    { id: 'shapes', title: { en: 'Shapes', ar: 'أشكال' }, pieces: ['circle', 'square', 'triangle', 'heart', 'diamond'] },
    { id: 'town', title: { en: 'Town', ar: 'المدينة' }, pieces: ['house', 'tree', 'flower', 'traffic_light', 'fish'] },
  ],
  pieces: [
    {
      id: 'car',
      title: { en: 'Car', ar: 'سيارة' },
      paths: [
        'M8 62 L8 48 C8 44 11 42 15 42 L26 42 L36 26 C38 23 40 22 44 22 L64 22 C68 22 70 23 72 26 L82 42 L86 42 C90 42 92 45 92 49 L92 62 Z',
        poly([[31, 40], [40, 28], [52, 28], [52, 40]]),
        poly([[58, 28], [68, 28], [76, 40], [58, 40]]),
        circle(27, 64, 11),
        circle(73, 64, 11),
        circle(27, 64, 4),
        circle(73, 64, 4),
      ],
    },
    {
      id: 'bus',
      title: { en: 'Bus', ar: 'حافلة' },
      paths: [
        roundRect(6, 18, 88, 54, 8),
        rect(13, 26, 18, 18), rect(37, 26, 18, 18), rect(61, 26, 26, 18),
        circle(26, 74, 10), circle(74, 74, 10),
        circle(26, 74, 4), circle(74, 74, 4),
      ],
    },
    {
      id: 'truck',
      title: { en: 'Truck', ar: 'شاحنة' },
      paths: [
        rect(6, 22, 56, 44),
        poly([[62, 34], [80, 34], [94, 50], [94, 66], [62, 66]]),
        poly([[68, 39], [78, 39], [87, 50], [68, 50]]),
        circle(24, 70, 10), circle(78, 70, 10),
        circle(24, 70, 4), circle(78, 70, 4),
      ],
    },
    {
      id: 'rocket',
      title: { en: 'Rocket', ar: 'صاروخ' },
      paths: [
        'M50 4 C64 16 70 34 68 62 L32 62 C30 34 36 16 50 4 Z',
        circle(50, 32, 9),
        poly([[33, 42], [16, 68], [32, 64]]),
        poly([[67, 42], [84, 68], [68, 64]]),
        poly([[38, 62], [44, 76], [50, 94], [56, 76], [62, 62]]),
      ],
    },
    {
      id: 'boat',
      title: { en: 'Boat', ar: 'قارب' },
      paths: [
        poly([[6, 58], [94, 58], [80, 80], [20, 80]]),
        rect(48, 8, 4, 50),
        poly([[55, 12], [86, 52], [55, 52]]),
        poly([[45, 20], [45, 52], [20, 52]]),
        'M4 90 C14 84 24 96 34 90 C44 84 54 96 64 90 C74 84 84 96 96 90',
      ],
    },
    {
      id: 'balloon',
      title: { en: 'Balloon', ar: 'بالون' },
      paths: [
        'M50 4 C28 4 16 22 16 40 C16 60 34 74 50 76 C66 74 84 60 84 40 C84 22 72 4 50 4 Z',
        poly([[45, 76], [55, 76], [53, 82], [47, 82]]),
        'M50 82 C44 88 56 92 50 98',
      ],
    },
    {
      id: 'cloud',
      title: { en: 'Cloud', ar: 'غيمة' },
      paths: ['M24 74 C12 74 6 66 6 57 C6 47 14 41 24 42 C26 28 36 22 48 22 C60 22 70 30 72 40 C84 39 94 46 94 57 C94 67 87 74 78 74 Z'],
    },
    {
      id: 'sun',
      title: { en: 'Sun', ar: 'شمس' },
      paths: [
        circle(50, 50, 24),
        'M50 4 L50 18', 'M50 82 L50 96', 'M4 50 L18 50', 'M82 50 L96 50',
        'M17 17 L27 27', 'M73 73 L83 83', 'M83 17 L73 27', 'M27 73 L17 83',
      ],
    },
    {
      id: 'moon',
      title: { en: 'Moon', ar: 'قمر' },
      paths: ['M62 6 C36 8 18 28 18 52 C18 76 38 96 64 94 C44 86 34 70 34 50 C34 30 46 14 62 6 Z'],
    },
    {
      id: 'star',
      title: { en: 'Star', ar: 'نجمة' },
      paths: [poly([[50, 4], [61, 37], [96, 37], [68, 58], [79, 92], [50, 71], [21, 92], [32, 58], [4, 37], [39, 37]])],
    },
    { id: 'circle', title: { en: 'Circle', ar: 'دائرة' }, paths: [circle(50, 50, 44)] },
    { id: 'square', title: { en: 'Square', ar: 'مربع' }, paths: [rect(8, 8, 84, 84)] },
    { id: 'triangle', title: { en: 'Triangle', ar: 'مثلث' }, paths: [poly([[50, 6], [94, 90], [6, 90]])] },
    {
      id: 'heart',
      title: { en: 'Heart', ar: 'قلب' },
      paths: ['M50 90 C20 68 4 52 4 32 C4 17 16 7 30 7 C40 7 46 13 50 21 C54 13 60 7 70 7 C84 7 96 17 96 32 C96 52 80 68 50 90 Z'],
    },
    { id: 'diamond', title: { en: 'Diamond', ar: 'معيّن' }, paths: [poly([[50, 4], [90, 50], [50, 96], [10, 50]])] },
    {
      id: 'house',
      title: { en: 'House', ar: 'بيت' },
      paths: [
        poly([[50, 8], [92, 44], [8, 44]]),
        rect(18, 44, 64, 50),
        rect(42, 64, 16, 30),
        rect(25, 54, 12, 12),
        rect(63, 54, 12, 12),
      ],
    },
    {
      id: 'tree',
      title: { en: 'Tree', ar: 'شجرة' },
      paths: [
        'M50 4 C30 4 18 20 22 36 C10 42 12 64 28 66 C34 74 66 74 72 66 C88 64 90 42 78 36 C82 20 70 4 50 4 Z',
        rect(43, 70, 14, 26),
      ],
    },
    {
      id: 'flower',
      title: { en: 'Flower', ar: 'وردة' },
      paths: [
        petals(50, 38, 19, 42, 5),
        circle(50, 38, 11),
        rect(45, 70, 10, 26),
        'M53 84 C60 74 70 74 76 70 C72 80 62 84 53 84 Z',
      ],
    },
    {
      id: 'traffic_light',
      title: { en: 'Traffic light', ar: 'إشارة مرور' },
      paths: [
        roundRect(30, 4, 40, 72, 7),
        circle(50, 19, 9), circle(50, 40, 9), circle(50, 61, 9),
        rect(45, 76, 10, 20),
      ],
    },
    {
      id: 'fish',
      title: { en: 'Fish', ar: 'سمكة' },
      paths: [
        'M8 50 C20 28 46 22 66 34 C70 36 72 38 74 40 L94 26 L90 50 L94 74 L74 60 C72 62 70 64 66 66 C46 78 20 72 8 50 Z',
        circle(26, 46, 4),
        'M52 32 C56 42 56 58 52 68',
      ],
    },
  ],
};

const dir = path.join(REPO_ROOT, 'content', 'book-pieces');
mkdirSync(dir, { recursive: true });
writeFileSync(path.join(dir, 'pieces.json'), JSON.stringify(library, null, 1) + '\n');
console.log(`wrote ${library.pieces.length} pieces`);
