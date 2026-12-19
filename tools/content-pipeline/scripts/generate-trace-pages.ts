/**
 * Generates the trace-the-dots pages (spec/trace-pages-v1.md) in
 * content/trace/: for each page a profile SVG and manifest drawn with
 * scripts/lib/draw.ts, plus trace.json with the guide lines the child
 * follows, and trace-pages.json listing them in shelf order.
 *
 * The guide lines are the page's own outlines: the line art is built from
 * the same points, so every dot sits on a line of the finished page.
 *
 * Run: npm run generate:trace
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { TRACE_DIR } from '../src/paths.js';
import { labelLoops, type LabelGrid } from '../src/drawn/regions.js';
import { COLOR_IDEAS, CRAYON } from './lib/color-ideas.js';
import { arc, blob, circle, clipHalfPlane, curve, cw, resample, signedArea, writePage, type Page, type Poly, type Pt } from './lib/draw.js';
import { ARABIC_LETTERS, ENGLISH_LETTERS, type Letter } from './lib/trace-letters.js';

const NOTES = 'Trace-the-dots page drawn by tools/content-pipeline/scripts/generate-trace-pages.ts.';
const W = 14;

type Level = 'dots' | 'numbers';
type Shelf = 'pictures' | 'abc' | 'arabic';

interface Guide {
  points: Pt[];
  closed: boolean;
}

interface TracePage {
  page: Page;
  level: Level;
  shelf?: Shelf;
  guides: Guide[];
  /** Extra line art that is not traced: it appears with the finished page. */
  extras?: Pt[][];
}

/** A closed loop starting at its top-most point (ties: left-most), clockwise on screen. */
function loopFromTop(p: Poly): Pt[] {
  const c = cw(p);
  let best = 0;
  c.forEach(([x, y], i) => {
    const [bx, by] = c[best]!;
    if (y < by - 1e-9 || (Math.abs(y - by) <= 1e-9 && x < bx)) best = i;
  });
  return [...c.slice(best), ...c.slice(0, best)];
}

function closedGuide(p: Poly): Guide {
  return { points: loopFromTop(p), closed: true };
}

function openGuide(points: Pt[]): Guide {
  return { points, closed: false };
}

/** A polygon with sharp corners, densely sampled (for regions under straight guides). */
function sharp(corners: Pt[]): Poly {
  return cw(resample(corners));
}

function heart(cx: number, cy: number, s: number): Poly {
  const p: Poly = [];
  const n = 240;
  for (let i = 0; i < n; i++) {
    const t = (2 * Math.PI * i) / n;
    const x = 16 * Math.sin(t) ** 3;
    const y = 13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t);
    p.push([cx + s * x, cy - s * y]);
  }
  return cw(resample(p));
}

function quadrant(shape: Poly, cx: number, cy: number, left: boolean, top: boolean): Poly {
  const a = clipHalfPlane(shape, (q) => (left ? cx - q[0] : q[0] - cx));
  return clipHalfPlane(a, (q) => (top ? cy - q[1] : q[1] - cy));
}

function starCorners(cx: number, cy: number, outer: number, inner: number): Pt[] {
  return Array.from({ length: 10 }, (_, i) => {
    const a = ((-90 + 36 * i) * Math.PI) / 180;
    const r = i % 2 === 0 ? outer : inner;
    return [Math.round(cx + r * Math.cos(a)), Math.round(cy + r * Math.sin(a))] as Pt;
  });
}

// ---------------------------------------------------------------------------
// Dotted-line pages (little ones)
// ---------------------------------------------------------------------------

const ballShape = circle(600, 780, 380);
const ball: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_ball',
    title: { en: 'Trace a Ball', ar: 'ارسم الكرة' },
    regions: [
      { id: 'piece_1', en: 'Ball piece 1', ar: 'قطعة الكرة ١', shapes: [quadrant(ballShape, 600, 780, true, true)], noOutline: true },
      { id: 'piece_2', en: 'Ball piece 2', ar: 'قطعة الكرة ٢', shapes: [quadrant(ballShape, 600, 780, false, true)], noOutline: true },
      { id: 'piece_3', en: 'Ball piece 3', ar: 'قطعة الكرة ٣', shapes: [quadrant(ballShape, 600, 780, false, false)], noOutline: true },
      { id: 'piece_4', en: 'Ball piece 4', ar: 'قطعة الكرة ٤', shapes: [quadrant(ballShape, 600, 780, true, false)], noOutline: true },
    ],
  },
  guides: [closedGuide(ballShape), openGuide([[600, 400], [600, 1160]]), openGuide([[220, 780], [980, 780]])],
};

const heartShape = heart(600, 760, 24);
const heartPage: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_heart',
    title: { en: 'Trace a Heart', ar: 'ارسم القلب' },
    regions: [{ id: 'heart', en: 'Heart', ar: 'القلب', shapes: [heartShape], noOutline: true }],
  },
  guides: [closedGuide(heartShape)],
};

const fishBody = blob([[260, 780], [400, 600], [620, 580], [800, 680], [870, 780], [800, 880], [620, 980], [400, 960]]);
const fishTail = sharp([[850, 780], [1050, 610], [1050, 950]]);
const fishEye = circle(450, 740, 50);
const fish: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_fish',
    title: { en: 'Trace a Fish', ar: 'ارسم السمكة' },
    regions: [
      { id: 'tail', en: 'Tail', ar: 'الذيل', shapes: [fishTail], noOutline: true },
      { id: 'body', en: 'Body', ar: 'الجسم', shapes: [fishBody], noOutline: true },
      { id: 'eye', en: 'Eye', ar: 'العين', shapes: [fishEye], noOutline: true },
    ],
  },
  guides: [closedGuide(fishBody), closedGuide(fishTail), closedGuide(fishEye)],
};

const house: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_house',
    title: { en: 'Trace a House', ar: 'ارسم البيت' },
    regions: [
      { id: 'walls', en: 'Walls', ar: 'الجدران', shapes: [sharp([[330, 740], [870, 740], [870, 1200], [330, 1200]])], noOutline: true },
      { id: 'roof', en: 'Roof', ar: 'السقف', shapes: [sharp([[250, 740], [600, 380], [950, 740]])], noOutline: true },
      { id: 'door', en: 'Door', ar: 'الباب', shapes: [sharp([[530, 980], [670, 980], [670, 1200], [530, 1200]])], noOutline: true },
    ],
  },
  guides: [
    { points: [[600, 380], [950, 740], [250, 740]], closed: true },
    openGuide([[330, 740], [330, 1200], [870, 1200], [870, 740]]),
    openGuide([[530, 1200], [530, 980], [670, 980], [670, 1200]]),
  ],
};

const sunDisc = circle(600, 780, 230);
const sunRays: Pt[][] = Array.from({ length: 6 }, (_, i) => {
  const a = ((-90 + 60 * i) * Math.PI) / 180;
  return [
    [Math.round(600 + 300 * Math.cos(a)), Math.round(780 + 300 * Math.sin(a))],
    [Math.round(600 + 420 * Math.cos(a)), Math.round(780 + 420 * Math.sin(a))],
  ] as Pt[];
});
const sun: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_sun',
    title: { en: 'Trace the Sun', ar: 'ارسم الشمس' },
    regions: [{ id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [sunDisc], noOutline: true }],
  },
  guides: [closedGuide(sunDisc), ...sunRays.map(openGuide)],
};

const appleShape = blob([[600, 520], [760, 450], [930, 570], [940, 820], [810, 1080], [600, 1060], [390, 1080], [260, 820], [270, 570], [440, 450]]);
const leafShape = blob([[630, 440], [720, 350], [840, 360], [760, 450]]);
const stem = curve([[600, 520], [596, 450], [610, 380]]);
const apple: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_apple',
    title: { en: 'Trace an Apple', ar: 'ارسم التفاحة' },
    regions: [
      { id: 'apple', en: 'Apple', ar: 'التفاحة', shapes: [appleShape], noOutline: true },
      { id: 'leaf', en: 'Leaf', ar: 'الورقة', shapes: [leafShape], noOutline: true },
    ],
  },
  guides: [closedGuide(appleShape), openGuide(stem), closedGuide(leafShape)],
};

const cloudShape = blob([[280, 920], [250, 790], [340, 680], [470, 690], [540, 560], [690, 540], [790, 630], [910, 640], [980, 770], [930, 920]]);
const cloud: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_cloud',
    title: { en: 'Trace a Cloud', ar: 'ارسم الغيمة' },
    regions: [{ id: 'cloud', en: 'Cloud', ar: 'الغيمة', shapes: [cloudShape], noOutline: true }],
  },
  guides: [closedGuide(cloudShape)],
};

const crown = blob([[600, 340], [760, 400], [860, 540], [860, 720], [760, 860], [600, 900], [440, 860], [340, 720], [340, 540], [440, 400]]);
const tree: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_tree',
    title: { en: 'Trace a Tree', ar: 'ارسم الشجرة' },
    regions: [
      { id: 'trunk', en: 'Trunk', ar: 'الجذع', shapes: [sharp([[540, 840], [660, 840], [660, 1240], [540, 1240]])], noOutline: true },
      { id: 'leaves', en: 'Leaves', ar: 'الأوراق', shapes: [crown], noOutline: true },
    ],
  },
  guides: [closedGuide(crown), openGuide([[540, 880], [540, 1240], [660, 1240], [660, 880]])],
};

// ---------------------------------------------------------------------------
// 1-2-3 pages (older children): straight lines between numbered stops
// ---------------------------------------------------------------------------

const starStops = starCorners(600, 800, 430, 180);
const star: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_star',
    title: { en: 'Connect the Star', ar: 'صِل نقاط النجمة' },
    regions: [{ id: 'star', en: 'Star', ar: 'النجمة', shapes: [sharp(starStops)], noOutline: true }],
  },
  guides: [{ points: starStops, closed: true }],
};

const kiteStops: Pt[] = [[600, 340], [860, 700], [600, 1100], [340, 700]];
const kite: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_kite',
    title: { en: 'Connect the Kite', ar: 'صِل نقاط الطائرة الورقية' },
    regions: [
      { id: 'part_1', en: 'Kite part 1', ar: 'جزء الطائرة ١', shapes: [sharp([[600, 340], [600, 700], [340, 700]])], noOutline: true },
      { id: 'part_2', en: 'Kite part 2', ar: 'جزء الطائرة ٢', shapes: [sharp([[600, 340], [860, 700], [600, 700]])], noOutline: true },
      { id: 'part_3', en: 'Kite part 3', ar: 'جزء الطائرة ٣', shapes: [sharp([[600, 700], [860, 700], [600, 1100]])], noOutline: true },
      { id: 'part_4', en: 'Kite part 4', ar: 'جزء الطائرة ٤', shapes: [sharp([[340, 700], [600, 700], [600, 1100]])], noOutline: true },
      { id: 'bow_1', en: 'Bow 1', ar: 'الفيونكة ١', shapes: [sharp([[560, 1250], [640, 1210], [640, 1290]])], noOutline: true },
      { id: 'bow_2', en: 'Bow 2', ar: 'الفيونكة ٢', shapes: [sharp([[600, 1400], [680, 1360], [680, 1440]])], noOutline: true },
    ],
  },
  guides: [{ points: kiteStops, closed: true }],
  extras: [
    [[600, 340], [600, 1100]],
    [[340, 700], [860, 700]],
    curve([[600, 1100], [560, 1200], [640, 1320], [580, 1460]]),
    [[560, 1250], [640, 1210], [640, 1290], [560, 1250]],
    [[600, 1400], [680, 1360], [680, 1440], [600, 1400]],
  ],
};

const hullStops: Pt[] = [[280, 900], [920, 900], [800, 1080], [400, 1080]];
const sailStops: Pt[] = [[620, 860], [620, 400], [900, 840]];
const boat: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_boat',
    title: { en: 'Connect the Boat', ar: 'صِل نقاط القارب' },
    regions: [
      { id: 'hull', en: 'Boat', ar: 'القارب', shapes: [sharp(hullStops)], noOutline: true },
      { id: 'sail', en: 'Sail', ar: 'الشراع', shapes: [sharp(sailStops)], noOutline: true },
    ],
  },
  guides: [
    { points: hullStops, closed: true },
    { points: sailStops, closed: true },
  ],
  extras: [curve([[160, 1180], [300, 1140], [440, 1200], [600, 1150], [760, 1200], [900, 1140], [1040, 1180]])],
};

const houseStops: Pt[] = [[340, 1180], [340, 720], [600, 420], [860, 720], [860, 1180]];
const houseNumbers: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_house_numbers',
    title: { en: 'Connect the House', ar: 'صِل نقاط البيت' },
    regions: [
      { id: 'house', en: 'House', ar: 'البيت', shapes: [sharp(houseStops)], noOutline: true },
      { id: 'door', en: 'Door', ar: 'الباب', shapes: [sharp([[540, 960], [660, 960], [660, 1180], [540, 1180]])], noOutline: true },
      { id: 'window', en: 'Window', ar: 'النافذة', shapes: [sharp([[680, 780], [790, 780], [790, 880], [680, 880]])], noOutline: true },
    ],
  },
  guides: [{ points: houseStops, closed: true }],
  extras: [
    [[540, 1180], [540, 960], [660, 960], [660, 1180]],
    [[680, 780], [790, 780], [790, 880], [680, 880], [680, 780]],
  ],
};

// ---------------------------------------------------------------------------
// More pages (set 2)
// ---------------------------------------------------------------------------

const balloonShape = blob([[600, 330], [780, 400], [860, 580], [800, 790], [660, 930], [600, 950], [540, 930], [400, 790], [340, 580], [420, 400]]);
const balloonKnot = sharp([[600, 950], [660, 1030], [540, 1030]]);
const balloon: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_balloon',
    title: { en: 'Trace a Balloon', ar: 'ارسم البالون' },
    regions: [
      { id: 'balloon', en: 'Balloon', ar: 'البالون', shapes: [balloonShape], noOutline: true },
      { id: 'knot', en: 'Knot', ar: 'العقدة', shapes: [balloonKnot], noOutline: true },
    ],
  },
  guides: [closedGuide(balloonShape), openGuide(curve([[600, 1030], [540, 1120], [660, 1240], [580, 1360]]))],
  extras: [[[600, 950], [660, 1030], [540, 1030], [600, 950]]],
};

const scoop = circle(600, 640, 240);
const cone = sharp([[380, 760], [820, 760], [600, 1300]]);
const iceCream: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_ice_cream',
    title: { en: 'Trace an Ice Cream', ar: 'ارسم الآيس كريم' },
    regions: [
      { id: 'cone', en: 'Cone', ar: 'البسكويتة', shapes: [cone], noOutline: true },
      { id: 'scoop', en: 'Ice cream', ar: 'الآيس كريم', shapes: [scoop], noOutline: true },
    ],
  },
  guides: [closedGuide(scoop), openGuide([[390, 770], [600, 1300], [810, 770]])],
};

const petals: Poly[] = Array.from({ length: 5 }, (_, i) => {
  const a = ((-90 + 72 * i) * Math.PI) / 180;
  return circle(Math.round(600 + 190 * Math.cos(a)), Math.round(640 + 190 * Math.sin(a)), 120);
});
const flowerMiddle = circle(600, 640, 110);
const flower: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_flower',
    title: { en: 'Trace a Flower', ar: 'ارسم الزهرة' },
    regions: [
      { id: 'stem', en: 'Stem', ar: 'الساق', shapes: [sharp([[560, 900], [640, 900], [640, 1320], [560, 1320]])], noOutline: true },
      { id: 'petals', en: 'Petals', ar: 'البتلات', shapes: petals, noOutline: true },
      { id: 'middle', en: 'Middle', ar: 'الوسط', shapes: [flowerMiddle], noOutline: true },
    ],
  },
  guides: [closedGuide(flowerMiddle), ...petals.map(closedGuide), openGuide([[600, 1320], [600, 900]])],
};

const carBody = sharp([[220, 1000], [220, 820], [380, 820], [460, 640], [760, 640], [860, 820], [980, 820], [980, 1000]]);
const wheelA = circle(390, 1010, 100);
const wheelB = circle(810, 1010, 100);
const car: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_car',
    title: { en: 'Trace a Car', ar: 'ارسم السيارة' },
    regions: [
      { id: 'body', en: 'Car', ar: 'السيارة', shapes: [carBody], noOutline: true },
      { id: 'wheel_1', en: 'Wheel 1', ar: 'العجلة ١', shapes: [wheelA], noOutline: true },
      { id: 'wheel_2', en: 'Wheel 2', ar: 'العجلة ٢', shapes: [wheelB], noOutline: true },
    ],
  },
  guides: [
    { points: [[460, 640], [760, 640], [860, 820], [980, 820], [980, 1000], [220, 1000], [220, 820], [380, 820]], closed: true },
    closedGuide(wheelA),
    closedGuide(wheelB),
  ],
};

const catFace = circle(600, 820, 300);
const earL = sharp([[340, 660], [360, 380], [540, 540]]);
const earR = sharp([[660, 540], [840, 380], [860, 660]]);
const cat: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_cat',
    title: { en: 'Trace a Cat', ar: 'ارسم القطة' },
    regions: [
      { id: 'ears', en: 'Ears', ar: 'الأذنان', shapes: [earL, earR], noOutline: true },
      { id: 'face', en: 'Face', ar: 'الوجه', shapes: [catFace], noOutline: true },
    ],
  },
  guides: [closedGuide(catFace), openGuide([[352, 640], [360, 380], [530, 545]]), openGuide([[670, 545], [840, 380], [848, 640]])],
  extras: [
    [...circle(500, 760, 22), circle(500, 760, 22)[0]!, circle(500, 760, 22)[1]!],
    [...circle(700, 760, 22), circle(700, 760, 22)[0]!, circle(700, 760, 22)[1]!],
    curve([[540, 920], [570, 960], [600, 930], [630, 960], [660, 920]]),
  ],
};

const snailShell = circle(640, 820, 250);
const snailBody = blob([[240, 1080], [300, 980], [420, 1000], [700, 1060], [1000, 1060], [1000, 1120], [600, 1140], [300, 1130]]);
const snail: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_snail',
    title: { en: 'Trace a Snail', ar: 'ارسم الحلزون' },
    regions: [
      { id: 'body', en: 'Body', ar: 'الجسم', shapes: [snailBody], noOutline: true },
      { id: 'shell', en: 'Shell', ar: 'الصدفة', shapes: [snailShell], noOutline: true },
    ],
  },
  guides: [closedGuide(snailShell), openGuide(curve([[640, 820], [700, 780], [740, 860], [640, 940], [520, 840], [600, 680], [780, 680], [860, 840]]))],
  extras: [
    [[300, 990], [260, 900]],
    [[340, 990], [340, 900]],
    ...[closedGuide(snailBody).points].map((p) => [...p, p[0]!, p[1]!]),
  ],
};

const umbrellaTop = sharp([...arc(600, 820, 400, 180, 360), [1000, 820], [200, 820]]);
const umbrella: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_umbrella',
    title: { en: 'Trace an Umbrella', ar: 'ارسم المظلة' },
    regions: [{ id: 'umbrella', en: 'Umbrella', ar: 'المظلة', shapes: [umbrellaTop], noOutline: true }],
  },
  guides: [{ points: [...arc(600, 820, 400, 180, 360), [200, 820]], closed: false }, openGuide(curve([[600, 820], [600, 1180], [560, 1260], [480, 1240], [470, 1180]]))],
};

const rocketStops: Pt[] = [[600, 300], [730, 520], [730, 1000], [860, 1180], [700, 1120], [600, 1180], [500, 1120], [340, 1180], [470, 1000], [470, 520]];
const rocket: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_rocket',
    title: { en: 'Connect the Rocket', ar: 'صِل نقاط الصاروخ' },
    regions: [
      { id: 'rocket', en: 'Rocket', ar: 'الصاروخ', shapes: [sharp(rocketStops)], noOutline: true },
      { id: 'window', en: 'Window', ar: 'النافذة', shapes: [circle(600, 700, 80)], noOutline: true },
    ],
  },
  guides: [{ points: rocketStops, closed: true }],
  extras: [[...circle(600, 700, 80), circle(600, 700, 80)[0]!, circle(600, 700, 80)[1]!]],
};

const crownStops: Pt[] = [[300, 1050], [300, 650], [450, 850], [600, 550], [750, 850], [900, 650], [900, 1050]];
const crownPage: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_crown',
    title: { en: 'Connect the Crown', ar: 'صِل نقاط التاج' },
    regions: [{ id: 'crown', en: 'Crown', ar: 'التاج', shapes: [sharp(crownStops)], noOutline: true }],
  },
  guides: [{ points: crownStops, closed: true }],
  extras: [[[300, 950], [900, 950]]],
};

const pineStops: Pt[] = [[600, 340], [800, 640], [700, 640], [880, 950], [650, 950], [650, 1160], [550, 1160], [550, 950], [320, 950], [500, 640], [400, 640]];
const pine: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_pine_tree',
    title: { en: 'Connect the Tree', ar: 'صِل نقاط الشجرة' },
    regions: [{ id: 'tree', en: 'Tree', ar: 'الشجرة', shapes: [sharp(pineStops)], noOutline: true }],
  },
  guides: [{ points: pineStops, closed: true }],
};

const fishStops: Pt[] = [[300, 800], [480, 620], [760, 640], [900, 520], [900, 1080], [760, 960], [480, 980]];
const fishNumbers: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_fish_numbers',
    title: { en: 'Connect the Fish', ar: 'صِل نقاط السمكة' },
    regions: [
      { id: 'fish', en: 'Fish', ar: 'السمكة', shapes: [sharp(fishStops)], noOutline: true },
      { id: 'eye', en: 'Eye', ar: 'العين', shapes: [circle(440, 780, 50)], noOutline: true },
    ],
  },
  guides: [{ points: fishStops, closed: true }],
  extras: [[...circle(440, 780, 50), circle(440, 780, 50)[0]!, circle(440, 780, 50)[1]!], [[760, 640], [760, 960]]],
};

const gemStops: Pt[] = [[400, 550], [800, 550], [950, 750], [600, 1200], [250, 750]];
const gem: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_gem',
    title: { en: 'Connect the Gem', ar: 'صِل نقاط الجوهرة' },
    regions: [
      { id: 'top', en: 'Top', ar: 'الأعلى', shapes: [sharp([[400, 550], [800, 550], [950, 750], [250, 750]])], noOutline: true },
      { id: 'bottom', en: 'Bottom', ar: 'الأسفل', shapes: [sharp([[250, 750], [950, 750], [600, 1200]])], noOutline: true },
    ],
  },
  guides: [{ points: gemStops, closed: true }],
  extras: [[[250, 750], [950, 750]], [[600, 1200], [500, 750], [400, 550]], [[600, 1200], [700, 750], [800, 550]]],
};

const heartStops: Pt[] = [[600, 600], [720, 480], [850, 500], [940, 650], [900, 850], [600, 1150], [300, 850], [260, 650], [350, 500], [480, 480]];
const heartNumbers: TracePage = {
  level: 'numbers',
  page: {
    id: 'trace_heart_numbers',
    title: { en: 'Connect the Heart', ar: 'صِل نقاط القلب' },
    regions: [{ id: 'heart', en: 'Heart', ar: 'القلب', shapes: [sharp(heartStops)], noOutline: true }],
  },
  guides: [{ points: heartStops, closed: true }],
};

// ---------------------------------------------------------------------------
// Set 3: more dotted-line pages
// ---------------------------------------------------------------------------

const mushroomCap = sharp([...arc(600, 780, 360, 180, 360), [960, 780], [240, 780]]);
const mushroomStem = sharp([[480, 780], [720, 780], [730, 1180], [470, 1180]]);
const mushroomSpots = [circle(470, 640, 55), circle(640, 540, 60), circle(780, 690, 50)];
const mushroom: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_mushroom',
    title: { en: 'Trace a Mushroom', ar: 'ارسم الفطر' },
    regions: [
      { id: 'stem', en: 'Stem', ar: 'الساق', shapes: [mushroomStem], noOutline: true },
      { id: 'cap', en: 'Cap', ar: 'القبعة', shapes: [mushroomCap], noOutline: true },
      { id: 'spots', en: 'Spots', ar: 'النقاط', shapes: mushroomSpots, noOutline: true },
    ],
  },
  guides: [{ points: [...arc(600, 780, 360, 180, 360), [240, 780]], closed: false }, openGuide([[480, 780], [470, 1180], [730, 1180], [720, 780]])],
  extras: mushroomSpots.map((s) => [...s, s[0]!, s[1]!]),
};

const frosting = blob([[380, 880], [360, 760], [460, 660], [560, 580], [620, 440], [690, 570], [800, 650], [850, 760], [820, 880]]);
const liner = sharp([[380, 880], [820, 880], [740, 1260], [460, 1260]]);
const cupcake: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_cupcake',
    title: { en: 'Trace a Cupcake', ar: 'ارسم الكب كيك' },
    regions: [
      { id: 'cup', en: 'Cup', ar: 'الكوب', shapes: [liner], noOutline: true },
      { id: 'frosting', en: 'Frosting', ar: 'الكريمة', shapes: [frosting], noOutline: true },
    ],
  },
  guides: [closedGuide(frosting), openGuide([[390, 890], [460, 1260], [740, 1260], [810, 890]])],
};

const wings = [circle(430, 640, 170), circle(770, 640, 170), circle(460, 960, 130), circle(740, 960, 130)];
const bugBody = blob([[600, 520], [645, 620], [645, 1020], [600, 1120], [555, 1020], [555, 620]]);
const butterfly: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_butterfly',
    title: { en: 'Trace a Butterfly', ar: 'ارسم الفراشة' },
    regions: [
      { id: 'wings', en: 'Wings', ar: 'الأجنحة', shapes: wings, noOutline: true },
      { id: 'body', en: 'Body', ar: 'الجسم', shapes: [bugBody], noOutline: true },
    ],
  },
  guides: [closedGuide(bugBody), ...wings.map(closedGuide)],
  extras: [curve([[580, 540], [540, 430], [470, 380]]), curve([[620, 540], [660, 430], [730, 380]])],
};

const turtleShell = sharp([...arc(600, 960, 340, 180, 360), [940, 960], [260, 960]]);
const turtleHead = circle(1000, 900, 90);
const turtleLegs = [circle(400, 1010, 70), circle(800, 1010, 70)];
const turtle: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_turtle',
    title: { en: 'Trace a Turtle', ar: 'ارسم السلحفاة' },
    regions: [
      { id: 'legs', en: 'Legs', ar: 'الأرجل', shapes: turtleLegs, noOutline: true },
      { id: 'head', en: 'Head', ar: 'الرأس', shapes: [turtleHead], noOutline: true },
      { id: 'shell', en: 'Shell', ar: 'الصدفة', shapes: [turtleShell], noOutline: true },
    ],
  },
  guides: [{ points: [...arc(600, 960, 340, 180, 360), [260, 960]], closed: false }, closedGuide(turtleHead), ...turtleLegs.map(closedGuide)],
  extras: [[...circle(1020, 880, 18), circle(1020, 880, 18)[0]!, circle(1020, 880, 18)[1]!]],
};

const tulipHead = sharp([[420, 520], [520, 640], [600, 500], [680, 640], [780, 520], [780, 760], [700, 880], [500, 880], [420, 760]]);
const tulipStem = sharp([[560, 880], [640, 880], [640, 1320], [560, 1320]]);
const tulipLeaf = blob([[640, 1220], [720, 1100], [860, 1040], [800, 1180]]);
const tulip: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_tulip',
    title: { en: 'Trace a Tulip', ar: 'ارسم زهرة التوليب' },
    regions: [
      { id: 'stem', en: 'Stem', ar: 'الساق', shapes: [tulipStem], noOutline: true },
      { id: 'leaf', en: 'Leaf', ar: 'الورقة', shapes: [tulipLeaf], noOutline: true },
      { id: 'flower', en: 'Flower', ar: 'الزهرة', shapes: [tulipHead], noOutline: true },
    ],
  },
  guides: [closedGuide(tulipHead), openGuide([[600, 880], [600, 1320]]), closedGuide(tulipLeaf)],
};

const ladybugBody = circle(600, 860, 320);
const ladybugHead = circle(600, 500, 130);
const ladybugSpots = [circle(470, 760, 55), circle(730, 760, 55), circle(450, 980, 50), circle(750, 980, 50)];
const ladybug: TracePage = {
  level: 'dots',
  page: {
    id: 'trace_ladybug',
    title: { en: 'Trace a Ladybug', ar: 'ارسم الدعسوقة' },
    regions: [
      { id: 'head', en: 'Head', ar: 'الرأس', shapes: [ladybugHead], noOutline: true },
      { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ladybugBody], noOutline: true },
      { id: 'spots', en: 'Spots', ar: 'النقاط', shapes: ladybugSpots, noOutline: true },
    ],
  },
  guides: [closedGuide(ladybugHead), closedGuide(ladybugBody), openGuide([[600, 560], [600, 1170]])],
  extras: ladybugSpots.map((s) => [...s, s[0]!, s[1]!]),
};

// ---------------------------------------------------------------------------
// Set 3: more join 1-2-3 pages
// ---------------------------------------------------------------------------

function numbersPage(id: string, en: string, ar: string, region: { id: string; en: string; ar: string }, stops: Pt[], more: { regions?: Page['regions']; extras?: Pt[][] } = {}): TracePage {
  return {
    level: 'numbers',
    page: {
      id,
      title: { en, ar },
      regions: [{ ...region, shapes: [sharp(stops)], noOutline: true }, ...(more.regions ?? [])],
    },
    guides: [{ points: stops, closed: true }],
    ...(more.extras ? { extras: more.extras } : {}),
  };
}

const arrowPage = numbersPage('trace_arrow', 'Connect the Arrow', 'صِل نقاط السهم', { id: 'arrow', en: 'Arrow', ar: 'السهم' },
  [[300, 720], [700, 720], [700, 540], [960, 820], [700, 1100], [700, 920], [300, 920]]);
const castleDoor: Pt[] = [[520, 1240], [520, 1020], [680, 1020], [680, 1240]];
const castlePage = numbersPage('trace_castle', 'Connect the Castle', 'صِل نقاط القلعة', { id: 'castle', en: 'Castle', ar: 'القلعة' },
  [[280, 560], [400, 560], [400, 680], [520, 680], [520, 560], [680, 560], [680, 680], [800, 680], [800, 560], [920, 560], [920, 1240], [280, 1240]],
  { regions: [{ id: 'door', en: 'Door', ar: 'الباب', shapes: [sharp(castleDoor)], noOutline: true }], extras: [castleDoor] });
const tentDoor: Pt[] = [[600, 760], [700, 1180], [500, 1180], [600, 760]];
const tentPage = numbersPage('trace_tent', 'Connect the Tent', 'صِل نقاط الخيمة', { id: 'tent', en: 'Tent', ar: 'الخيمة' },
  [[600, 360], [780, 760], [960, 1180], [600, 1180], [240, 1180], [420, 760]],
  { regions: [{ id: 'door', en: 'Door', ar: 'الباب', shapes: [sharp(tentDoor.slice(0, 3))], noOutline: true }], extras: [tentDoor] });
const foxPage = numbersPage('trace_fox', 'Connect the Fox', 'صِل نقاط الثعلب', { id: 'fox', en: 'Fox', ar: 'الثعلب' },
  [[300, 400], [480, 600], [720, 600], [900, 400], [880, 760], [600, 1180], [320, 760]],
  { extras: [
    [...circle(500, 760, 24), circle(500, 760, 24)[0]!, circle(500, 760, 24)[1]!],
    [...circle(700, 760, 24), circle(700, 760, 24)[0]!, circle(700, 760, 24)[1]!],
    [...circle(600, 1080, 36), circle(600, 1080, 36)[0]!, circle(600, 1080, 36)[1]!],
  ] });
const cupPage = numbersPage('trace_trophy', 'Connect the Trophy', 'صِل نقاط الكأس', { id: 'trophy', en: 'Trophy', ar: 'الكأس' },
  [[360, 420], [840, 420], [780, 800], [660, 880], [660, 1040], [800, 1140], [400, 1140], [540, 1040], [540, 880], [420, 800]]);
const boltPage = numbersPage('trace_lightning', 'Connect the Lightning', 'صِل نقاط البرق', { id: 'bolt', en: 'Lightning', ar: 'البرق' },
  [[680, 300], [800, 300], [660, 680], [860, 680], [480, 1320], [580, 820], [380, 820]]);

// ---------------------------------------------------------------------------
// Letters: trace each stroke in writing order, then color the bubble letter
// ---------------------------------------------------------------------------

/** How far the bubble letter reaches from its strokes. */
const BUBBLE = 72;
const BUBBLE_CELL = 6;
const DOT_BUBBLE = 40;

function segDist2(p: Pt, a: Pt, b: Pt): number {
  const dx = b[0] - a[0];
  const dy = b[1] - a[1];
  const len2 = dx * dx + dy * dy;
  let t = len2 > 0 ? ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / len2 : 0;
  t = Math.max(0, Math.min(1, t));
  const x = a[0] + t * dx - p[0];
  const y = a[1] + t * dy - p[1];
  return x * x + y * y;
}

/** Corner-cutting smoothing for a closed loop. */
function chaikin(loop: Pt[], rounds: number): Pt[] {
  let p = loop;
  for (let r = 0; r < rounds; r++) {
    const out: Pt[] = [];
    for (let i = 0; i < p.length; i++) {
      const a = p[i]!;
      const b = p[(i + 1) % p.length]!;
      out.push([0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]], [0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]]);
    }
    p = out;
  }
  return p;
}

/** Drops points closer than `min` to the last kept one. */
function thin(loop: Pt[], min: number): Pt[] {
  const out: Pt[] = [];
  for (const q of loop) {
    const last = out[out.length - 1];
    if (!last || Math.hypot(q[0] - last[0], q[1] - last[1]) >= min) out.push(q);
  }
  return out;
}

/** The fat "bubble" shape around a letter's strokes: outer loops and holes. */
function bubble(strokes: Pt[][]): { shapes: Poly[]; holes: Poly[] } {
  const cols = Math.ceil(1200 / BUBBLE_CELL);
  const rows = Math.ceil(1600 / BUBBLE_CELL);
  const labels = new Int32Array(cols * rows);
  // An Arabic letter's dot gets a smaller bubble so dots stay apart.
  const segments: Array<[Pt, Pt, number]> = strokes.flatMap((s) => {
    const xs = s.map((q) => q[0]);
    const ys = s.map((q) => q[1]);
    const small = Math.max(...xs) - Math.min(...xs) < 80 && Math.max(...ys) - Math.min(...ys) < 80;
    const r = small ? DOT_BUBBLE : BUBBLE;
    return s.length === 1 ? [[s[0]!, s[0]!, r * r] as [Pt, Pt, number]] : s.slice(1).map((q, i) => [s[i]!, q, r * r] as [Pt, Pt, number]);
  });
  for (let j = 0; j < rows; j++) {
    for (let i = 0; i < cols; i++) {
      const p: Pt = [(i + 0.5) * BUBBLE_CELL, (j + 0.5) * BUBBLE_CELL];
      if (segments.some(([a, b, r2]) => segDist2(p, a, b) <= r2)) labels[j * cols + i] = 1;
    }
  }
  const grid: LabelGrid = { cols, rows, labels, regionCount: 1 };
  const shapes: Poly[] = [];
  const holes: Poly[] = [];
  for (const corners of labelLoops(grid, 1)) {
    const loop = thin(chaikin(corners.map(([x, y]) => [x * BUBBLE_CELL, y * BUBBLE_CELL] as Pt), 3), 3);
    // labelLoops runs outer loops one way and holes the other.
    const outer = Math.sign(signedArea(loop)) === Math.sign(signedArea(cw(loop)));
    if (outer) shapes.push(cw(loop));
    else {
      // A counter too small to tap is filled in with the letter.
      const xs = loop.map((q) => q[0]);
      const ys = loop.map((q) => q[1]);
      if (Math.min(Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys)) >= 70) holes.push(loop);
    }
  }
  return { shapes, holes };
}

const LETTER_COLORS = [CRAYON.red, CRAYON.orange, CRAYON.yellow, CRAYON.green, CRAYON.blue, CRAYON.purple, CRAYON.pink, CRAYON.teal];
const LETTER_BACKGROUNDS = [CRAYON.lightYellow, CRAYON.sky, CRAYON.mint, CRAYON.lavender];

function letterPage(letter: Letter, shelf: 'abc' | 'arabic', index: number): TracePage {
  const id = shelf === 'abc' ? `trace_letter_${letter.key}` : `trace_arabic_${letter.key}`;
  const { shapes, holes } = bubble(letter.strokes);
  const title =
    shelf === 'abc'
      ? { en: `Trace the Letter ${letter.glyph}`, ar: `تتبّع الحرف ${letter.glyph}` }
      : { en: `Trace the Letter ${letter.glyph}`, ar: `تتبّع حرف ${letter.arName ?? letter.glyph}` };
  COLOR_IDEAS[id] = {
    background: LETTER_BACKGROUNDS[index % LETTER_BACKGROUNDS.length],
    regions: { letter: LETTER_COLORS[index % LETTER_COLORS.length]! },
  };
  return {
    level: 'dots',
    shelf,
    page: {
      id,
      title,
      regions: [{ id: 'letter', en: `Letter ${letter.glyph}`, ar: `الحرف ${letter.glyph}`, shapes, holes }],
    },
    guides: letter.strokes.map(openGuide),
  };
}

const LETTER_PAGES: TracePage[] = [
  ...ENGLISH_LETTERS.map((l, i) => letterPage(l, 'abc', i)),
  ...ARABIC_LETTERS.map((l, i) => letterPage(l, 'arabic', i)),
];

export const TRACE_PAGES: TracePage[] = [
  ball, heartPage, fish, house, sun, apple, cloud, tree,
  balloon, iceCream, flower, car, cat, snail, umbrella,
  mushroom, cupcake, butterfly, turtle, tulip, ladybug,
  star, kite, boat, houseNumbers,
  rocket, crownPage, pine, fishNumbers, gem, heartNumbers,
  arrowPage, castlePage, tentPage, foxPage, cupPage, boltPage,
  ...LETTER_PAGES,
];

const round1 = (v: number): number => Math.round(v * 10) / 10;

/**
 * Line art for a guide. A guide of a few straight pieces gets one round-capped
 * band per piece, so sharp corners stay full width; a smooth guide gets one
 * band, repeating its first two points when closed so the outline closes.
 */
function lineArtFor(guide: Guide): Pt[][] {
  const p = guide.points;
  if (p.length <= 12) {
    const pieces: Pt[][] = [];
    for (let k = 1; k < p.length; k++) pieces.push([p[k - 1]!, p[k]!]);
    if (guide.closed) pieces.push([p[p.length - 1]!, p[0]!]);
    return pieces;
  }
  return [guide.closed ? [...p, p[0]!, p[1]!] : p];
}

function main(): void {
  mkdirSync(TRACE_DIR, { recursive: true });
  for (const t of TRACE_PAGES) {
    const page: Page = {
      ...t.page,
      lines: [...t.guides.flatMap((g) => lineArtFor(g).map((points) => ({ points, width: W }))), ...(t.extras ?? []).map((points) => ({ points, width: W }))],
    };
    writePage(page, NOTES, TRACE_DIR);
    const trace = {
      trace_version: 1,
      page_id: t.page.id,
      version: 1,
      level: t.level,
      lines: t.guides.map((g) => ({ closed: g.closed, points: g.points.map(([x, y]) => [round1(x), round1(y)]) })),
    };
    writeFileSync(path.join(TRACE_DIR, t.page.id, 'trace.json'), `${JSON.stringify(trace)}\n`);
  }
  const list = {
    trace_pages_version: 1,
    pages: TRACE_PAGES.map((t) => ({ page_id: t.page.id, level: t.level, ...(t.shelf ? { shelf: t.shelf } : {}) })),
  };
  writeFileSync(path.join(TRACE_DIR, 'trace-pages.json'), `${JSON.stringify(list, null, 2)}\n`);
  console.log(`${TRACE_PAGES.length} trace pages in ${TRACE_DIR}`);
}

main();
