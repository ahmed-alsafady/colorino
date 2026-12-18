/**
 * Generates the name page templates (spec/name-pages-v1.md §3, ADR 014):
 * decoration pages with Rino, stars, hearts and balloons around one or two
 * empty name boxes. The app draws the child's name into the boxes on the
 * device. Original work built from simple shapes with scripts/lib/draw.ts.
 *
 * Run: npm run generate:name-templates
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { NAME_TEMPLATE_DIR, type NameTemplate } from '../src/names/templates.js';
import {
  arc,
  blob,
  circle,
  curve,
  cw,
  ellipse,
  rounded,
  star,
  writePage,
  type Page,
  type Poly,
  type Pt,
  type Region,
} from './lib/draw.js';

const NOTES = 'Name page template (decorations only). Drawn from geometric primitives by tools/content-pipeline/scripts/generate-name-templates.ts.';

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

/** Maps a point of brand/mascot/rino.svg (120 × 120, centred on 60,60) onto the page. */
function rinoTransform(cx: number, cy: number, scale: number, rotDeg: number): (p: Pt) => Pt {
  const t = (rotDeg * Math.PI) / 180;
  return ([x, y]) => {
    const dx = (x - 60) * scale;
    const dy = (y - 60) * scale;
    return [cx + dx * Math.cos(t) - dy * Math.sin(t), cy + dx * Math.sin(t) + dy * Math.cos(t)];
  };
}

/**
 * Rino the crayon, after brand/mascot/rino.svg: body, tip and label
 * band as regions; eyes and smile as line art.
 */
function rino(prefix: string, cx: number, cy: number, scale: number, rotDeg: number): { regions: Region[]; dots: Poly[]; lines: Pt[][] } {
  const T = rinoTransform(cx, cy, scale, rotDeg);
  const map = (p: Poly): Poly => cw(p.map(T));
  const body = map(rounded([[38, 38], [82, 38], [82, 110], [38, 110]], 12));
  const tip = map(rounded([[42, 41], [56, 14], [64, 14], [78, 41]], 4));
  const band = map(rounded([[38, 84], [82, 84], [82, 98], [38, 98]], 2));
  const dots = [map(circle(51, 58, 3.2)), map(circle(69, 58, 3.2))];
  const smile = arc(60, 62, 9, 30, 150).map(T);
  return {
    regions: [
      { id: `${prefix}tip`, en: 'Crayon tip', ar: 'رأس القلم', shapes: [tip] },
      { id: `${prefix}body`, en: 'Rino', ar: 'رينو', shapes: [body] },
      { id: `${prefix}band`, en: 'Label band', ar: 'شريط الملصق', shapes: [band] },
    ],
    dots,
    lines: [smile],
  };
}

/** A heart centred on (cx, cy), `size` wide. */
function heart(cx: number, cy: number, size: number, rotDeg = 0): Poly {
  const pts: Pt[] = [];
  const k = size / 34;
  const r = (rotDeg * Math.PI) / 180;
  for (let i = 0; i < 160; i++) {
    const t = (2 * Math.PI * i) / 160;
    const x = 16 * Math.sin(t) ** 3 * k;
    const y = -(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)) * k;
    pts.push([cx + x * Math.cos(r) - y * Math.sin(r), cy + 1.5 * k + x * Math.sin(r) + y * Math.cos(r)]);
  }
  return cw(pts);
}

const sparkle = (x: number, y: number, r: number, rot = -90): Poly => star(x, y, r, r * 0.42, 4, Math.max(3, r * 0.12), rot);
const bigStar = (x: number, y: number, r: number, rot = -90): Poly => star(x, y, r, r * 0.5, 5, r * 0.14, rot);

/** A balloon with a little knot; its string is returned as an open line. */
function balloon(cx: number, cy: number, rx: number, ry: number, tilt: number, stringTo: Pt): { shapes: Poly[]; string: Pt[] } {
  const body = ellipse(cx, cy, rx, ry, tilt);
  const t = (tilt * Math.PI) / 180;
  const bottom: Pt = [cx - ry * Math.sin(t), cy + ry * Math.cos(t)];
  const knot = rounded([[bottom[0], bottom[1] - 6], [bottom[0] + 16, bottom[1] + 22], [bottom[0] - 16, bottom[1] + 22]], 5);
  const from: Pt = [bottom[0], bottom[1] + 22];
  const mid: Pt = [(from[0] + stringTo[0]) / 2 + 30, (from[1] + stringTo[1]) / 2];
  return { shapes: [body, knot], string: curve([from, mid, stringTo]) };
}

/** A puffy cloud from overlapping circles, as one blob outline. */
function cloud(cx: number, cy: number, w: number): Poly {
  const h = w * 0.45;
  return blob([
    [cx - w / 2, cy + h * 0.25],
    [cx - w * 0.42, cy - h * 0.15],
    [cx - w * 0.22, cy - h * 0.45],
    [cx + w * 0.02, cy - h * 0.6],
    [cx + w * 0.26, cy - h * 0.4],
    [cx + w * 0.46, cy - h * 0.1],
    [cx + w / 2, cy + h * 0.3],
    [cx, cy + h * 0.42],
  ]);
}

/** Gentle hills across the bottom of the page. */
const hills = (y: number): Poly => blob([[-60, y + 30], [300, y - 20], [650, y + 25], [950, y - 15], [1260, y + 20], [1260, 1660], [-60, 1660]]);

function writeTemplate(page: Page, meta: Omit<NameTemplate, 'template_id' | 'version' | 'title' | 'names'>): void {
  writePage(page, NOTES, NAME_TEMPLATE_DIR);
  const template: NameTemplate = {
    template_id: page.id,
    version: 1,
    names: meta.boxes.length as 1 | 2,
    title: page.title,
    ...meta,
  };
  const dir = path.join(NAME_TEMPLATE_DIR, page.id);
  mkdirSync(dir, { recursive: true });
  writeFileSync(path.join(dir, 'name-template.json'), `${JSON.stringify(template, null, 2)}\n`);
}

const ONE_NAME = { line_width: 14, max_em: 440, min_em: 130, line_pitch: 1.05, tracking_em: 0.06 };
const TWO_NAMES = { line_width: 14, max_em: 360, min_em: 110, line_pitch: 1.05, tracking_em: 0.06 };

// ---------------------------------------------------------------------------
// Stars and Rino (one name)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 250, 1270, 3.6, -20);
  writeTemplate(
    {
      id: 'name_stars',
      title: { en: 'Stars and Rino', ar: 'نجوم ورينو' },
      regions: [
        { id: 'hills', en: 'Hills', ar: 'التلال', shapes: [hills(1490)] },
        { id: 'big_star', en: 'Big star', ar: 'النجمة الكبيرة', shapes: [bigStar(600, 250, 175)] },
        { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: [bigStar(255, 300, 105, -80), bigStar(945, 300, 105, -100)] },
        {
          id: 'sparkles',
          en: 'Sparkles',
          ar: 'اللمعات',
          shapes: [sparkle(105, 110, 55), sparkle(1095, 110, 55), sparkle(410, 95, 50), sparkle(790, 95, 50), sparkle(700, 1180, 55), sparkle(1110, 1130, 50)],
        },
        { id: 'hearts', en: 'Hearts', ar: 'القلوب', shapes: [heart(900, 1250, 150, -12), heart(1060, 1400, 100, 14)] },
        ...r.regions,
      ],
      dots: r.dots,
      lines: r.lines.map((points) => ({ points })),
    },
    { boxes: [[80, 470, 1040, 560]], ...ONE_NAME },
  );
}

// ---------------------------------------------------------------------------
// Balloons (one name)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 960, 1280, 3.4, 16);
  const b1 = balloon(300, 230, 120, 150, -12, [420, 455]);
  const b2 = balloon(600, 190, 130, 160, 0, [600, 455]);
  const b3 = balloon(900, 230, 120, 150, 12, [780, 455]);
  writeTemplate(
    {
      id: 'name_balloons',
      title: { en: 'Balloons', ar: 'البالونات' },
      regions: [
        { id: 'grass', en: 'Grass', ar: 'العشب', shapes: [hills(1500)] },
        { id: 'cloud', en: 'Cloud', ar: 'الغيمة', shapes: [cloud(190, 1215, 240)] },
        { id: 'balloon_left', en: 'Left balloon', ar: 'البالون الأيسر', shapes: b1.shapes },
        { id: 'balloon_right', en: 'Right balloon', ar: 'البالون الأيمن', shapes: b3.shapes },
        { id: 'balloon_middle', en: 'Middle balloon', ar: 'البالون الأوسط', shapes: b2.shapes },
        {
          id: 'flowers',
          en: 'Flowers',
          ar: 'الأزهار',
          shapes: [star(330, 1350, 80, 44, 6, 18), star(570, 1395, 70, 38, 6, 16)],
        },
        { id: 'flower_middles', en: 'Flower middles', ar: 'وسط الأزهار', shapes: [circle(330, 1350, 30), circle(570, 1395, 26)] },
        { id: 'sparkles', en: 'Sparkles', ar: 'اللمعات', shapes: [sparkle(110, 120, 50), sparkle(1095, 120, 50), sparkle(720, 1150, 50)] },
        ...r.regions,
      ],
      dots: r.dots,
      lines: [...r.lines, b1.string, b2.string, b3.string].map((points) => ({ points, width: 10 })),
    },
    { boxes: [[80, 500, 1040, 540]], ...ONE_NAME },
  );
}

// ---------------------------------------------------------------------------
// Hearts (two names)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 600, 1458, 2.4, -8);
  writeTemplate(
    {
      id: 'name_hearts_pair',
      title: { en: 'Two names with a heart', ar: 'اسمان وقلب' },
      regions: [
        { id: 'big_heart', en: 'Big heart', ar: 'القلب الكبير', shapes: [heart(600, 775, 180)] },
        { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: [bigStar(340, 775, 75, -80), bigStar(860, 775, 75, -100)] },
        {
          id: 'sparkles',
          en: 'Sparkles',
          ar: 'اللمعات',
          shapes: [sparkle(110, 110, 55), sparkle(1090, 110, 55), sparkle(600, 105, 50), sparkle(150, 775, 50), sparkle(1050, 775, 50)],
        },
        { id: 'hearts', en: 'Little hearts', ar: 'القلوب الصغيرة', shapes: [heart(300, 1470, 120, -14), heart(900, 1470, 120, 14)] },
        ...r.regions,
      ],
      dots: r.dots,
      lines: r.lines.map((points) => ({ points })),
    },
    {
      boxes: [
        [80, 220, 1040, 430],
        [80, 890, 1040, 420],
      ],
      ...TWO_NAMES,
    },
  );
}
