/**
 * Generates the two hand-designed sample illustrations from simple geometric
 * parameters (ellipses, rectangles, quadratic curves). The output is plain
 * Colorino SVG Profile v1, so the files in content/ are the real masters; this
 * script only documents how they were drawn and lets us redraw them exactly.
 *
 * Run: npm run generate:samples
 */
import { colorIdeasFor } from './lib/color-ideas.js';
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { CONTENT_DIR } from '../src/paths.js';
import { formatNumber as f } from '../src/normalize/normalize.js';
import { sha256Hex, type Manifest } from '../src/manifest/validate-manifest.js';
import { validateProfileSvg } from '../src/profile/validate-svg.js';

const K = 0.5522847498; // cubic Bezier circle constant
const LINE = '#3E3654';
type Pt = [number, number];

function ellipse(cx: number, cy: number, rx: number, ry: number, rotDeg = 0, reverse = false): string {
  const t = (rotDeg * Math.PI) / 180;
  const p = ([x, y]: Pt): string => {
    const X = cx + x * Math.cos(t) - y * Math.sin(t);
    const Y = cy + x * Math.sin(t) + y * Math.cos(t);
    return `${f(X)} ${f(Y)}`;
  };
  // Four quarter arcs, clockwise on screen (y down): right, bottom, left, top.
  const quarters: Array<[Pt, Pt, Pt]> = [
    [[rx, K * ry], [K * rx, ry], [0, ry]],
    [[-K * rx, ry], [-rx, K * ry], [-rx, 0]],
    [[-rx, -K * ry], [-K * rx, -ry], [0, -ry]],
    [[K * rx, -ry], [rx, -K * ry], [rx, 0]],
  ];
  if (!reverse) {
    return `M ${p([rx, 0])} ${quarters.map(([a, b, c]) => `C ${p(a)} ${p(b)} ${p(c)}`).join(' ')} Z`;
  }
  // Same curve, traversed counter-clockwise.
  const rev: Array<[Pt, Pt, Pt]> = [
    [[rx, -K * ry], [K * rx, -ry], [0, -ry]],
    [[-K * rx, -ry], [-rx, -K * ry], [-rx, 0]],
    [[-rx, K * ry], [-K * rx, ry], [0, ry]],
    [[K * rx, ry], [rx, K * ry], [rx, 0]],
  ];
  return `M ${p([rx, 0])} ${rev.map(([a, b, c]) => `C ${p(a)} ${p(b)} ${p(c)}`).join(' ')} Z`;
}

function rect(x0: number, y0: number, x1: number, y1: number, reverse = false): string {
  const pts: Pt[] = reverse
    ? [[x0, y0], [x0, y1], [x1, y1], [x1, y0]]
    : [[x0, y0], [x1, y0], [x1, y1], [x0, y1]];
  return `M ${f(pts[0]![0])} ${f(pts[0]![1])} ${pts.slice(1).map(([x, y]) => `L ${f(x)} ${f(y)}`).join(' ')} Z`;
}

/** An outline of an ellipse as a filled ring (nonzero: outer clockwise, inner counter-clockwise). */
function ring(cx: number, cy: number, rx: number, ry: number, rot: number, width: number): string {
  return `${ellipse(cx, cy, rx + width / 2, ry + width / 2, rot)} ${ellipse(cx, cy, rx - width / 2, ry - width / 2, rot, true)}`;
}

interface EllipseShape {
  cx: number;
  cy: number;
  rx: number;
  ry: number;
  rot?: number;
}

function ellipsePoint(e: EllipseShape, rx: number, ry: number, theta: number): Pt {
  const t = ((e.rot ?? 0) * Math.PI) / 180;
  const x = rx * Math.cos(theta);
  const y = ry * Math.sin(theta);
  return [e.cx + x * Math.cos(t) - y * Math.sin(t), e.cy + x * Math.sin(t) + y * Math.cos(t)];
}

function insideEllipse(e: EllipseShape, [px, py]: Pt): boolean {
  const t = ((e.rot ?? 0) * Math.PI) / 180;
  const dx = px - e.cx;
  const dy = py - e.cy;
  const x = dx * Math.cos(t) + dy * Math.sin(t);
  const y = -dx * Math.sin(t) + dy * Math.cos(t);
  return (x / e.rx) ** 2 + (y / e.ry) ** 2 < 1;
}

/** Cubic segments approximating the elliptical arc from theta a to b (radians, any direction). */
function arcCubics(e: EllipseShape, rx: number, ry: number, a: number, b: number): string {
  const t = ((e.rot ?? 0) * Math.PI) / 180;
  const rotate = ([x, y]: Pt): Pt => [e.cx + x * Math.cos(t) - y * Math.sin(t), e.cy + x * Math.sin(t) + y * Math.cos(t)];
  const n = Math.max(1, Math.ceil(Math.abs(b - a) / (Math.PI / 4)));
  const step = (b - a) / n;
  const k = (4 / 3) * Math.tan(step / 4);
  const out: string[] = [];
  for (let i = 0; i < n; i++) {
    const t1 = a + i * step;
    const t2 = t1 + step;
    const p1: Pt = [rx * Math.cos(t1), ry * Math.sin(t1)];
    const p2: Pt = [rx * Math.cos(t2), ry * Math.sin(t2)];
    const c1 = rotate([p1[0] - k * rx * Math.sin(t1), p1[1] + k * ry * Math.cos(t1)]);
    const c2 = rotate([p2[0] + k * rx * Math.sin(t2), p2[1] - k * ry * Math.cos(t2)]);
    const e2 = rotate(p2);
    out.push(`C ${f(c1[0])} ${f(c1[1])} ${f(c2[0])} ${f(c2[1])} ${f(e2[0])} ${f(e2[1])}`);
  }
  return out.join(' ');
}

/**
 * The outline of an ellipse as filled ring pieces, leaving out the parts whose
 * centre line lies inside any of `occluders` (shapes drawn in front of it, or
 * other parts of the same region). Each visible run becomes one closed
 * "thick arc", so the line art only follows real region boundaries.
 */
function visibleOutline(e: EllipseShape, width: number, occluders: EllipseShape[]): string[] {
  const hidden = (theta: number) => occluders.some((o) => insideEllipse(o, ellipsePoint(e, e.rx, e.ry, theta)));
  const N = 1440;
  const samples = Array.from({ length: N }, (_, i) => hidden((2 * Math.PI * i) / N));
  if (samples.every((h) => !h)) return [ring(e.cx, e.cy, e.rx, e.ry, e.rot ?? 0, width)];
  if (samples.every((h) => h)) return [];
  // Refine a visible/hidden transition between two sample angles by bisection.
  const refine = (lo: number, hi: number) => {
    const hLo = hidden(lo);
    for (let i = 0; i < 40; i++) {
      const mid = (lo + hi) / 2;
      if (hidden(mid) === hLo) lo = mid;
      else hi = mid;
    }
    return (lo + hi) / 2;
  };
  const start = samples.findIndex((h, i) => h && !samples[(i + 1) % N]); // last hidden before a visible run
  const pieces: string[] = [];
  let i = start;
  for (let count = 0; count < N; ) {
    // i is hidden, i+1 visible: a run begins.
    const a = refine((2 * Math.PI * i) / N, (2 * Math.PI * (i + 1)) / N);
    let j = i + 1;
    while (!samples[j % N]) j++;
    const b = refine((2 * Math.PI * (j - 1)) / N, (2 * Math.PI * j) / N);
    const outer = { rx: e.rx + width / 2, ry: e.ry + width / 2 };
    const inner = { rx: e.rx - width / 2, ry: e.ry - width / 2 };
    const o0 = ellipsePoint(e, outer.rx, outer.ry, a);
    const i1 = ellipsePoint(e, inner.rx, inner.ry, b);
    pieces.push(
      `M ${f(o0[0])} ${f(o0[1])} ${arcCubics(e, outer.rx, outer.ry, a, b)} L ${f(i1[0])} ${f(i1[1])} ${arcCubics(e, inner.rx, inner.ry, b, a)} Z`,
    );
    // Skip the hidden stretch to the next run.
    let k = j;
    while (samples[k % N] && !(samples[k % N] && !samples[(k + 1) % N])) k++;
    count += k - i;
    if (k % N === start) break;
    i = k % N;
  }
  return pieces;
}

interface RegionDef {
  id: string;
  rule: 'nonzero' | 'evenodd';
  d: string;
  en: string;
  ar: string;
}

function writeIllustration(
  id: string,
  title: { en: string; ar: string },
  viewBox: [number, number],
  regions: RegionDef[],
  lineart: Array<{ d: string; rule?: 'evenodd' }>,
): void {
  const svg = [
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${viewBox[0]} ${viewBox[1]}" data-colorino-id="${id}" data-colorino-version="1">`,
    `  <title>${title.en}</title>`,
    '  <g id="regions">',
    ...regions.map((r) => `    <path id="${r.id}" fill-rule="${r.rule}" d="${r.d}"/>`),
    '  </g>',
    '  <g id="lineart">',
    ...lineart.map((l) => `    <path fill="${LINE}"${l.rule ? ` fill-rule="${l.rule}"` : ''} d="${l.d}"/>`),
    '  </g>',
    '</svg>',
    '',
  ].join('\n');
  const check = validateProfileSvg(svg);
  if (!check.issues.ok) {
    throw new Error(`${id} breaks the profile: ${JSON.stringify(check.issues.errors, null, 2)}`);
  }
  const ideas = colorIdeasFor(id, regions.map((r) => r.id));
  const manifest: Manifest = {
    illustration_id: id,
    version: 1,
    profile_version: 1,
    view_box: [0, 0, viewBox[0], viewBox[1]],
    svg_file: `${id}.svg`,
    svg_sha256: sha256Hex(svg),
    title,
    regions: regions.map((r) => ({ id: r.id, default_color: '#FFFFFF', suggested_color: ideas.suggested(r.id), label: { en: r.en, ar: r.ar } })),
    suggested_background: ideas.background,
    license: {
      owner: 'Colorino',
      terms: 'Original work created for Colorino. All rights reserved.',
      notes: 'Drawn from geometric primitives by tools/content-pipeline/scripts/generate-samples.ts.',
    },
  };
  const dir = path.join(CONTENT_DIR, id);
  mkdirSync(dir, { recursive: true });
  writeFileSync(path.join(dir, `${id}.svg`), svg);
  writeFileSync(path.join(dir, 'manifest.json'), `${JSON.stringify(manifest, null, 2)}\n`);
  const warnings = check.issues.warnings.map((w) => `${w.code}[${w.where}]`).join(', ');
  console.log(`${id}: ${regions.length} regions, ${lineart.length} line-art paths${warnings ? `; warnings: ${warnings}` : ''}`);
}

// ---------------------------------------------------------------------------
// dinosaur_001: a friendly long-necked dinosaur. Exercises a nonzero union
// (body + neck), a counter-wound hole (belly inside body), multi-subpath
// evenodd regions (eyes, spots, feet) and nesting by paint order.
// ---------------------------------------------------------------------------
const W = 8; // line width in SVG units
const body = { cx: 600, cy: 950, rx: 300, ry: 220 };
const neck = { cx: 800, cy: 680, rx: 70, ry: 200, rot: 35 };
const head = { cx: 930, cy: 520, rx: 170, ry: 125 };
const bellyHole = { cx: 620, cy: 1010, rx: 170, ry: 110 };
const belly = { cx: 620, cy: 1010, rx: 174, ry: 114 };
const tail = { cx: 280, cy: 1040, rx: 220, ry: 60, rot: 15 };
const legs = [
  { cx: 470, cy: 1230, rx: 65, ry: 100 },
  { cx: 730, cy: 1230, rx: 65, ry: 100 },
];
const neckShape: EllipseShape = neck;
const legShapes: EllipseShape[] = legs;
const spots = [
  { cx: 500, cy: 850, r: 34 },
  { cx: 585, cy: 860, r: 24 },
  { cx: 390, cy: 960, r: 30 },
];
const eyes = [
  { cx: 875, cy: 485, r: 42 },
  { cx: 995, cy: 485, r: 42 },
];

writeIllustration(
  'dinosaur_001',
  { en: 'Friendly Dinosaur', ar: 'الديناصور اللطيف' },
  [1200, 1600],
  [
    { id: 'tail', rule: 'nonzero', d: ellipse(tail.cx, tail.cy, tail.rx, tail.ry, tail.rot), en: 'Tail', ar: 'الذيل' },
    {
      id: 'body',
      rule: 'nonzero',
      d: [
        ellipse(body.cx, body.cy, body.rx, body.ry),
        ellipse(neck.cx, neck.cy, neck.rx, neck.ry, neck.rot),
        ellipse(bellyHole.cx, bellyHole.cy, bellyHole.rx, bellyHole.ry, 0, true),
      ].join(' '),
      en: 'Body',
      ar: 'الجسم',
    },
    { id: 'belly', rule: 'nonzero', d: ellipse(belly.cx, belly.cy, belly.rx, belly.ry), en: 'Belly', ar: 'البطن' },
    { id: 'spots', rule: 'evenodd', d: spots.map((s) => ellipse(s.cx, s.cy, s.r, s.r)).join(' '), en: 'Spots', ar: 'البقع' },
    { id: 'feet', rule: 'evenodd', d: legs.map((l) => ellipse(l.cx, l.cy, l.rx, l.ry)).join(' '), en: 'Feet', ar: 'الأقدام' },
    { id: 'head', rule: 'nonzero', d: ellipse(head.cx, head.cy, head.rx, head.ry), en: 'Head', ar: 'الرأس' },
    { id: 'eyes', rule: 'evenodd', d: eyes.map((e) => ellipse(e.cx, e.cy, e.r, e.r)).join(' '), en: 'Eyes', ar: 'العيون' },
  ],
  [
    ...visibleOutline(tail, W, [body]).map((d) => ({ d })),
    ...visibleOutline(body, W, [neckShape, ...legShapes]).map((d) => ({ d })),
    ...visibleOutline(neckShape, W, [body, head]).map((d) => ({ d })),
    { d: ring(belly.cx, belly.cy, belly.rx - 2, belly.ry - 2, 0, W) },
    ...spots.map((s) => ({ d: ring(s.cx, s.cy, s.r, s.r, 0, 6) })),
    ...legs.map((l) => ({ d: ring(l.cx, l.cy, l.rx, l.ry, 0, W) })),
    { d: ring(head.cx, head.cy, head.rx, head.ry, 0, W) },
    ...eyes.map((e) => ({ d: ring(e.cx, e.cy, e.r, e.r, 0, 6) })),
    ...eyes.map((e) => ({ d: ellipse(e.cx + 10, e.cy + 6, 15, 15) })), // pupils
    { d: ellipse(960, 585, 55, 6) }, // smile
    { d: ellipse(1060, 500, 7, 7) }, // nostril
    { d: rect(120, 1330, 1080, 1342) }, // ground line
  ],
);

// ---------------------------------------------------------------------------
// stress_001: edge cases for readers and hit-testers. Not child content.
// ---------------------------------------------------------------------------
writeIllustration(
  'stress_001',
  { en: 'Engine stress page', ar: 'صفحة اختبار المحرك' },
  [1000, 1000],
  [
    { id: 'tiny', rule: 'nonzero', d: ellipse(60, 60, 6, 6), en: 'Tiny dot', ar: 'نقطة صغيرة' },
    { id: 'thin', rule: 'nonzero', d: rect(20, 120, 980, 124), en: 'Thin strip', ar: 'شريط رفيع' },
    {
      id: 'donut_evenodd',
      rule: 'evenodd',
      d: `${ellipse(250, 350, 120, 120)} ${ellipse(250, 350, 60, 60)}`,
      en: 'Ring',
      ar: 'حلقة',
    },
    { id: 'donut_center', rule: 'nonzero', d: ellipse(250, 350, 55, 55), en: 'Ring centre', ar: 'مركز الحلقة' },
    {
      id: 'square_nonzero_hole',
      rule: 'nonzero',
      d: `${rect(500, 230, 800, 530)} ${rect(580, 310, 720, 450, true)}`,
      en: 'Square frame',
      ar: 'إطار مربع',
    },
    { id: 'nest_outer', rule: 'nonzero', d: rect(100, 550, 400, 850), en: 'Outer square', ar: 'المربع الخارجي' },
    { id: 'nest_middle', rule: 'nonzero', d: rect(150, 600, 350, 800), en: 'Middle square', ar: 'المربع الأوسط' },
    { id: 'nest_inner', rule: 'nonzero', d: rect(200, 650, 300, 750), en: 'Inner square', ar: 'المربع الداخلي' },
    { id: 'adjacent_left', rule: 'nonzero', d: rect(500, 600, 700, 850), en: 'Left block', ar: 'الكتلة اليسرى' },
    { id: 'adjacent_right', rule: 'nonzero', d: rect(700, 600, 900, 850), en: 'Right block', ar: 'الكتلة اليمنى' },
    {
      id: 'quad_leaf',
      rule: 'nonzero',
      d: 'M 500 900 Q 650 820 800 900 Q 650 980 500 900 Z',
      en: 'Leaf',
      ar: 'ورقة',
    },
  ],
  [{ d: `${rect(5, 5, 995, 995)} ${rect(10, 10, 990, 990)}`, rule: 'evenodd' }],
);
