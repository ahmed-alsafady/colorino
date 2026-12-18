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
  rotate,
  roundRect,
  rounded,
  star,
  tube,
  writePage,
  type Page,
  type Poly,
  type Pt,
  type Region,
  band,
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

// ---------------------------------------------------------------------------
// More pieces
// ---------------------------------------------------------------------------

/** A fish facing right (dir 1) or left (dir -1): body and tail as one shape list; eye as a dot. */
function fish(cx: number, cy: number, size: number, dir: 1 | -1): { shapes: Poly[]; eye: Poly } {
  const body = ellipse(cx, cy, size, size * 0.6);
  const back = cx - dir * size * 0.85;
  const tail = rounded(
    [
      [back, cy],
      [back - dir * size * 0.7, cy - size * 0.55],
      [back - dir * size * 0.7, cy + size * 0.55],
    ],
    size * 0.12,
  );
  return { shapes: [body, tail], eye: circle(cx + dir * size * 0.5, cy - size * 0.12, Math.max(4, size * 0.09)) };
}

/** Seaweed: a wavy upright ribbon. */
function seaweed(x: number, bottom: number, height: number, sway: number, width: number): Poly {
  const pts: Pt[] = [];
  for (let i = 0; i <= 5; i++) pts.push([x + (i % 2 === 0 ? 0 : sway), bottom - (height * i) / 5]);
  return tube(curve(pts), width);
}

/** A crown: five points topped by pearls, a band along the bottom and jewels on the band. */
function crown(cx: number, top: number, w: number, h: number): { body: Poly; band: Poly; balls: Poly[]; jewels: Poly[] } {
  const x0 = cx - w / 2;
  const x1 = cx + w / 2;
  const base = top + h;
  const valley = top + h * 0.5;
  const peaks = 5;
  const tipY = (i: number) => (i === 0 || i === peaks - 1 ? top + h * 0.12 : top);
  // Left edge up to the first tip, then valley and tip in turn, then down the right edge.
  const pts: Pt[] = [[x0, base]];
  for (let i = 0; i < peaks; i++) {
    const a = x0 + (w * i) / (peaks - 1);
    if (i > 0) pts.push([a - w / (2 * (peaks - 1)), valley]);
    pts.push([a, tipY(i)]);
  }
  pts.push([x1, base]);
  const body = rounded(pts, 8);
  const bandTop = top + h * 0.7;
  const band = roundRect(x0 - 10, bandTop, x1 + 10, base + 8, 10);
  const balls = Array.from({ length: peaks }, (_, i) => circle(x0 + (w * i) / (peaks - 1), tipY(i) - 16, 18));
  const mid = (bandTop + base + 8) / 2;
  const jewels = [circle(cx, mid, 15), circle(cx - w * 0.3, mid, 12), circle(cx + w * 0.3, mid, 12)];
  return { body, band, balls, jewels };
}

/** A tower: wall with battlements and a pointed roof. */
function tower(x0: number, x1: number, top: number, bottom: number): { wall: Poly; roof: Poly; window: Poly } {
  const wall = rounded([[x0, top], [x1, top], [x1, bottom], [x0, bottom]], 4);
  const roof = rounded([[x0 - 26, top + 2], [(x0 + x1) / 2, top - (x1 - x0) * 0.85], [x1 + 26, top + 2]], 10);
  const window = roundRect((x0 + x1) / 2 - 26, top + 80, (x0 + x1) / 2 + 26, top + 170, 26);
  return { wall, roof, window };
}

/** A rocket pointing up, centred on (cx, cy), then turned by `deg`. */
function rocket(cx: number, cy: number, s: number, deg: number): { body: Poly; window: Poly; fins: Poly[]; flame: Poly } {
  const T = (p: Poly) => rotate(p, deg, [cx, cy]);
  const body = blob([
    [cx, cy - 2.1 * s],
    [cx + 0.55 * s, cy - 1.2 * s],
    [cx + 0.62 * s, cy + 0.2 * s],
    [cx + 0.5 * s, cy + 1.2 * s],
    [cx - 0.5 * s, cy + 1.2 * s],
    [cx - 0.62 * s, cy + 0.2 * s],
    [cx - 0.55 * s, cy - 1.2 * s],
  ]);
  const window = circle(cx, cy - 0.6 * s, 0.32 * s);
  const fins = [
    rounded([[cx + 0.5 * s, cy + 0.35 * s], [cx + 1.05 * s, cy + 1.25 * s], [cx + 0.95 * s, cy + 1.55 * s], [cx + 0.45 * s, cy + 1.2 * s]], 12),
    rounded([[cx - 0.5 * s, cy + 0.35 * s], [cx - 0.45 * s, cy + 1.2 * s], [cx - 0.95 * s, cy + 1.55 * s], [cx - 1.05 * s, cy + 1.25 * s]], 12),
  ];
  const flame = blob([[cx - 0.36 * s, cy + 1.3 * s], [cx + 0.36 * s, cy + 1.3 * s], [cx + 0.22 * s, cy + 1.9 * s], [cx, cy + 2.35 * s], [cx - 0.22 * s, cy + 1.9 * s]]);
  return { body: T(body), window: T(window), fins: fins.map(T), flame: T(flame) };
}

/** Part of an elliptical ring between `from` and `to` degrees (0 = right, 90 = down), turned by `tilt`. */
function ringPart(cx: number, cy: number, rx: number, ry: number, thick: number, from: number, to: number, tilt: number): Poly {
  const pts = (a: number, b: number, ox: number, oy: number): Pt[] => {
    const n = 60;
    return Array.from({ length: n + 1 }, (_, i) => {
      const t = ((a + ((b - a) * i) / n) * Math.PI) / 180;
      return [cx + ox * Math.cos(t), cy + oy * Math.sin(t)] as Pt;
    });
  };
  const outer = pts(from, to, rx, ry);
  const inner = pts(to, from, rx - thick, ry - thick * 0.45);
  return rotate(cw([...outer, ...inner]), tilt, [cx, cy]);
}

/** The sun: a disc and rounded rays. */
function sun(cx: number, cy: number, r: number): { disc: Poly; rays: Poly[] } {
  const rays = Array.from({ length: 8 }, (_, i) => {
    const a = (i * Math.PI) / 4;
    return tube([[cx + Math.cos(a) * (r + 18), cy + Math.sin(a) * (r + 18)], [cx + Math.cos(a) * (r + 58), cy + Math.sin(a) * (r + 58)]], 22);
  });
  return { disc: circle(cx, cy, r), rays };
}

// ---------------------------------------------------------------------------
// Under the Sea (one name)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 600, 1330, 2.6, 12);
  const f1 = fish(220, 250, 85, 1);
  const f2 = fish(960, 300, 70, -1);
  const f3 = fish(860, 1190, 75, -1);
  const f4 = fish(330, 1255, 55, 1);
  writeTemplate(
    {
      id: 'name_sea',
      title: { en: 'Under the Sea', ar: 'تحت البحر' },
      regions: [
        { id: 'water', en: 'Sea water', ar: 'ماء البحر', shapes: [blob([[-60, 1100], [200, 1060], [420, 1110], [640, 1060], [860, 1110], [1060, 1065], [1260, 1100], [1260, 1660], [-60, 1660]])] },
        { id: 'sand', en: 'Sand', ar: 'الرمل', shapes: [hills(1490)] },
        { id: 'seaweed', en: 'Seaweed', ar: 'الأعشاب البحرية', shapes: [seaweed(90, 1560, 380, 40, 40), seaweed(160, 1560, 280, -34, 34), seaweed(1080, 1560, 360, -40, 40)] },
        { id: 'sea_star', en: 'Sea star', ar: 'نجمة البحر', shapes: [star(960, 1450, 80, 40, 5, 14, -80)] },
        { id: 'shell', en: 'Shell', ar: 'الصدفة', shapes: [band(330, 1530, 0, 70, 180, 360)] },
        { id: 'fish_top_left', en: 'Fish', ar: 'سمكة', shapes: f1.shapes },
        { id: 'fish_top_right', en: 'Fish', ar: 'سمكة', shapes: f2.shapes },
        { id: 'fish_bottom_right', en: 'Fish', ar: 'سمكة', shapes: f3.shapes },
        { id: 'fish_bottom_left', en: 'Little fish', ar: 'سمكة صغيرة', shapes: f4.shapes },
        {
          id: 'bubbles',
          en: 'Bubbles',
          ar: 'الفقاعات',
          shapes: [circle(560, 330, 34), circle(620, 250, 26), circle(585, 175, 20), circle(460, 1180, 24), circle(500, 1120, 16), circle(720, 1140, 20)],
        },
        ...r.regions,
      ],
      dots: [...r.dots, f1.eye, f2.eye, f3.eye, f4.eye],
      lines: r.lines.map((points) => ({ points })),
    },
    { boxes: [[80, 440, 1040, 520]], ...ONE_NAME },
  );
}

// ---------------------------------------------------------------------------
// Castle and Crown (one name)
// ---------------------------------------------------------------------------

{
  const c = crown(600, 150, 380, 190);
  const left = tower(170, 390, 1090, 1500);
  const right = tower(810, 1030, 1090, 1500);
  const wallTop = 1210;
  const merlons: Pt[] = [[390, 1500], [390, wallTop]];
  for (let i = 0; i < 5; i++) {
    const a = 390 + 84 * i;
    merlons.push([a + 42, wallTop], [a + 42, wallTop - 46], [a + 84, wallTop - 46], [a + 84, wallTop]);
  }
  merlons.push([810, wallTop], [810, 1500]);
  writeTemplate(
    {
      id: 'name_castle',
      title: { en: 'Castle and Crown', ar: 'القلعة والتاج' },
      regions: [
        { id: 'grass', en: 'Grass', ar: 'العشب', shapes: [hills(1490)] },
        { id: 'wall', en: 'Castle wall', ar: 'سور القلعة', shapes: [rounded(merlons, 3)] },
        { id: 'tower_left', en: 'Left tower', ar: 'البرج الأيسر', shapes: [left.wall] },
        { id: 'tower_right', en: 'Right tower', ar: 'البرج الأيمن', shapes: [right.wall] },
        { id: 'roofs', en: 'Roofs', ar: 'الأسقف', shapes: [left.roof, right.roof] },
        { id: 'windows', en: 'Windows', ar: 'النوافذ', shapes: [left.window, right.window] },
        { id: 'door', en: 'Door', ar: 'الباب', shapes: [rounded([[530, 1500], [530, 1360], [600, 1300], [670, 1360], [670, 1500]], 30)] },
        { id: 'crown', en: 'Crown', ar: 'التاج', shapes: [c.body] },
        { id: 'crown_band', en: 'Crown band', ar: 'حزام التاج', shapes: [c.band] },
        { id: 'crown_balls', en: 'Crown pearls', ar: 'لآلئ التاج', shapes: c.balls },
        { id: 'jewels', en: 'Jewels', ar: 'الجواهر', shapes: c.jewels },
        { id: 'hearts', en: 'Hearts', ar: 'القلوب', shapes: [heart(170, 260, 120, -14), heart(1030, 260, 120, 14)] },
        { id: 'sparkles', en: 'Sparkles', ar: 'اللمعات', shapes: [sparkle(600, 1010, 50), sparkle(80, 1000, 45), sparkle(1120, 1000, 45)] },
      ],
    },
    { boxes: [[80, 390, 1040, 480]], ...ONE_NAME },
  );
}

// ---------------------------------------------------------------------------
// Space Adventure (one name on an arch)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 600, 1360, 2.4, -6);
  const rk = rocket(930, 1110, 95, 32);
  writeTemplate(
    {
      id: 'name_space',
      title: { en: 'Space Adventure', ar: 'مغامرة في الفضاء' },
      regions: [
        { id: 'ring_back', en: 'Back of the ring', ar: 'خلف الحلقة', shapes: [ringPart(290, 1140, 280, 82, 44, 180, 360, -14)] },
        { id: 'planet', en: 'Planet', ar: 'الكوكب', shapes: [circle(290, 1140, 165)] },
        { id: 'ring', en: 'Planet ring', ar: 'حلقة الكوكب', shapes: [ringPart(290, 1140, 280, 82, 44, 0, 180, -14)] },
        { id: 'moon', en: 'Moon', ar: 'القمر', shapes: [circle(1050, 1470, 70)] },
        { id: 'rocket_flame', en: 'Rocket flame', ar: 'لهب الصاروخ', shapes: [rk.flame] },
        { id: 'rocket_fins', en: 'Rocket fins', ar: 'أجنحة الصاروخ', shapes: rk.fins },
        { id: 'rocket', en: 'Rocket', ar: 'الصاروخ', shapes: [rk.body] },
        { id: 'rocket_window', en: 'Rocket window', ar: 'نافذة الصاروخ', shapes: [rk.window] },
        {
          id: 'stars',
          en: 'Stars',
          ar: 'النجوم',
          shapes: [bigStar(160, 170, 80, -80), bigStar(600, 150, 95), bigStar(1040, 170, 80, -100), bigStar(120, 1500, 60), bigStar(640, 960, 55)],
        },
        {
          id: 'sparkles',
          en: 'Sparkles',
          ar: 'اللمعات',
          shapes: [sparkle(380, 100, 45), sparkle(820, 100, 45), sparkle(80, 900, 40), sparkle(1120, 900, 40), sparkle(860, 1490, 40), sparkle(330, 1450, 40)],
        },
        ...r.regions,
      ],
      dots: r.dots,
      lines: r.lines.map((points) => ({ points })),
    },
    { boxes: [[120, 330, 960, 380]], ...ONE_NAME, style: 'arc', arc_radius: 900 },
  );
}

// ---------------------------------------------------------------------------
// Balloon Letters (one name, a balloon per letter)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 600, 1370, 2.6, 0);
  const s = sun(1070, 120, 56);
  writeTemplate(
    {
      id: 'name_balloon_letters',
      title: { en: 'Balloon Letters', ar: 'حروف البالونات' },
      regions: [
        { id: 'grass', en: 'Grass', ar: 'العشب', shapes: [hills(1500)] },
        { id: 'clouds', en: 'Clouds', ar: 'الغيوم', shapes: [cloud(170, 140, 240), cloud(600, 125, 200)] },
        { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [s.disc] },
        { id: 'sun_rays', en: 'Sun rays', ar: 'أشعة الشمس', shapes: s.rays },
        {
          id: 'flowers',
          en: 'Flowers',
          ar: 'الأزهار',
          shapes: [star(220, 1400, 70, 38, 6, 16), star(980, 1400, 70, 38, 6, 16)],
        },
        { id: 'flower_middles', en: 'Flower middles', ar: 'وسط الأزهار', shapes: [circle(220, 1400, 26), circle(980, 1400, 26)] },
        ...r.regions,
      ],
      dots: r.dots,
      lines: r.lines.map((points) => ({ points })),
    },
    { boxes: [[60, 270, 1080, 960]], line_width: 14, max_em: 700, min_em: 70, line_pitch: 1.05, tracking_em: 0, style: 'letter_balloons' },
  );
}

// ---------------------------------------------------------------------------
// Pattern Letters (one name, stripes, dots and zigzags inside)
// ---------------------------------------------------------------------------

{
  const r = rino('rino_', 950, 1330, 3.2, 14);
  writeTemplate(
    {
      id: 'name_patterns',
      title: { en: 'Pattern Letters', ar: 'حروف مزخرفة' },
      regions: [
        { id: 'hills', en: 'Hills', ar: 'التلال', shapes: [hills(1500)] },
        { id: 'rainbow_red', en: 'Rainbow outer band', ar: 'حزام قوس قزح الخارجي', shapes: [band(330, 1440, 230, 290, 180, 360)] },
        { id: 'rainbow_middle', en: 'Rainbow middle band', ar: 'حزام قوس قزح الأوسط', shapes: [band(330, 1440, 170, 230, 180, 360)] },
        { id: 'rainbow_inner', en: 'Rainbow inner band', ar: 'حزام قوس قزح الداخلي', shapes: [band(330, 1440, 110, 170, 180, 360)] },
        { id: 'clouds', en: 'Clouds', ar: 'الغيوم', shapes: [cloud(110, 1430, 170), cloud(560, 1435, 170)] },
        { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: [bigStar(170, 230, 95, -80), bigStar(1030, 230, 95, -100)] },
        { id: 'heart', en: 'Heart', ar: 'القلب', shapes: [heart(600, 240, 190)] },
        { id: 'sparkles', en: 'Sparkles', ar: 'اللمعات', shapes: [sparkle(380, 110, 50), sparkle(820, 110, 50), sparkle(640, 1130, 45), sparkle(110, 1090, 40)] },
        ...r.regions,
      ],
      dots: r.dots,
      lines: r.lines.map((points) => ({ points })),
    },
    { boxes: [[80, 440, 1040, 560]], line_width: 14, max_em: 520, min_em: 130, line_pitch: 1.05, tracking_em: 0.08, style: 'patterns' },
  );
}
