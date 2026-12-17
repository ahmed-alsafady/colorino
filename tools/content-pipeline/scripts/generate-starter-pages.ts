/**
 * Generates the starter coloring pages that ship inside the app (see
 * content/catalog.json for the books they belong to). Every page is original
 * work drawn from simple geometric shapes with scripts/lib/draw.ts.
 *
 * Run: npm run generate:starter
 */
import {
  arc,
  band,
  blob,
  circle,
  clipHalfPlane,
  curve,
  ellipse,
  mirrorX,
  rotate,
  roundRect,
  rounded,
  star,
  tube,
  writePage,
  type Page,
  type Poly,
  type Pt,
} from './lib/draw.js';

const NOTES = 'Drawn from geometric primitives by tools/content-pipeline/scripts/generate-starter-pages.ts.';

const pupil = (x: number, y: number, r = 16): Poly => circle(x, y, r);
const smile = (cx: number, cy: number, r: number, from = 25, to = 155): Pt[] => arc(cx, cy, r, from, to);

// ---------------------------------------------------------------------------
// Animal friends
// ---------------------------------------------------------------------------

const cat: Page = {
  id: 'cat_001',
  title: { en: 'Happy Cat', ar: 'القطة السعيدة' },
  regions: [
    { id: 'cushion', en: 'Cushion', ar: 'الوسادة', shapes: [ellipse(600, 1420, 440, 95)] },
    {
      id: 'tail',
      en: 'Tail',
      ar: 'الذيل',
      shapes: [tube(curve([[760, 1330], [930, 1250], [1010, 1080], [960, 900], [1030, 800]]), 70)],
    },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(600, 1110, 250, 300)] },
    { id: 'belly', en: 'Tummy', ar: 'البطن', shapes: [ellipse(600, 1160, 145, 190)] },
    { id: 'paws', en: 'Paws', ar: 'الكفوف', shapes: [ellipse(495, 1375, 85, 55), ellipse(705, 1375, 85, 55)] },
    {
      id: 'ears',
      en: 'Ears',
      ar: 'الأذنان',
      shapes: [
        rounded([[370, 540], [400, 300], [560, 420]], 28),
        mirrorX(rounded([[370, 540], [400, 300], [560, 420]], 28)),
      ],
    },
    {
      id: 'inner_ears',
      en: 'Inside the ears',
      ar: 'داخل الأذنين',
      shapes: [rounded([[410, 480], [418, 360], [500, 430]], 16), mirrorX(rounded([[410, 480], [418, 360], [500, 430]], 16))],
    },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [ellipse(600, 620, 245, 215)] },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [ellipse(510, 590, 48, 56), ellipse(690, 590, 48, 56)] },
    { id: 'nose', en: 'Nose', ar: 'الأنف', shapes: [rounded([[560, 665], [640, 665], [600, 710]], 14)] },
  ],
  dots: [pupil(518, 600, 22), pupil(698, 600, 22)],
  lines: [
    { points: arc(565, 712, 35, 0, 160), width: 10 },
    { points: arc(635, 712, 35, 20, 180), width: 10 },
    { points: [[600, 710], [600, 735]], width: 10 },
    { points: [[440, 680], [300, 650]], width: 9 },
    { points: [[440, 705], [295, 715]], width: 9 },
    { points: [[760, 680], [900, 650]], width: 9 },
    { points: [[760, 705], [905, 715]], width: 9 },
  ],
};

const fish: Page = {
  id: 'fish_001',
  title: { en: 'Little Fish', ar: 'السمكة الصغيرة' },
  regions: [
    {
      id: 'sand',
      en: 'Sand',
      ar: 'الرمل',
      shapes: [
        rounded(
          [[0, 1400], [200, 1360], [420, 1395], [640, 1350], [860, 1390], [1060, 1355], [1200, 1380], [1200, 1600], [0, 1600]],
          60,
        ),
      ],
    },
    {
      id: 'seaweed',
      en: 'Seaweed',
      ar: 'الأعشاب البحرية',
      shapes: [
        tube(curve([[160, 1420], [120, 1280], [190, 1150], [140, 1010]]), 56),
        tube(curve([[260, 1420], [300, 1300], [240, 1200], [290, 1110]]), 48),
        tube(curve([[1010, 1420], [1060, 1270], [990, 1150], [1050, 1030], [1010, 940]]), 56),
      ],
    },
    {
      id: 'bubbles',
      en: 'Bubbles',
      ar: 'الفقاعات',
      shapes: [circle(930, 520, 40), circle(990, 400, 28), circle(950, 290, 20), circle(250, 360, 34), circle(200, 250, 22)],
    },
    { id: 'tail', en: 'Tail', ar: 'الذيل', shapes: [rounded([[400, 800], [160, 610], [200, 800], [160, 990]], 40)] },
    {
      id: 'fins',
      en: 'Fins',
      ar: 'الزعانف',
      shapes: [rounded([[520, 640], [640, 500], [780, 640]], 30), rounded([[560, 950], [650, 1080], [720, 950]], 26)],
    },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(640, 800, 300, 205)] },
    { id: 'stripes', en: 'Stripes', ar: 'الخطوط', shapes: [ellipse(470, 800, 36, 140), ellipse(585, 800, 38, 172)] },
    { id: 'eye', en: 'Eye', ar: 'العين', shapes: [circle(810, 760, 52)] },
  ],
  dots: [pupil(822, 765, 24)],
  lines: [{ points: smile(860, 820, 50, 40, 120), width: 12 }],
};

const owl: Page = {
  id: 'owl_001',
  title: { en: 'Wise Owl', ar: 'البومة الحكيمة' },
  regions: [
    { id: 'branch', en: 'Branch', ar: 'الغصن', shapes: [tube(curve([[60, 1380], [400, 1350], [800, 1360], [1140, 1320]]), 90)] },
    {
      id: 'leaves',
      en: 'Leaves',
      ar: 'الأوراق',
      shapes: [ellipse(170, 1270, 90, 45, -30), ellipse(1030, 1240, 90, 45, 25), ellipse(960, 1450, 80, 40, -20)],
    },
    {
      id: 'tufts',
      en: 'Ear tufts',
      ar: 'ريش الأذنين',
      shapes: [rounded([[390, 640], [350, 380], [540, 520]], 30), mirrorX(rounded([[390, 640], [350, 380], [540, 520]], 30))],
    },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(600, 900, 300, 440)] },
    { id: 'belly', en: 'Tummy', ar: 'البطن', shapes: [ellipse(600, 1060, 185, 240)] },
    {
      id: 'wings',
      en: 'Wings',
      ar: 'الجناحان',
      shapes: [ellipse(330, 1000, 85, 230, 12), mirrorX(ellipse(330, 1000, 85, 230, 12))],
    },
    { id: 'eye_patches', en: 'Around the eyes', ar: 'حول العينين', shapes: [circle(482, 690, 112), circle(718, 690, 112)] },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [circle(482, 690, 62), circle(718, 690, 62)] },
    { id: 'beak', en: 'Beak', ar: 'المنقار', shapes: [rounded([[555, 790], [645, 790], [600, 880]], 18)] },
    { id: 'feet', en: 'Feet', ar: 'القدمان', shapes: [ellipse(520, 1335, 60, 40), ellipse(680, 1335, 60, 40)] },
  ],
  dots: [pupil(492, 700, 28), pupil(708, 700, 28)],
  lines: [
    { points: arc(600, 1030, 70, 200, 340), width: 10 },
    { points: arc(560, 1120, 50, 200, 340), width: 10 },
    { points: arc(650, 1120, 50, 200, 340), width: 10 },
  ],
};

// ---------------------------------------------------------------------------
// Garden and sky
// ---------------------------------------------------------------------------

const petal = (i: number, n: number, offsetDeg: number): Poly => {
  const a = offsetDeg + (360 / n) * i;
  const r = (a * Math.PI) / 180;
  return ellipse(600 + 165 * Math.cos(r), 500 + 165 * Math.sin(r), 100, 62, a);
};

const flower: Page = {
  id: 'flower_001',
  title: { en: 'Smiling Flower', ar: 'الزهرة المبتسمة' },
  regions: [
    { id: 'stem', en: 'Stem', ar: 'الساق', shapes: [tube([[600, 1150], [600, 640]], 44, 'butt')] },
    { id: 'leaves', en: 'Leaves', ar: 'الأوراق', shapes: [ellipse(700, 900, 120, 48, -30), ellipse(500, 990, 120, 48, 30)] },
    { id: 'pot', en: 'Pot', ar: 'الأصيص', shapes: [rounded([[420, 1150], [780, 1150], [720, 1470], [480, 1470]], 30)] },
    { id: 'pot_rim', en: 'Pot rim', ar: 'حافة الأصيص', shapes: [roundRect(380, 1100, 820, 1200, 30)] },
    { id: 'petals_back', en: 'Back petals', ar: 'البتلات الخلفية', shapes: [0, 1, 2, 3, 4].map((i) => petal(i, 5, -54)) },
    { id: 'petals_front', en: 'Front petals', ar: 'البتلات الأمامية', shapes: [0, 1, 2, 3, 4].map((i) => petal(i, 5, -18)) },
    { id: 'center', en: 'Flower centre', ar: 'وسط الزهرة', shapes: [circle(600, 500, 115)] },
  ],
  dots: [pupil(560, 475, 15), pupil(640, 475, 15)],
  lines: [{ points: smile(600, 505, 50), width: 11 }],
};

const rays = Array.from({ length: 10 }, (_, i) => {
  const a = (36 * i * Math.PI) / 180;
  const c: Pt = [330, 380];
  const tip: Pt = [c[0] + 280 * Math.cos(a), c[1] + 280 * Math.sin(a)];
  const l: Pt = [c[0] + 150 * Math.cos(a - 0.22), c[1] + 150 * Math.sin(a - 0.22)];
  const r: Pt = [c[0] + 150 * Math.cos(a + 0.22), c[1] + 150 * Math.sin(a + 0.22)];
  return rounded([l, tip, r], 22);
});

const sky: Page = {
  id: 'sun_001',
  title: { en: 'Sun and Rainbow', ar: 'الشمس وقوس قزح' },
  regions: [
    { id: 'rainbow_outer', en: 'Outer rainbow band', ar: 'الحزام الخارجي لقوس قزح', shapes: [band(780, 1260, 340, 420, 180, 360)] },
    { id: 'rainbow_middle', en: 'Middle rainbow band', ar: 'الحزام الأوسط لقوس قزح', shapes: [band(780, 1260, 260, 340, 180, 360)] },
    { id: 'rainbow_inner', en: 'Inner rainbow band', ar: 'الحزام الداخلي لقوس قزح', shapes: [band(780, 1260, 180, 260, 180, 360)] },
    { id: 'rays', en: 'Sun rays', ar: 'أشعة الشمس', shapes: rays },
    { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [circle(330, 380, 165)] },
    {
      id: 'cloud',
      en: 'Cloud',
      ar: 'الغيمة',
      shapes: [
        blob([[760, 380], [820, 290], [920, 270], [990, 320], [1060, 300], [1120, 380], [1090, 460], [800, 470]]),
      ],
    },
    {
      id: 'hills',
      en: 'Hills',
      ar: 'التلال',
      shapes: [
        blob([[-60, 1260], [250, 1170], [560, 1250], [700, 1300], [900, 1220], [1260, 1240], [1260, 1660], [-60, 1660]]),
      ],
    },
  ],
  dots: [pupil(280, 350, 18), pupil(380, 350, 18)],
  lines: [{ points: smile(330, 390, 70), width: 12 }],
};

const butterfly: Page = {
  id: 'butterfly_001',
  title: { en: 'Butterfly', ar: 'الفراشة' },
  regions: [
    {
      id: 'lower_wings',
      en: 'Lower wings',
      ar: 'الجناحان السفليان',
      shapes: [ellipse(440, 1010, 170, 230, 30), mirrorX(ellipse(440, 1010, 170, 230, 30))],
    },
    {
      id: 'upper_wings',
      en: 'Upper wings',
      ar: 'الجناحان العلويان',
      shapes: [ellipse(370, 650, 250, 280, -35), mirrorX(ellipse(370, 650, 250, 280, -35))],
    },
    {
      id: 'wing_spots',
      en: 'Wing spots',
      ar: 'بقع الجناحين',
      shapes: [circle(330, 620, 85), mirrorX(circle(330, 620, 85)), circle(430, 1060, 60), mirrorX(circle(430, 1060, 60))],
    },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(600, 880, 55, 330)] },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [circle(600, 500, 85)] },
  ],
  dots: [pupil(570, 490, 14), pupil(630, 490, 14), circle(470, 250, 26), circle(730, 250, 26)],
  lines: [
    { points: smile(600, 510, 40), width: 10 },
    { points: curve([[565, 425], [530, 330], [470, 250]]), width: 12 },
    { points: curve([[635, 425], [670, 330], [730, 250]]), width: 12 },
  ],
};

const tree: Page = {
  id: 'tree_001',
  title: { en: 'Apple Tree', ar: 'شجرة التفاح' },
  regions: [
    {
      id: 'trunk',
      en: 'Trunk',
      ar: 'الجذع',
      shapes: [rounded([[530, 700], [670, 700], [700, 1260], [790, 1330], [410, 1330], [500, 1260]], 40)],
    },
    {
      id: 'leaves',
      en: 'Leaves',
      ar: 'الأوراق',
      shapes: [circle(600, 470, 250), circle(380, 640, 200), circle(820, 640, 200), circle(480, 800, 150), circle(720, 800, 150)],
    },
    {
      id: 'apples',
      en: 'Apples',
      ar: 'التفاحات',
      shapes: [circle(470, 420, 50), circle(720, 380, 50), circle(320, 700, 50), circle(860, 690, 50), circle(600, 640, 50)],
    },
    {
      id: 'grass',
      en: 'Grass',
      ar: 'العشب',
      shapes: [blob([[-60, 1320], [300, 1270], [600, 1300], [900, 1260], [1260, 1310], [1260, 1660], [-60, 1660]])],
    },
  ],
  lines: [
    [470, 370],
    [720, 330],
    [320, 650],
    [860, 640],
    [600, 590],
  ].map(([x, y]) => ({ points: curve([[x!, y! + 8], [x! + 8, y! - 28], [x! + 26, y! - 55]]), width: 11 })),
};

// ---------------------------------------------------------------------------
// Let's go
// ---------------------------------------------------------------------------

const car: Page = {
  id: 'car_001',
  title: { en: 'Little Car', ar: 'السيارة الصغيرة' },
  regions: [
    { id: 'road', en: 'Road', ar: 'الطريق', shapes: [roundRect(-40, 1230, 1240, 1420, 30)] },
    {
      id: 'car_body',
      en: 'Car body',
      ar: 'جسم السيارة',
      shapes: [roundRect(160, 850, 1040, 1150, 70), rounded([[350, 590], [820, 590], [930, 880], [260, 880]], 60)],
    },
    {
      id: 'windows',
      en: 'Windows',
      ar: 'النوافذ',
      shapes: [rounded([[385, 650], [570, 650], [570, 840], [320, 840]], 26), rounded([[630, 650], [790, 650], [870, 840], [630, 840]], 26)],
    },
    { id: 'lights', en: 'Lights', ar: 'الأضواء', shapes: [roundRect(960, 930, 1040, 1000, 24), roundRect(160, 930, 220, 1000, 24)] },
    { id: 'wheels', en: 'Wheels', ar: 'العجلات', shapes: [circle(380, 1160, 120), circle(830, 1160, 120)] },
    { id: 'hubcaps', en: 'Hubcaps', ar: 'أغطية العجلات', shapes: [circle(380, 1160, 50), circle(830, 1160, 50)] },
  ],
  lines: [
    { points: [[600, 870], [600, 1070]], width: 12 },
    { points: [[640, 930], [700, 930]], width: 14 },
    { points: [[300, 1330], [460, 1330]], width: 16 },
    { points: [[740, 1330], [900, 1330]], width: 16 },
  ],
};

const rocketBody = ellipse(600, 860, 190, 470);
const rocket: Page = {
  id: 'rocket_001',
  title: { en: 'Space Rocket', ar: 'صاروخ الفضاء' },
  regions: [
    {
      id: 'stars',
      en: 'Stars',
      ar: 'النجوم',
      shapes: [star(200, 260, 70, 32, 5, 10), star(1000, 420, 60, 28, 5, 9), star(170, 900, 50, 22, 5, 8), star(1040, 1050, 70, 32, 5, 10)],
    },
    { id: 'planet', en: 'Planet', ar: 'الكوكب', shapes: [circle(200, 1400, 130)] },
    { id: 'flame', en: 'Flame', ar: 'اللهب', shapes: [blob([[500, 1250], [700, 1250], [680, 1400], [600, 1530], [520, 1400]])] },
    {
      id: 'fins',
      en: 'Fins',
      ar: 'الأجنحة',
      shapes: [rounded([[470, 1000], [290, 1240], [300, 1340], [500, 1240]], 34), mirrorX(rounded([[470, 1000], [290, 1240], [300, 1340], [500, 1240]], 34))],
    },
    { id: 'body', en: 'Rocket body', ar: 'جسم الصاروخ', shapes: [rocketBody] },
    { id: 'nose', en: 'Nose cone', ar: 'مقدمة الصاروخ', shapes: [clipHalfPlane(rocketBody, ([, y]) => 560 - y)] },
    { id: 'window_frame', en: 'Window frame', ar: 'إطار النافذة', shapes: [circle(600, 780, 105)] },
    { id: 'window', en: 'Window', ar: 'النافذة', shapes: [circle(600, 780, 68)] },
    { id: 'stripe', en: 'Stripe', ar: 'الشريط', shapes: [clipHalfPlane(clipHalfPlane(rocketBody, ([, y]) => y - 1060), ([, y]) => 1140 - y)] },
  ],
  lines: [{ points: smile(1000, 330, 0) }].filter(() => false),
  dots: [circle(160, 1370, 18), circle(250, 1440, 26)],
};

const boat: Page = {
  id: 'boat_001',
  title: { en: 'Sailboat', ar: 'القارب الشراعي' },
  regions: [
    { id: 'mast', en: 'Mast', ar: 'الصاري', shapes: [roundRect(585, 300, 625, 1080, 14)] },
    { id: 'flag', en: 'Flag', ar: 'العلم', shapes: [rounded([[625, 300], [760, 345], [625, 390]], 14)] },
    { id: 'big_sail', en: 'Big sail', ar: 'الشراع الكبير', shapes: [rounded([[640, 420], [960, 1000], [640, 1000]], 34)] },
    { id: 'small_sail', en: 'Small sail', ar: 'الشراع الصغير', shapes: [rounded([[570, 500], [570, 1000], [300, 1000]], 34)] },
    { id: 'hull', en: 'Boat', ar: 'القارب', shapes: [rounded([[200, 1050], [1000, 1050], [870, 1250], [330, 1250]], 40)] },
    {
      id: 'waves',
      en: 'Waves',
      ar: 'الأمواج',
      shapes: [
        blob([[-60, 1230], [150, 1180], [350, 1240], [550, 1180], [750, 1240], [950, 1180], [1260, 1230], [1260, 1660], [-60, 1660]]),
      ],
    },
    { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [circle(220, 300, 110)] },
  ],
  dots: [circle(300, 1140, 24), circle(450, 1140, 24), circle(750, 1140, 24), circle(900, 1140, 24)].filter((_, i) => i !== 3),
  lines: [
    { points: arc(870, 250, 45, 200, 340), width: 11 },
    { points: arc(960, 250, 45, 200, 340), width: 11 },
    { points: arc(1010, 470, 35, 200, 340), width: 10 },
    { points: arc(1080, 470, 35, 200, 340), width: 10 },
  ],
};

const house: Page = {
  id: 'house_001',
  title: { en: 'Cozy House', ar: 'البيت الدافئ' },
  regions: [
    { id: 'smoke', en: 'Smoke', ar: 'الدخان', shapes: [circle(860, 280, 50), circle(920, 200, 38), circle(990, 140, 28)] },
    { id: 'chimney', en: 'Chimney', ar: 'المدخنة', shapes: [roundRect(800, 340, 920, 620, 14)] },
    { id: 'walls', en: 'Walls', ar: 'الجدران', shapes: [roundRect(250, 720, 950, 1300, 20)] },
    { id: 'roof', en: 'Roof', ar: 'السقف', shapes: [rounded([[600, 330], [1040, 760], [160, 760]], 40)] },
    { id: 'roof_window', en: 'Round window', ar: 'النافذة الدائرية', shapes: [circle(600, 580, 65)] },
    { id: 'door', en: 'Door', ar: 'الباب', shapes: [rounded([[520, 1000], [680, 1000], [680, 1300], [520, 1300]], 60)] },
    { id: 'windows', en: 'Windows', ar: 'النوافذ', shapes: [roundRect(320, 860, 470, 1010, 18), roundRect(730, 860, 880, 1010, 18)] },
    {
      id: 'grass',
      en: 'Grass',
      ar: 'العشب',
      shapes: [blob([[-60, 1290], [300, 1260], [600, 1290], [900, 1255], [1260, 1290], [1260, 1660], [-60, 1660]])],
    },
    { id: 'path', en: 'Path', ar: 'الممر', shapes: [rounded([[520, 1290], [680, 1290], [760, 1600], [440, 1600]], 20)] },
  ],
  dots: [circle(650, 1160, 14)],
  lines: [
    { points: [[395, 860], [395, 1010]], width: 10 },
    { points: [[320, 935], [470, 935]], width: 10 },
    { points: [[805, 860], [805, 1010]], width: 10 },
    { points: [[730, 935], [880, 935]], width: 10 },
  ],
};

// ---------------------------------------------------------------------------
// First shapes (big areas for the youngest)
// ---------------------------------------------------------------------------

const balloon = (cx: number, cy: number, rot: number): Poly => rotate(ellipse(cx, cy, 170, 215), rot, [cx, cy]);
const knot = (cx: number, cy: number, rot: number): Poly =>
  rotate(rounded([[cx - 30, cy + 245], [cx + 30, cy + 245], [cx, cy + 205]], 10), rot, [cx, cy]);
const balloons: Page = {
  id: 'balloons_001',
  title: { en: 'Balloons', ar: 'البالونات' },
  regions: [
    { id: 'left_balloon', en: 'Left balloon', ar: 'البالون الأيسر', shapes: [balloon(360, 560, -14)] },
    { id: 'right_balloon', en: 'Right balloon', ar: 'البالون الأيمن', shapes: [balloon(840, 560, 14)] },
    { id: 'middle_balloon', en: 'Middle balloon', ar: 'البالون الأوسط', shapes: [balloon(600, 440, 0)] },
    { id: 'knots', en: 'Knots', ar: 'العقد', shapes: [knot(360, 560, -14), knot(840, 560, 14), knot(600, 440, 0)] },
    { id: 'bow', en: 'Bow', ar: 'الفيونكة', shapes: [rounded([[600, 1250], [470, 1180], [470, 1320]], 26), rounded([[600, 1250], [730, 1180], [730, 1320]], 26)] },
    { id: 'bow_knot', en: 'Bow knot', ar: 'عقدة الفيونكة', shapes: [circle(600, 1250, 38)] },
  ],
  lines: [
    { points: curve([[420, 795], [470, 950], [560, 1120], [595, 1225]]), width: 10 },
    { points: curve([[600, 685], [580, 900], [620, 1080], [600, 1215]]), width: 10 },
    { points: curve([[780, 795], [730, 950], [640, 1120], [605, 1225]]), width: 10 },
  ],
};

const iceCream: Page = {
  id: 'icecream_001',
  title: { en: 'Ice Cream', ar: 'البوظة' },
  regions: [
    { id: 'cone', en: 'Cone', ar: 'البسكويت', shapes: [rounded([[400, 860], [800, 860], [600, 1460]], 40)] },
    { id: 'bottom_scoop', en: 'Bottom scoop', ar: 'الكرة السفلية', shapes: [ellipse(600, 820, 230, 150)] },
    { id: 'top_scoop', en: 'Top scoop', ar: 'الكرة العلوية', shapes: [circle(600, 590, 190)] },
    {
      id: 'sprinkles',
      en: 'Sprinkles',
      ar: 'الحلويات الملونة',
      shapes: [
        rotate(roundRect(500, 520, 560, 545, 12), 30, [530, 532]),
        rotate(roundRect(630, 480, 690, 505, 12), -25, [660, 492]),
        rotate(roundRect(660, 620, 720, 645, 12), 50, [690, 632]),
        rotate(roundRect(500, 650, 560, 675, 12), -40, [530, 662]),
        rotate(roundRect(580, 580, 640, 605, 12), 80, [610, 592]),
      ],
    },
    { id: 'cherry', en: 'Cherry', ar: 'الكرز', shapes: [circle(600, 370, 60)] },
  ],
  lines: [
    { points: curve([[610, 315], [630, 260], [680, 220]]), width: 12 },
    { points: [[470, 980], [700, 1180]], width: 9 },
    { points: [[520, 1150], [650, 1260]], width: 9 },
    { points: [[730, 980], [500, 1180]], width: 9 },
    { points: [[680, 1150], [550, 1260]], width: 9 },
  ],
};

const smileyStar: Page = {
  id: 'star_001',
  title: { en: 'Smiling Star', ar: 'النجمة المبتسمة' },
  regions: [
    {
      id: 'little_stars',
      en: 'Little stars',
      ar: 'النجوم الصغيرة',
      shapes: [star(200, 240, 80, 36, 5, 12), star(1000, 300, 70, 32, 5, 10), star(180, 1340, 70, 32, 5, 10), star(1020, 1380, 90, 40, 5, 12)],
    },
    { id: 'cloud', en: 'Cloud', ar: 'الغيمة', shapes: [blob([[300, 1300], [380, 1200], [520, 1180], [640, 1230], [760, 1200], [880, 1290], [820, 1390], [380, 1400]])] },
    { id: 'star', en: 'Big star', ar: 'النجمة الكبيرة', shapes: [star(600, 760, 460, 210, 5, 60)] },
    { id: 'cheeks', en: 'Cheeks', ar: 'الخدّان', shapes: [circle(470, 860, 45), circle(730, 860, 45)] },
  ],
  dots: [ellipse(520, 750, 22, 32), ellipse(680, 750, 22, 32)],
  lines: [{ points: smile(600, 810, 80), width: 14 }],
};

for (const page of [cat, fish, owl, flower, sky, butterfly, tree, car, rocket, boat, house, balloons, iceCream, smileyStar]) {
  writePage(page, NOTES);
}
