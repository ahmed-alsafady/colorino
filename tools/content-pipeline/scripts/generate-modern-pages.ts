/**
 * Generates the "Modern" style pages (ADR 013): flat geometric shapes,
 * thinner outlines and more, smaller regions, for ages 4–10. Every page is
 * original work built from simple shapes with scripts/lib/draw.ts.
 *
 * The pages of the Under the Sea and Space Explorers packs are SAMPLE art
 * (catalog `"sample": true`): placeholders so the shop can be built and
 * tested while the repository is public. Real paid artwork is never
 * committed here.
 *
 * Run: npm run generate:modern
 */
import {
  arc,
  blob,
  circle,
  clipHalfPlane,
  curve,
  cw,
  ellipse,
  mirrorX,
  resample,
  rotate,
  roundRect,
  rounded,
  star,
  translate,
  tube,
  writePage,
  type Page,
  type Poly,
  type Pt,
} from './lib/draw.js';

const NOTES = 'Modern style. Drawn from geometric primitives by tools/content-pipeline/scripts/generate-modern-pages.ts.';
const SAMPLE_NOTES = `${NOTES} SAMPLE art for a paid pack; replace with the real pack art from the private content source before release.`;

/** Modern pages use thinner outlines than classic ones (14). */
const LINE = 10;

const dot = (x: number, y: number, r = 14): Poly => circle(x, y, r);
const smile = (cx: number, cy: number, r: number, from = 25, to = 155): Pt[] => arc(cx, cy, r, from, to);

/** The part of a convex polygon between two horizontal lines. */
const strip = (p: Poly, y0: number, y1: number): Poly =>
  clipHalfPlane(clipHalfPlane(p, (q) => q[1] - y0), (q) => y1 - q[1]);

/** The part of a convex polygon above (smaller y than) a horizontal line. */
const above = (p: Poly, y: number): Poly => clipHalfPlane(p, (q) => y - q[1]);

/** Half of an elliptical ring: outer arc then inner arc back (angles in degrees, 0 = right, 90 = down). */
function ringPart(cx: number, cy: number, rxo: number, ryo: number, thickness: number, from: number, to: number): Poly {
  const pts: Pt[] = [];
  const n = 60;
  for (let i = 0; i <= n; i++) {
    const a = ((from + ((to - from) * i) / n) * Math.PI) / 180;
    pts.push([cx + rxo * Math.cos(a), cy + ryo * Math.sin(a)]);
  }
  const rxi = rxo - thickness;
  const ryi = ryo - thickness * (ryo / rxo);
  for (let i = n; i >= 0; i--) {
    const a = ((from + ((to - from) * i) / n) * Math.PI) / 180;
    pts.push([cx + rxi * Math.cos(a), cy + ryi * Math.sin(a)]);
  }
  return cw(resample(pts));
}

/** Water or ground with a scalloped top edge (a row of half circles), filling to the bottom of the page. */
function scallops(y: number, r: number, phase = 0, bottom = 1640): Poly {
  const pts: Pt[] = [];
  for (let c = -r + phase; c - r < 1200 + r; c += 2 * r) pts.push(...arc(c, y, r, 180, 360).slice(0, -1));
  const last = pts[pts.length - 1]!;
  pts.push([last[0], bottom], [pts[0]![0], bottom]);
  return cw(resample(pts));
}

/** A wavy line of ground across the page, filling to the bottom. */
const ground = (tops: Pt[]): Poly => blob([[-80, tops[0]![1]], ...tops, [1280, tops[tops.length - 1]![1]], [1280, 1680], [-80, 1680]]);

/** A flat-top hexagon. */
function hexagon(cx: number, cy: number, r: number, radius = 10): Poly {
  return rounded(
    Array.from({ length: 6 }, (_, i) => {
      const a = (60 * i * Math.PI) / 180;
      return [cx + r * Math.cos(a), cy + r * Math.sin(a)] as Pt;
    }),
    radius,
  );
}

/** A small fish facing right: oval body plus a triangle tail. */
const littleFish = (x: number, y: number, s = 1): Poly[] => [
  ellipse(x, y, 60 * s, 36 * s),
  rounded([[x - 45 * s, y], [x - 100 * s, y - 38 * s], [x - 100 * s, y + 38 * s]], 8),
];

const sparkle = (x: number, y: number, r: number): Poly => star(x, y, r, r * 0.38, 4, Math.max(3, r * 0.1));

// ---------------------------------------------------------------------------
// Geo Zoo (free)
// ---------------------------------------------------------------------------

const foxTail: Poly = rounded([[720, 1330], [1080, 1240], [1120, 920], [880, 1140]], 50);

const fox: Page = {
  id: 'fox_001',
  title: { en: 'Geometric Fox', ar: 'الثعلب الهندسي' },
  lineWidth: LINE,
  regions: [
    { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [circle(600, 700, 440)] },
    { id: 'hills', en: 'Hills', ar: 'التلال', shapes: [ground([[200, 1240], [600, 1290], [1000, 1220]])] },
    { id: 'tail', en: 'Tail', ar: 'الذيل', shapes: [foxTail] },
    { id: 'tail_tip', en: 'Tail tip', ar: 'طرف الذيل', shapes: [clipHalfPlane(foxTail, (q) => 1060 - q[1])] },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [rounded([[440, 1360], [760, 1360], [700, 900], [500, 900]], 40)] },
    { id: 'chest', en: 'Chest', ar: 'الصدر', shapes: [rounded([[530, 940], [670, 940], [600, 1220]], 24)] },
    { id: 'paws', en: 'Paws', ar: 'الكفوف', shapes: [roundRect(455, 1300, 575, 1385, 30), roundRect(625, 1300, 745, 1385, 30)] },
    {
      id: 'ears',
      en: 'Ears',
      ar: 'الأذنان',
      shapes: [rounded([[400, 600], [430, 320], [580, 560]], 24), mirrorX(rounded([[400, 600], [430, 320], [580, 560]], 24))],
    },
    {
      id: 'inner_ears',
      en: 'Inside the ears',
      ar: 'داخل الأذنين',
      shapes: [rounded([[440, 555], [452, 410], [535, 540]], 14), mirrorX(rounded([[440, 555], [452, 410], [535, 540]], 14))],
    },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [rounded([[360, 560], [840, 560], [760, 770], [600, 930], [440, 770]], 40)] },
    { id: 'muzzle', en: 'Muzzle', ar: 'الخطم', shapes: [rounded([[450, 775], [600, 712], [750, 775], [600, 930]], 30)] },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [ellipse(510, 670, 34, 40), ellipse(690, 670, 34, 40)] },
    { id: 'nose', en: 'Nose', ar: 'الأنف', shapes: [rounded([[562, 868], [638, 868], [600, 915]], 12)] },
  ],
  dots: [dot(515, 678, 17), dot(695, 678, 17)],
  lines: [
    { points: [[600, 650], [600, 610]], width: LINE },
    { points: [[560, 640], [545, 605]], width: LINE },
    { points: [[640, 640], [655, 605]], width: LINE },
  ],
};

const penguin: Page = {
  id: 'penguin_001',
  title: { en: 'Penguin on the Ice', ar: 'البطريق على الجليد' },
  lineWidth: LINE,
  regions: [
    {
      id: 'snowflakes',
      en: 'Snowflakes',
      ar: 'ندف الثلج',
      shapes: [star(150, 230, 60, 22, 6, 6), star(1050, 180, 52, 20, 6, 5), star(900, 380, 36, 14, 6, 4), star(310, 430, 40, 15, 6, 4), star(560, 170, 30, 12, 6, 3)],
    },
    {
      id: 'icebergs',
      en: 'Icebergs',
      ar: 'الجبال الجليدية',
      shapes: [rounded([[-20, 1120], [250, 620], [540, 1120]], 30), rounded([[640, 1120], [980, 540], [1220, 880], [1220, 1120]], 30)],
    },
    {
      id: 'iceberg_shade',
      en: 'Iceberg shadows',
      ar: 'ظلال الجبال الجليدية',
      shapes: [rounded([[250, 640], [520, 1110], [370, 1110]], 14), rounded([[985, 570], [1200, 890], [1200, 1110], [1070, 1110]], 14)],
    },
    { id: 'sea', en: 'Sea', ar: 'البحر', shapes: [scallops(1130, 50)] },
    { id: 'ice_floe', en: 'Ice floe', ar: 'قطعة الجليد', shapes: [ellipse(600, 1340, 400, 90)] },
    { id: 'feet', en: 'Feet', ar: 'القدمان', shapes: [ellipse(520, 1320, 72, 32), ellipse(680, 1320, 72, 32)] },
    { id: 'wings', en: 'Wings', ar: 'الجناحان', shapes: [ellipse(385, 1000, 66, 190, 20), mirrorX(ellipse(385, 1000, 66, 190, 20))] },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(600, 950, 250, 380)] },
    { id: 'belly', en: 'Tummy', ar: 'البطن', shapes: [ellipse(600, 1050, 170, 260)] },
    { id: 'face', en: 'Face', ar: 'الوجه', shapes: [circle(545, 650, 82), circle(655, 650, 82)] },
    { id: 'scarf', en: 'Scarf', ar: 'الوشاح', shapes: [roundRect(380, 745, 820, 820, 36), rotate(roundRect(690, 780, 770, 990, 28), -8, [730, 790])] },
    {
      id: 'scarf_stripes',
      en: 'Scarf stripes',
      ar: 'خطوط الوشاح',
      shapes: [roundRect(450, 752, 490, 813, 10), roundRect(560, 752, 600, 813, 10), rotate(roundRect(698, 900, 762, 935, 10), -8, [730, 790])],
    },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [circle(548, 640, 28), circle(652, 640, 28)] },
    { id: 'cheeks', en: 'Cheeks', ar: 'الخدّان', shapes: [circle(505, 700, 22), circle(695, 700, 22)] },
    { id: 'beak', en: 'Beak', ar: 'المنقار', shapes: [rounded([[560, 680], [640, 680], [600, 735]], 12)] },
  ],
  dots: [dot(553, 646, 13), dot(657, 646, 13)],
};

const whaleBody: Poly = blob([[230, 880], [330, 730], [560, 690], [800, 760], [960, 900], [900, 1060], [680, 1140], [420, 1140], [270, 1060]]);

const whale: Page = {
  id: 'whale_001',
  title: { en: 'Happy Whale', ar: 'الحوت السعيد' },
  lineWidth: LINE,
  regions: [
    { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [circle(1000, 240, 110)] },
    {
      id: 'clouds',
      en: 'Clouds',
      ar: 'الغيوم',
      shapes: [blob([[90, 300], [150, 220], [260, 210], [330, 250], [420, 240], [470, 310], [420, 360], [130, 360]])],
    },
    {
      id: 'spout',
      en: 'Water spout',
      ar: 'نافورة الماء',
      shapes: [
        tube(curve([[470, 700], [430, 560], [350, 470]]), 38),
        tube(curve([[480, 700], [480, 540], [490, 420]]), 38),
        tube(curve([[490, 700], [540, 560], [620, 480]]), 38),
      ],
    },
    { id: 'drops', en: 'Drops', ar: 'القطرات', shapes: [ellipse(320, 420, 26, 36, -30), ellipse(495, 360, 24, 34), ellipse(660, 430, 26, 36, 30)] },
    { id: 'waves_back', en: 'Far waves', ar: 'الأمواج البعيدة', shapes: [scallops(1000, 60, 30)] },
    { id: 'tail', en: 'Tail', ar: 'الذيل', shapes: [rounded([[900, 930], [1140, 720], [1060, 930], [1150, 1110]], 40)] },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [whaleBody] },
    { id: 'belly', en: 'Tummy', ar: 'البطن', shapes: [clipHalfPlane(whaleBody, (q) => q[1] - 1000 - 0.18 * (q[0] - 600))] },
    { id: 'fin', en: 'Flipper', ar: 'الزعنفة', shapes: [rounded([[560, 960], [700, 975], [610, 1080]], 26)] },
    { id: 'eye', en: 'Eye', ar: 'العين', shapes: [circle(360, 870, 30)] },
    { id: 'waves_middle', en: 'Middle waves', ar: 'الأمواج الوسطى', shapes: [scallops(1190, 55, 70)] },
    { id: 'waves_front', en: 'Near waves', ar: 'الأمواج القريبة', shapes: [scallops(1390, 70, 0)] },
  ],
  dots: [dot(366, 874, 14)],
  lines: [
    { points: smile(330, 910, 70, 40, 120), width: LINE },
    { points: curve([[850, 300], [880, 270], [910, 300]]), width: LINE },
    { points: curve([[910, 300], [940, 270], [970, 300]]), width: LINE },
    { points: curve([[700, 210], [725, 185], [750, 210]]), width: LINE },
    { points: curve([[750, 210], [775, 185], [800, 210]]), width: LINE },
  ],
};

const bear: Page = {
  id: 'bear_001',
  title: { en: 'Bear with a Heart', ar: 'الدب والقلب' },
  lineWidth: LINE,
  regions: [
    { id: 'sun', en: 'Sun', ar: 'الشمس', shapes: [circle(1000, 230, 100)] },
    {
      id: 'mountains',
      en: 'Mountains',
      ar: 'الجبال',
      shapes: [rounded([[-40, 1160], [280, 560], [640, 1160]], 30), rounded([[480, 1160], [880, 500], [1260, 1160]], 30)],
    },
    {
      id: 'snow',
      en: 'Snow caps',
      ar: 'قمم الثلج',
      shapes: [above(rounded([[-40, 1160], [280, 560], [640, 1160]], 30), 700), above(rounded([[480, 1160], [880, 500], [1260, 1160]], 30), 650)],
    },
    { id: 'grass', en: 'Grass', ar: 'العشب', shapes: [ground([[200, 1110], [600, 1150], [1000, 1100]])] },
    { id: 'ears', en: 'Ears', ar: 'الأذنان', shapes: [circle(425, 590, 78), circle(775, 590, 78)] },
    { id: 'inner_ears', en: 'Inside the ears', ar: 'داخل الأذنين', shapes: [circle(425, 590, 40), circle(775, 590, 40)] },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [ellipse(600, 1130, 260, 270)] },
    { id: 'belly', en: 'Tummy', ar: 'البطن', shapes: [ellipse(600, 1180, 160, 170)] },
    { id: 'legs', en: 'Legs', ar: 'الساقان', shapes: [ellipse(460, 1370, 100, 75), ellipse(740, 1370, 100, 75)] },
    { id: 'foot_pads', en: 'Foot pads', ar: 'باطن القدمين', shapes: [circle(450, 1380, 38), circle(750, 1380, 38)] },
    { id: 'heart', en: 'Heart', ar: 'القلب', shapes: [circle(555, 1080, 62), circle(645, 1080, 62), rounded([[497, 1105], [703, 1105], [600, 1225]], 18)] },
    { id: 'arms', en: 'Arms', ar: 'الذراعان', shapes: [ellipse(455, 1080, 56, 120, -40), mirrorX(ellipse(455, 1080, 56, 120, -40))] },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [ellipse(600, 770, 230, 200)] },
    { id: 'muzzle', en: 'Muzzle', ar: 'الخطم', shapes: [ellipse(600, 850, 100, 72)] },
    { id: 'nose', en: 'Nose', ar: 'الأنف', shapes: [ellipse(600, 812, 38, 26)] },
    { id: 'cheeks', en: 'Cheeks', ar: 'الخدّان', shapes: [circle(460, 830, 30), circle(740, 830, 30)] },
  ],
  dots: [ellipse(520, 735, 18, 24), ellipse(680, 735, 18, 24)],
  lines: [
    { points: [[600, 838], [600, 862]], width: LINE },
    { points: smile(575, 860, 25, 20, 160), width: LINE },
    { points: smile(625, 860, 25, 20, 160), width: LINE },
  ],
};

// ---------------------------------------------------------------------------
// Under the Sea (paid pack, SAMPLE art)
// ---------------------------------------------------------------------------

const tentacle = (x0: number, dir: number): Poly =>
  tube(curve([[x0, 960], [x0 + dir * 30, 1100], [x0 - dir * 15, 1220], [x0 + dir * 45, 1330]]), 58);

const octopus: Page = {
  id: 'octopus_001',
  title: { en: 'Octopus Hello', ar: 'مرحبا أيها الأخطبوط' },
  lineWidth: LINE,
  regions: [
    { id: 'fish', en: 'Little fish', ar: 'الأسماك الصغيرة', shapes: [...littleFish(220, 260, 0.9), ...littleFish(1000, 330, 0.7)] },
    { id: 'sand', en: 'Sand', ar: 'الرمل', shapes: [ground([[150, 1420], [600, 1460], [1050, 1410]])] },
    {
      id: 'coral',
      en: 'Coral',
      ar: 'المرجان',
      shapes: [
        tube(curve([[140, 1460], [150, 1260], [110, 1100]]), 50),
        tube(curve([[150, 1330], [250, 1240], [260, 1140]]), 40),
        tube(curve([[130, 1220], [60, 1150], [60, 1060]]), 36),
      ],
    },
    { id: 'starfish', en: 'Starfish', ar: 'نجم البحر', shapes: [star(1010, 1470, 90, 40, 5, 14, -80)] },
    { id: 'bubbles', en: 'Bubbles', ar: 'الفقاعات', shapes: [circle(940, 760, 40), circle(1000, 640, 28), circle(960, 540, 18), circle(250, 820, 30), circle(210, 720, 20)] },
    {
      id: 'tentacles',
      en: 'Tentacles',
      ar: 'المجسات',
      shapes: [tentacle(400, -1.6), tentacle(485, -1), tentacle(560, -0.4), tentacle(640, 0.4), tentacle(715, 1), tentacle(800, 1.6)],
    },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [ellipse(600, 680, 300, 330), ellipse(600, 920, 270, 110)] },
    { id: 'spots', en: 'Spots', ar: 'البقع', shapes: [circle(470, 520, 42), circle(700, 470, 32), circle(760, 620, 46), circle(560, 400, 24), circle(420, 660, 26)] },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [ellipse(505, 780, 56, 66), ellipse(695, 780, 56, 66)] },
    { id: 'cheeks', en: 'Cheeks', ar: 'الخدّان', shapes: [circle(420, 880, 30), circle(780, 880, 30)] },
  ],
  dots: [dot(515, 795, 24), dot(705, 795, 24)],
  lines: [{ points: smile(600, 860, 60), width: LINE }],
};

const plateCenters: Pt[] = [0, 1, 2, 3, 4, 5].map((i) => {
  const a = ((30 + 60 * i) * Math.PI) / 180;
  return [600 + 190 * Math.cos(a), 870 + 205 * Math.sin(a)];
});

const turtle: Page = {
  id: 'turtle_001',
  title: { en: 'Sea Turtle', ar: 'السلحفاة البحرية' },
  lineWidth: LINE,
  regions: [
    {
      id: 'seagrass',
      en: 'Sea grass',
      ar: 'الأعشاب البحرية',
      shapes: [
        tube(curve([[110, 1640], [80, 1440], [150, 1300], [110, 1160]]), 44),
        tube(curve([[200, 1640], [240, 1480], [190, 1380]]), 38),
        tube(curve([[1080, 1640], [1120, 1460], [1060, 1320], [1100, 1200]]), 44),
      ],
    },
    { id: 'fish', en: 'Little fish', ar: 'الأسماك الصغيرة', shapes: [...littleFish(220, 300, 0.9), ...littleFish(1010, 420, 0.8)] },
    { id: 'bubbles', en: 'Bubbles', ar: 'الفقاعات', shapes: [circle(870, 240, 32), circle(920, 150, 20), circle(330, 1350, 26)] },
    {
      id: 'flippers',
      en: 'Flippers',
      ar: 'الزعانف',
      shapes: [ellipse(330, 620, 70, 170, 55), mirrorX(ellipse(330, 620, 70, 170, 55)), ellipse(380, 1160, 55, 120, -45), mirrorX(ellipse(380, 1160, 55, 120, -45))],
    },
    { id: 'tail', en: 'Tail', ar: 'الذيل', shapes: [rounded([[560, 1230], [640, 1230], [600, 1330]], 14)] },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [ellipse(600, 400, 115, 135)] },
    { id: 'shell', en: 'Shell', ar: 'الصدفة', shapes: [ellipse(600, 870, 330, 400)] },
    { id: 'middle_plate', en: 'Middle plate', ar: 'القطعة الوسطى', shapes: [hexagon(600, 870, 115, 14)] },
    { id: 'plates', en: 'Shell plates', ar: 'قطع الصدفة', shapes: plateCenters.map(([x, y]) => hexagon(x, y, 82, 12)) },
  ],
  dots: [dot(555, 380, 15), dot(645, 380, 15)],
  lines: [{ points: smile(600, 420, 40), width: LINE }],
};

const bell: Poly = above(ellipse(600, 650, 310, 300), 720);

const jellyfish: Page = {
  id: 'jellyfish_001',
  title: { en: 'Jolly Jellyfish', ar: 'قنديل البحر المرح' },
  lineWidth: LINE,
  regions: [
    { id: 'sand', en: 'Sand', ar: 'الرمل', shapes: [ground([[150, 1430], [600, 1470], [1050, 1420]])] },
    { id: 'rocks', en: 'Rocks', ar: 'الصخور', shapes: [blob([[60, 1460], [120, 1360], [250, 1350], [320, 1450], [260, 1500], [100, 1500]]), blob([[900, 1480], [960, 1400], [1090, 1390], [1150, 1470], [1080, 1520]])] },
    { id: 'starfish', en: 'Starfish', ar: 'نجم البحر', shapes: [star(620, 1500, 70, 30, 5, 12, -60)] },
    { id: 'fish', en: 'Little fish', ar: 'الأسماك الصغيرة', shapes: [...littleFish(980, 300, 0.8), ...littleFish(1040, 470, 0.6), ...littleFish(180, 1100, 0.8)] },
    {
      id: 'tentacles',
      en: 'Tentacles',
      ar: 'المجسات',
      shapes: [370, 485, 600, 715, 830].map((x, i) =>
        tube(curve([[x, 740], [x - 35, 900], [x + 30, 1060], [x - 25, 1180 + (i % 2) * 50]]), 36),
      ),
    },
    { id: 'frills', en: 'Frills', ar: 'الحواف', shapes: [330, 420, 510, 600, 690, 780, 870].map((x) => circle(x, 725, 50)) },
    { id: 'bell', en: 'Bell', ar: 'المظلة', shapes: [bell] },
    {
      id: 'bell_pattern',
      en: 'Bell pattern',
      ar: 'نقش المظلة',
      shapes: [ringPart(600, 700, 250, 240, 46, 195, 345), circle(600, 450, 34), circle(470, 500, 22), circle(730, 500, 22)],
    },
    { id: 'cheeks', en: 'Cheeks', ar: 'الخدّان', shapes: [circle(480, 660, 26), circle(720, 660, 26)] },
  ],
  dots: [ellipse(540, 600, 16, 22), ellipse(660, 600, 16, 22)],
  lines: [{ points: smile(600, 630, 45), width: LINE }],
};

const hull: Poly = roundRect(220, 700, 980, 1060, 180);

const submarine: Page = {
  id: 'submarine_001',
  title: { en: 'Little Submarine', ar: 'الغواصة الصغيرة' },
  lineWidth: LINE,
  regions: [
    { id: 'sea_floor', en: 'Sea floor', ar: 'قاع البحر', shapes: [ground([[150, 1380], [600, 1420], [1050, 1370]])] },
    { id: 'rocks', en: 'Rocks', ar: 'الصخور', shapes: [blob([[700, 1420], [760, 1330], [900, 1320], [980, 1420], [900, 1460], [760, 1460]])] },
    {
      id: 'seaweed',
      en: 'Seaweed',
      ar: 'الأعشاب البحرية',
      shapes: [tube(curve([[250, 1440], [210, 1300], [270, 1200], [230, 1110]]), 44), tube(curve([[1100, 1420], [1140, 1300], [1080, 1220]]), 40)],
    },
    { id: 'fish', en: 'Little fish', ar: 'الأسماك الصغيرة', shapes: [...littleFish(250, 330, 0.9), ...littleFish(420, 220, 0.6)] },
    { id: 'bubbles', en: 'Bubbles', ar: 'الفقاعات', shapes: [circle(110, 700, 28), circle(70, 590, 20), circle(120, 500, 14)] },
    { id: 'light', en: 'Light beam', ar: 'شعاع الضوء', shapes: [rounded([[960, 840], [1220, 700], [1220, 1060], [960, 920]], 10)] },
    { id: 'periscope', en: 'Periscope', ar: 'المنظار', shapes: [tube([[640, 600], [640, 420], [740, 420]], 40)] },
    { id: 'tower', en: 'Tower', ar: 'البرج', shapes: [roundRect(460, 540, 720, 760, 36)] },
    { id: 'tail_fin', en: 'Tail fin', ar: 'زعنفة الذيل', shapes: [rounded([[260, 820], [130, 720], [130, 1040], [260, 940]], 20)] },
    { id: 'propeller', en: 'Propeller', ar: 'المروحة', shapes: [ellipse(105, 800, 28, 66), ellipse(105, 960, 28, 66), circle(120, 880, 30)] },
    { id: 'hull', en: 'Body', ar: 'الجسم', shapes: [hull] },
    { id: 'stripe', en: 'Stripe', ar: 'الشريط', shapes: [strip(hull, 975, 1025)] },
    { id: 'rims', en: 'Window rims', ar: 'إطارات النوافذ', shapes: [circle(400, 860, 66), circle(600, 860, 66), circle(800, 860, 66)] },
    { id: 'windows', en: 'Windows', ar: 'النوافذ', shapes: [circle(400, 860, 42), circle(600, 860, 42), circle(800, 860, 42)] },
  ],
  lines: [
    { points: arc(400, 860, 26, 200, 260), width: 8 },
    { points: arc(600, 860, 26, 200, 260), width: 8 },
    { points: arc(800, 860, 26, 200, 260), width: 8 },
  ],
};

// ---------------------------------------------------------------------------
// Space Explorers (paid pack, SAMPLE art)
// ---------------------------------------------------------------------------

const twinkles = (pts: Array<[number, number, number]>): Poly[] => pts.map(([x, y, r]) => star(x, y, r, r * 0.45, 5, Math.max(3, r * 0.12)));

const planetCenter: Pt = [600, 820];
const planetDisc: Poly = circle(planetCenter[0], planetCenter[1], 300);
const tilt = (p: Poly): Poly => rotate(p, -14, planetCenter);

const planet: Page = {
  id: 'planet_001',
  title: { en: 'Ringed Planet', ar: 'الكوكب ذو الحلقات' },
  lineWidth: LINE,
  regions: [
    { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: twinkles([[150, 200, 50], [420, 160, 30], [1050, 620, 40], [130, 1250, 44], [560, 1450, 34], [1060, 1380, 50]]) },
    { id: 'moon', en: 'Moon', ar: 'القمر', shapes: [circle(980, 280, 95)] },
    { id: 'craters', en: 'Craters', ar: 'الفوهات', shapes: [circle(950, 250, 24), circle(1015, 315, 16), circle(1010, 225, 12)] },
    { id: 'comet', en: 'Comet', ar: 'المذنب', shapes: [tube(curve([[140, 560], [230, 520], [330, 500]]), 30), circle(140, 560, 40)] },
    { id: 'ring_back', en: 'Back of the ring', ar: 'الحلقة الخلفية', shapes: [tilt(ringPart(600, 820, 520, 130, 60, 180, 360))] },
    { id: 'planet', en: 'Planet', ar: 'الكوكب', shapes: [planetDisc] },
    { id: 'bands', en: 'Planet stripes', ar: 'خطوط الكوكب', shapes: [tilt(strip(planetDisc, 660, 720)), tilt(strip(planetDisc, 900, 980))] },
    { id: 'ring_front', en: 'Front of the ring', ar: 'الحلقة الأمامية', shapes: [tilt(ringPart(600, 820, 520, 130, 60, 0, 180))] },
  ],
  dots: [sparkle(450, 620, 26)],
};

const saucer: Poly = ellipse(600, 820, 400, 110);

const ufo: Page = {
  id: 'ufo_001',
  title: { en: 'Friendly Flying Saucer', ar: 'الصحن الطائر الودود' },
  lineWidth: LINE,
  regions: [
    { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: twinkles([[150, 210, 46], [1040, 180, 40], [900, 440, 26], [260, 520, 30], [1080, 900, 36], [110, 960, 34]]) },
    { id: 'beam', en: 'Light beam', ar: 'شعاع الضوء', shapes: [rounded([[470, 880], [730, 880], [920, 1380], [280, 1380]], 20)] },
    { id: 'ground', en: 'Ground', ar: 'الأرض', shapes: [ground([[200, 1360], [600, 1400], [1000, 1340]])] },
    { id: 'craters', en: 'Craters', ar: 'الفوهات', shapes: [ellipse(240, 1470, 90, 30), ellipse(960, 1440, 70, 24), ellipse(640, 1530, 60, 20)] },
    { id: 'dome', en: 'Glass dome', ar: 'القبة الزجاجية', shapes: [above(ellipse(600, 780, 210, 230), 800)] },
    { id: 'antennas', en: 'Antennas', ar: 'الهوائيات', shapes: [tube(curve([[560, 640], [530, 580], [500, 560]]), 16), tube(curve([[640, 640], [670, 580], [700, 560]]), 16)] },
    { id: 'antenna_balls', en: 'Antenna balls', ar: 'كرات الهوائيات', shapes: [circle(495, 555, 22), circle(705, 555, 22)] },
    { id: 'alien', en: 'Alien', ar: 'الكائن الفضائي', shapes: [ellipse(600, 700, 90, 80), roundRect(530, 740, 670, 800, 20)] },
    { id: 'saucer', en: 'Saucer', ar: 'الصحن', shapes: [saucer] },
    { id: 'saucer_band', en: 'Saucer band', ar: 'حزام الصحن', shapes: [strip(saucer, 835, 880)] },
    { id: 'lights', en: 'Lights', ar: 'الأضواء', shapes: [300, 420, 540, 660, 780, 900].map((x) => circle(x, 790 - (x === 300 || x === 900 ? 0 : 6), 22)) },
  ],
  dots: [ellipse(570, 690, 13, 18), ellipse(630, 690, 13, 18)],
  lines: [{ points: smile(600, 712, 28), width: LINE }],
};

const gear = (x: number, y: number, r: number): Poly => star(x, y, r, r * 0.8, 10, 4, 0);

const robot: Page = {
  id: 'robot_001',
  title: { en: 'Robot Pal', ar: 'صديقي الروبوت' },
  lineWidth: LINE,
  regions: [
    { id: 'gears', en: 'Gears', ar: 'التروس', shapes: [gear(170, 300, 110), gear(1030, 560, 90), gear(160, 1060, 80)] },
    { id: 'gear_middles', en: 'Gear middles', ar: 'وسط التروس', shapes: [circle(170, 300, 38), circle(1030, 560, 30), circle(160, 1060, 26)] },
    { id: 'floor', en: 'Floor', ar: 'الأرضية', shapes: [roundRect(-20, 1390, 1220, 1620, 10)] },
    { id: 'antenna', en: 'Antenna', ar: 'الهوائي', shapes: [tube([[600, 340], [600, 240]], 24, 'butt')] },
    { id: 'antenna_light', en: 'Antenna light', ar: 'ضوء الهوائي', shapes: [circle(600, 215, 40)] },
    { id: 'ears', en: 'Ears', ar: 'الأذنان', shapes: [roundRect(350, 420, 410, 540, 18), roundRect(790, 420, 850, 540, 18)] },
    { id: 'arms', en: 'Arms', ar: 'الذراعان', shapes: [tube(curve([[400, 760], [290, 860], [260, 1000]]), 60), mirrorX(tube(curve([[400, 760], [290, 860], [260, 1000]]), 60))] },
    { id: 'hands', en: 'Hands', ar: 'اليدان', shapes: [circle(255, 1040, 56), circle(945, 1040, 56)] },
    { id: 'legs', en: 'Legs', ar: 'الساقان', shapes: [roundRect(450, 1090, 545, 1330, 26), roundRect(655, 1090, 750, 1330, 26)] },
    { id: 'feet', en: 'Feet', ar: 'القدمان', shapes: [roundRect(405, 1310, 565, 1405, 40), roundRect(635, 1310, 795, 1405, 40)] },
    { id: 'neck', en: 'Neck', ar: 'الرقبة', shapes: [roundRect(555, 600, 645, 680, 12)] },
    { id: 'body', en: 'Body', ar: 'الجسم', shapes: [roundRect(360, 660, 840, 1120, 60)] },
    { id: 'panel', en: 'Screen', ar: 'الشاشة', shapes: [roundRect(450, 740, 750, 950, 30)] },
    { id: 'heart', en: 'Heart', ar: 'القلب', shapes: [circle(575, 830, 34), circle(625, 830, 34), rounded([[543, 845], [657, 845], [600, 905]], 10)] },
    { id: 'buttons', en: 'Buttons', ar: 'الأزرار', shapes: [circle(500, 1030, 34), circle(600, 1030, 34), circle(700, 1030, 34)] },
    { id: 'head', en: 'Head', ar: 'الرأس', shapes: [roundRect(400, 330, 800, 620, 56)] },
    { id: 'eyes', en: 'Eyes', ar: 'العينان', shapes: [circle(510, 445, 54), circle(690, 445, 54)] },
    { id: 'mouth', en: 'Mouth', ar: 'الفم', shapes: [roundRect(500, 530, 700, 585, 22)] },
  ],
  dots: [dot(520, 455, 22), dot(700, 455, 22)],
  lines: [
    { points: [[550, 532], [550, 583]], width: 8 },
    { points: [[600, 532], [600, 583]], width: 8 },
    { points: [[650, 532], [650, 583]], width: 8 },
  ],
};

const dome: Poly = above(ellipse(300, 1110, 230, 230), 1110);

const moonBase: Page = {
  id: 'moonbase_001',
  title: { en: 'Moon Rover', ar: 'مركبة القمر' },
  lineWidth: LINE,
  regions: [
    { id: 'stars', en: 'Stars', ar: 'النجوم', shapes: twinkles([[140, 220, 44], [450, 160, 30], [640, 380, 26], [120, 600, 34], [1100, 640, 30]]) },
    { id: 'earth', en: 'Planet Earth', ar: 'كوكب الأرض', shapes: [circle(940, 290, 140)] },
    {
      id: 'land',
      en: 'Land on Earth',
      ar: 'اليابسة على الأرض',
      shapes: [blob([[870, 210], [930, 190], [960, 240], [920, 300], [870, 290]]), blob([[980, 320], [1040, 300], [1050, 370], [1000, 400], [960, 370]])],
    },
    { id: 'ground', en: 'Moon ground', ar: 'سطح القمر', shapes: [ground([[200, 1080], [600, 1120], [1000, 1060]])] },
    { id: 'craters', en: 'Craters', ar: 'الفوهات', shapes: [ellipse(200, 1360, 110, 36), ellipse(700, 1450, 90, 30), ellipse(1030, 1330, 80, 26), ellipse(470, 1250, 60, 20)] },
    { id: 'base', en: 'Moon base', ar: 'قاعدة القمر', shapes: [dome] },
    { id: 'base_windows', en: 'Base windows', ar: 'نوافذ القاعدة', shapes: [circle(230, 1020, 34), circle(340, 990, 34), roundRect(260, 1040, 340, 1110, 20)] },
    { id: 'flag_pole', en: 'Flag pole', ar: 'سارية العلم', shapes: [tube([[470, 1110], [470, 820]], 16, 'butt')] },
    { id: 'flag', en: 'Flag', ar: 'العلم', shapes: [roundRect(478, 820, 620, 910, 10)] },
    { id: 'flag_star', en: 'Flag star', ar: 'نجمة العلم', shapes: [star(549, 865, 30, 13, 5, 4)] },
    { id: 'dish', en: 'Antenna dish', ar: 'طبق الهوائي', shapes: [tube([[880, 920], [880, 820]], 18, 'butt'), rotate(above(ellipse(880, 830, 80, 50), 830), 20, [880, 830])] },
    { id: 'cabin', en: 'Cabin', ar: 'المقصورة', shapes: [roundRect(680, 900, 900, 1000, 30)] },
    { id: 'cabin_window', en: 'Cabin window', ar: 'نافذة المقصورة', shapes: [roundRect(720, 920, 860, 975, 18)] },
    { id: 'rover', en: 'Rover', ar: 'المركبة', shapes: [roundRect(600, 980, 1040, 1120, 40)] },
    { id: 'wheels', en: 'Wheels', ar: 'العجلات', shapes: [circle(670, 1150, 66), circle(820, 1150, 66), circle(970, 1150, 66)] },
    { id: 'hubcaps', en: 'Hubcaps', ar: 'أغطية العجلات', shapes: [circle(670, 1150, 26), circle(820, 1150, 26), circle(970, 1150, 26)] },
  ],
};

for (const page of [fox, penguin, whale, bear]) writePage(page, NOTES);
for (const page of [octopus, turtle, jellyfish, submarine, planet, ufo, robot, moonBase]) writePage(page, SAMPLE_NOTES);

// Keep the helpers referenced even when a page stops using one.
void translate;
