/**
 * A tiny drawing kit for the starter pages: shapes are dense polygons, regions
 * are unions of shapes in paint order, and line art is built automatically as
 * filled outlines of the parts of each shape boundary that stay visible
 * (spec/svg-profile-v1.md §5: line art is filled shapes only).
 *
 * Everything is original geometry. The output is plain Colorino SVG Profile
 * v1, so the files in content/ are the real masters; these scripts document
 * how they were drawn and let us redraw them exactly.
 */
import { colorIdeasFor } from './color-ideas.js';
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { CONTENT_DIR } from '../../src/paths.js';
import { sha256Hex, type Manifest } from '../../src/manifest/validate-manifest.js';
import { validateProfileSvg } from '../../src/profile/validate-svg.js';

export type Pt = [number, number];
/** A closed polygon. Region shapes are clockwise on screen (y down). */
export type Poly = Pt[];

export const LINE_COLOR = '#3E3654';
/** Sample spacing along every boundary, in SVG units. */
const STEP = 6;

// ---------------------------------------------------------------------------
// Basic geometry
// ---------------------------------------------------------------------------

export function signedArea(p: Poly): number {
  let a = 0;
  for (let i = 0; i < p.length; i++) {
    const [x1, y1] = p[i]!;
    const [x2, y2] = p[(i + 1) % p.length]!;
    a += x1 * y2 - x2 * y1;
  }
  return a / 2;
}

/** Clockwise on screen (positive area with y pointing down). */
export const cw = (p: Poly): Poly => (signedArea(p) < 0 ? [...p].reverse() : p);
export const ccw = (p: Poly): Poly => (signedArea(p) > 0 ? [...p].reverse() : p);

export function inside(p: Poly, [x, y]: Pt): boolean {
  let c = false;
  for (let i = 0, j = p.length - 1; i < p.length; j = i++) {
    const [xi, yi] = p[i]!;
    const [xj, yj] = p[j]!;
    if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) c = !c;
  }
  return c;
}

/** Resamples a closed polygon to points about STEP apart. */
export function resample(p: Poly, step = STEP): Poly {
  const out: Poly = [];
  for (let i = 0; i < p.length; i++) {
    const a = p[i]!;
    const b = p[(i + 1) % p.length]!;
    const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const n = Math.max(1, Math.round(len / step));
    for (let k = 0; k < n; k++) out.push([a[0] + ((b[0] - a[0]) * k) / n, a[1] + ((b[1] - a[1]) * k) / n]);
  }
  return out;
}

export function translate(p: Poly, dx: number, dy: number): Poly {
  return p.map(([x, y]) => [x + dx, y + dy]);
}

export function rotate(p: Poly, deg: number, [cx, cy]: Pt): Poly {
  const t = (deg * Math.PI) / 180;
  return p.map(([x, y]) => [cx + (x - cx) * Math.cos(t) - (y - cy) * Math.sin(t), cy + (x - cx) * Math.sin(t) + (y - cy) * Math.cos(t)]);
}

/** Mirror across the vertical line x = axis (keeps clockwise order). */
export function mirrorX(p: Poly, axis = 600): Poly {
  return cw(p.map(([x, y]) => [2 * axis - x, y]));
}

// ---------------------------------------------------------------------------
// Shapes (all returned clockwise and densely sampled)
// ---------------------------------------------------------------------------

export function ellipse(cx: number, cy: number, rx: number, ry: number, rotDeg = 0): Poly {
  const n = Math.max(24, Math.round((2 * Math.PI * Math.max(rx, ry)) / STEP));
  const t = (rotDeg * Math.PI) / 180;
  const p: Poly = [];
  for (let i = 0; i < n; i++) {
    const a = (2 * Math.PI * i) / n;
    const x = rx * Math.cos(a);
    const y = ry * Math.sin(a);
    p.push([cx + x * Math.cos(t) - y * Math.sin(t), cy + x * Math.sin(t) + y * Math.cos(t)]);
  }
  return cw(p);
}

export const circle = (cx: number, cy: number, r: number): Poly => ellipse(cx, cy, r, r);

/** A polygon with every corner rounded by a quadratic curve of `radius`. */
export function rounded(corners: Pt[], radius: number): Poly {
  const out: Poly = [];
  const n = corners.length;
  for (let i = 0; i < n; i++) {
    const prev = corners[(i - 1 + n) % n]!;
    const c = corners[i]!;
    const next = corners[(i + 1) % n]!;
    const d1 = Math.hypot(prev[0] - c[0], prev[1] - c[1]);
    const d2 = Math.hypot(next[0] - c[0], next[1] - c[1]);
    const r = Math.min(radius, d1 / 2.2, d2 / 2.2);
    const a: Pt = [c[0] + ((prev[0] - c[0]) * r) / d1, c[1] + ((prev[1] - c[1]) * r) / d1];
    const b: Pt = [c[0] + ((next[0] - c[0]) * r) / d2, c[1] + ((next[1] - c[1]) * r) / d2];
    const k = Math.max(4, Math.round(r / 3));
    for (let j = 0; j <= k; j++) {
      const t = j / k;
      out.push([
        (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t ** 2 * b[0],
        (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t ** 2 * b[1],
      ]);
    }
  }
  return cw(resample(out));
}

export function roundRect(x0: number, y0: number, x1: number, y1: number, r: number): Poly {
  return rounded([[x0, y0], [x1, y0], [x1, y1], [x0, y1]], r);
}

export function star(cx: number, cy: number, outer: number, innerR: number, points: number, radius: number, rotDeg = -90): Poly {
  const c: Pt[] = [];
  for (let i = 0; i < points * 2; i++) {
    const a = ((rotDeg + (180 / points) * i) * Math.PI) / 180;
    const r = i % 2 === 0 ? outer : innerR;
    c.push([cx + r * Math.cos(a), cy + r * Math.sin(a)]);
  }
  return rounded(c, radius);
}

/** A smooth closed curve through `points` (Catmull–Rom). */
export function blob(points: Pt[]): Poly {
  const out: Poly = [];
  const n = points.length;
  for (let i = 0; i < n; i++) {
    const p0 = points[(i - 1 + n) % n]!;
    const p1 = points[i]!;
    const p2 = points[(i + 1) % n]!;
    const p3 = points[(i + 2) % n]!;
    const len = Math.hypot(p2[0] - p1[0], p2[1] - p1[1]);
    const k = Math.max(4, Math.round(len / STEP));
    for (let j = 0; j < k; j++) {
      const t = j / k;
      const t2 = t * t;
      const t3 = t2 * t;
      const f = (a: number, b: number, c: number, d: number) =>
        0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
      out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
    }
  }
  return cw(out);
}

/** A smooth open curve through `points` (Catmull–Rom, ends repeated). */
export function curve(points: Pt[]): Pt[] {
  const out: Pt[] = [];
  const n = points.length;
  for (let i = 0; i < n - 1; i++) {
    const p0 = points[Math.max(0, i - 1)]!;
    const p1 = points[i]!;
    const p2 = points[i + 1]!;
    const p3 = points[Math.min(n - 1, i + 2)]!;
    const len = Math.hypot(p2[0] - p1[0], p2[1] - p1[1]);
    const k = Math.max(2, Math.round(len / STEP));
    for (let j = 0; j < k; j++) {
      const t = j / k;
      const t2 = t * t;
      const t3 = t2 * t;
      const f = (a: number, b: number, c: number, d: number) =>
        0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
      out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
    }
  }
  out.push(points[n - 1]!);
  return out;
}

/** An arc of a circle as an open polyline, angles in degrees (0 = right, 90 = down). */
export function arc(cx: number, cy: number, r: number, fromDeg: number, toDeg: number): Pt[] {
  const n = Math.max(3, Math.round((Math.abs(toDeg - fromDeg) * Math.PI * r) / 180 / STEP));
  return Array.from({ length: n + 1 }, (_, i) => {
    const a = ((fromDeg + ((toDeg - fromDeg) * i) / n) * Math.PI) / 180;
    return [cx + r * Math.cos(a), cy + r * Math.sin(a)] as Pt;
  });
}

/** A ring sector (rainbow band): between radii r0 < r1, from angle a to b in degrees. */
export function band(cx: number, cy: number, r0: number, r1: number, fromDeg: number, toDeg: number): Poly {
  return cw([...arc(cx, cy, r1, fromDeg, toDeg), ...arc(cx, cy, r0, toDeg, fromDeg)]);
}

/** A thick open line as a closed shape: offset sides plus round caps. */
export function tube(points: Pt[], width: number, caps: 'round' | 'butt' = 'round'): Poly {
  const pts = dedupe(points);
  const h = width / 2;
  const normals = openNormals(pts);
  const left = pts.map((p, i) => offset(p, normals[i]!, h));
  const right = pts.map((p, i) => offset(p, normals[i]!, -h));
  const out: Poly = [...left];
  if (caps === 'round') out.push(...cap(pts[pts.length - 1]!, normals[pts.length - 1]!, h));
  out.push(...right.reverse());
  if (caps === 'round') out.push(...cap(pts[0]!, [-normals[0]![0], -normals[0]![1]], h));
  return cw(out);
}

/** Keeps the part of a convex-ish polygon on one side of a line (Sutherland–Hodgman). */
export function clipHalfPlane(p: Poly, keep: (q: Pt) => number): Poly {
  const out: Poly = [];
  for (let i = 0; i < p.length; i++) {
    const a = p[i]!;
    const b = p[(i + 1) % p.length]!;
    const fa = keep(a);
    const fb = keep(b);
    if (fa >= 0) out.push(a);
    if (fa >= 0 !== fb >= 0) {
      const t = fa / (fa - fb);
      out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
    }
  }
  return cw(resample(out));
}

// ---------------------------------------------------------------------------
// Outlines
// ---------------------------------------------------------------------------

function dedupe(points: Pt[]): Pt[] {
  return points.filter((p, i) => i === 0 || Math.hypot(p[0] - points[i - 1]![0], p[1] - points[i - 1]![1]) > 0.01);
}

function unit(x: number, y: number): Pt {
  const l = Math.hypot(x, y) || 1;
  return [x / l, y / l];
}

/** Left-hand normals of an open polyline (outward for clockwise boundaries). */
function openNormals(pts: Pt[]): Pt[] {
  return pts.map((p, i) => {
    const a = pts[Math.max(0, i - 1)]!;
    const b = pts[Math.min(pts.length - 1, i + 1)]!;
    const [dx, dy] = unit(b[0] - a[0], b[1] - a[1]);
    return [dy, -dx];
  });
}

function closedNormals(pts: Pt[]): Array<{ n: Pt; miter: number }> {
  const n = pts.length;
  return pts.map((p, i) => {
    const a = pts[(i - 1 + n) % n]!;
    const b = pts[(i + 1) % n]!;
    const [d1x, d1y] = unit(p[0] - a[0], p[1] - a[1]);
    const [d2x, d2y] = unit(b[0] - p[0], b[1] - p[1]);
    const n1: Pt = [d1y, -d1x];
    const n2: Pt = [d2y, -d2x];
    const m = unit(n1[0] + n2[0], n1[1] + n2[1]);
    const cos = m[0] * n2[0] + m[1] * n2[1];
    return { n: m, miter: 1 / Math.max(0.6, cos) };
  });
}

function offset(p: Pt, n: Pt, d: number): Pt {
  return [p[0] + n[0] * d, p[1] + n[1] * d];
}

/** A half circle from the left side to the right side around an end point. */
function cap(p: Pt, n: Pt, h: number): Pt[] {
  const a0 = Math.atan2(n[1], n[0]);
  const k = Math.max(6, Math.round((Math.PI * h) / 4));
  const out: Pt[] = [];
  for (let i = 1; i < k; i++) {
    const a = a0 + (Math.PI * i) / k;
    out.push([p[0] + h * Math.cos(a), p[1] + h * Math.sin(a)]);
  }
  return out;
}

/** A closed outline band around a whole loop: outer clockwise, inner counter-clockwise. */
function ringPath(loop: Poly, width: number): string {
  const ns = closedNormals(loop);
  const outer = loop.map((p, i) => offset(p, ns[i]!.n, (width / 2) * ns[i]!.miter));
  const inner = loop.map((p, i) => offset(p, ns[i]!.n, (-width / 2) * ns[i]!.miter));
  return `${polyPath(cw(outer))} ${polyPath(ccw(inner))}`;
}

/**
 * The visible runs of a closed boundary: points not hidden by any occluder,
 * with each transition found by bisection so a run ends exactly on the
 * occluder's edge (where that occluder's own outline covers the end).
 */
function visibleRuns(loop: Poly, hidden: (p: Pt) => boolean): Pt[][] | 'all' {
  const n = loop.length;
  const flags = loop.map(hidden);
  if (flags.every((f) => !f)) return 'all';
  if (flags.every((f) => f)) return [];
  const edge = (a: Pt, b: Pt): Pt => {
    // a and b differ in visibility; find the switch point.
    let lo = a;
    let hi = b;
    const hLo = hidden(a);
    for (let i = 0; i < 30; i++) {
      const mid: Pt = [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2];
      if (hidden(mid) === hLo) lo = mid;
      else hi = mid;
    }
    return [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2];
  };
  const start = flags.findIndex((f, i) => f && !flags[(i + 1) % n]);
  const runs: Pt[][] = [];
  let run: Pt[] | null = null;
  for (let k = 1; k <= n; k++) {
    const i = (start + k) % n;
    const prev = (start + k - 1) % n;
    if (!flags[i] && flags[prev]) run = [edge(loop[prev]!, loop[i]!), loop[i]!];
    else if (!flags[i] && run) run.push(loop[i]!);
    else if (flags[i] && !flags[prev] && run) {
      run.push(edge(loop[prev]!, loop[i]!));
      runs.push(run);
      run = null;
    }
  }
  return runs.filter((r) => r.length >= 2 && runLength(r) > 2);
}

function runLength(r: Pt[]): number {
  let l = 0;
  for (let i = 1; i < r.length; i++) l += Math.hypot(r[i]![0] - r[i - 1]![0], r[i]![1] - r[i - 1]![1]);
  return l;
}

function runPath(run: Pt[], width: number): string {
  return polyPath(tube(run, width, 'butt'));
}

// ---------------------------------------------------------------------------
// Pages
// ---------------------------------------------------------------------------

export interface Region {
  id: string;
  en: string;
  ar: string;
  /** Unioned shapes, clockwise. */
  shapes: Poly[];
  /** Holes cut out of the union, any winding (written counter-clockwise). */
  holes?: Poly[];
  /** Leave this region's boundary without an outline (rare). */
  noOutline?: boolean;
}

export interface Page {
  id: string;
  title: { en: string; ar: string };
  /** Regions in paint order, bottom-most first. */
  regions: Region[];
  /** Extra line art drawn on top: open lines (mouths, whiskers) and dots. */
  lines?: Array<{ points: Pt[]; width?: number }>;
  dots?: Poly[];
  lineWidth?: number;
}

export const VIEW_BOX: [number, number] = [1200, 1600];

function num(v: number): string {
  const r = Math.round(v * 10) / 10;
  return Object.is(r, -0) ? '0' : String(r);
}

function polyPath(shape: Poly): string {
  const p = clampToViewBox(shape);
  return `M ${num(p[0]![0])} ${num(p[0]![1])} ${p
    .slice(1)
    .map(([x, y]) => `L ${num(x)} ${num(y)}`)
    .join(' ')} Z`;
}

/** True for a point outside the page, where an outline would be clamped flat. */
function offPage([x, y]: Pt): boolean {
  return x <= 0 || y <= 0 || x >= VIEW_BOX[0] || y >= VIEW_BOX[1];
}

function clampToViewBox(p: Poly): Poly {
  return p.map(([x, y]) => [Math.min(VIEW_BOX[0], Math.max(0, x)), Math.min(VIEW_BOX[1], Math.max(0, y))]);
}

/** Builds the SVG and manifest of one page and writes them to `<root>/<id>/` (default content/illustrations). */
export function writePage(page: Page, notes: string, root = CONTENT_DIR): { regions: number; lineArt: number; bytes: number } {
  const W = page.lineWidth ?? 14;
  const lineart: string[] = [];
  const regions = page.regions;
  regions.forEach((region, ri) => {
    if (region.noOutline) return;
    const later = regions.slice(ri + 1).flatMap((r) => r.shapes);
    const boundaries: Array<{ loop: Poly; others: Poly[] }> = [
      ...region.shapes.map((s, si) => ({ loop: s, others: region.shapes.filter((_, j) => j !== si) })),
      ...(region.holes ?? []).map((h) => ({ loop: cw(h), others: [] })),
    ];
    for (const { loop, others } of boundaries) {
      const occluders = [...later, ...others];
      const runs = visibleRuns(loop, (p) => occluders.some((o) => inside(o, p)));
      if (runs === 'all') lineart.push(ringPath(loop, W));
      else for (const run of runs) if (!run.every(offPage)) lineart.push(runPath(run, W));
    }
  });
  for (const line of page.lines ?? []) lineart.push(polyPath(tube(line.points, line.width ?? W)));
  for (const dot of page.dots ?? []) lineart.push(polyPath(dot));

  const regionPaths = regions.map((r) => {
    const d = [...r.shapes.map((s) => polyPath(cw(s))), ...(r.holes ?? []).map((h) => polyPath(ccw(h)))].join(' ');
    return `    <path id="${r.id}" fill-rule="nonzero" d="${d}"/>`;
  });
  const svg = [
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${VIEW_BOX[0]} ${VIEW_BOX[1]}" data-colorino-id="${page.id}" data-colorino-version="1">`,
    `  <title>${page.title.en}</title>`,
    '  <g id="regions">',
    ...regionPaths,
    '  </g>',
    '  <g id="lineart">',
    ...lineart.map((d) => `    <path fill="${LINE_COLOR}" d="${d}"/>`),
    '  </g>',
    '</svg>',
    '',
  ].join('\n');
  const check = validateProfileSvg(svg);
  if (!check.issues.ok) {
    throw new Error(`${page.id} breaks the profile: ${JSON.stringify(check.issues.errors.slice(0, 5), null, 2)}`);
  }
  const ideas = colorIdeasFor(page.id, regions.map((r) => r.id));
  const manifest: Manifest = {
    illustration_id: page.id,
    version: 1,
    profile_version: 1,
    view_box: [0, 0, VIEW_BOX[0], VIEW_BOX[1]],
    svg_file: `${page.id}.svg`,
    svg_sha256: sha256Hex(svg),
    title: page.title,
    regions: regions.map((r) => ({ id: r.id, default_color: '#FFFFFF', suggested_color: ideas.suggested(r.id), label: { en: r.en, ar: r.ar } })),
    suggested_background: ideas.background,
    license: {
      owner: 'Colorino',
      terms: 'Original work created for Colorino. All rights reserved.',
      notes,
    },
  };
  const dir = path.join(root, page.id);
  mkdirSync(dir, { recursive: true });
  writeFileSync(path.join(dir, `${page.id}.svg`), svg);
  writeFileSync(path.join(dir, 'manifest.json'), `${JSON.stringify(manifest, null, 2)}\n`);
  const warnings = check.issues.warnings.map((w) => `${w.code}[${w.where}]`).join(', ');
  console.log(`${page.id}: ${regions.length} regions, ${lineart.length} line-art paths, ${svg.length} bytes${warnings ? `; warnings: ${warnings}` : ''}`);
  return { regions: regions.length, lineArt: lineart.length, bytes: svg.length };
}
