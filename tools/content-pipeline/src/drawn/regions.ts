/**
 * Reference implementation of spec/drawn-pages-v1.md §4: turning a child's
 * pen lines into colorable regions. Both apps must produce the very same
 * region paths for the fixtures in spec/fixtures/drawn/.
 *
 * Everything after rasterizing is integer arithmetic on a grid of cells, so
 * the result does not depend on floating-point details of a platform.
 */

export type XY = [number, number];

/** One pen line, in SVG units of the drawing's fixed viewBox. */
export interface PenLine {
  width: number;
  points: XY[];
}

export interface DrawnParams {
  /** Cell size in SVG units. */
  cell: number;
  /** Extra closing radius around every line, in SVG units (closes small gaps). */
  gap: number;
  /** Enclosed areas with fewer cells than this are too small to color. */
  minCells: number;
  /** At most this many regions (the profile's limit). */
  maxRegions: number;
}

/** The drawing page's fixed viewBox (spec §2). */
export const DRAWN_VIEW_BOX: XY = [1200, 1600];

export const DRAWN_PARAMS: DrawnParams = { cell: 4, gap: 16, minCells: 150, maxRegions: 300 };

/** Coordinate pairs allowed in all region paths before the grid is made coarser (spec §4.5). */
export const MAX_REGION_POINTS = 30000;

/** Cell sizes tried in order (spec §4.5). */
export const CELL_SIZES = [4, 8, 16];

export interface LabelGrid {
  cols: number;
  rows: number;
  /** Per cell, row-major: 0 = outside (page background), k >= 1 = region k. */
  labels: Int32Array;
  regionCount: number;
}

/** Cells within `width / 2 + gap` of any line segment (spec §4.1). */
export function blockedCells(lines: PenLine[], viewBox: XY, p: DrawnParams): { cols: number; rows: number; blocked: Uint8Array } {
  const c = p.cell;
  const cols = Math.ceil(viewBox[0] / c);
  const rows = Math.ceil(viewBox[1] / c);
  const blocked = new Uint8Array(cols * rows);
  for (const line of lines) {
    const r = line.width / 2 + p.gap;
    const r2 = r * r;
    const pts = line.points;
    if (pts.length === 0) continue;
    const segs: Array<[XY, XY]> = pts.length === 1 ? [[pts[0]!, pts[0]!]] : pts.slice(1).map((b, k) => [pts[k]!, b]);
    for (const [a, b] of segs) {
      const i0 = clamp(Math.floor((Math.min(a[0], b[0]) - r) / c), 0, cols - 1);
      const i1 = clamp(Math.floor((Math.max(a[0], b[0]) + r) / c), 0, cols - 1);
      const j0 = clamp(Math.floor((Math.min(a[1], b[1]) - r) / c), 0, rows - 1);
      const j1 = clamp(Math.floor((Math.max(a[1], b[1]) + r) / c), 0, rows - 1);
      const dx = b[0] - a[0];
      const dy = b[1] - a[1];
      const len2 = dx * dx + dy * dy;
      for (let j = j0; j <= j1; j++) {
        const py = (j + 0.5) * c;
        for (let i = i0; i <= i1; i++) {
          const k = j * cols + i;
          if (blocked[k]) continue;
          const px = (i + 0.5) * c;
          if (distance2(px, py, a, dx, dy, len2) <= r2) blocked[k] = 1;
        }
      }
    }
  }
  return { cols, rows, blocked };
}

/** Squared distance from (px, py) to the segment from a by (dx, dy), in the spec's exact order of operations. */
export function distance2(px: number, py: number, a: XY, dx: number, dy: number, len2: number): number {
  let t = 0;
  if (len2 > 0) {
    t = ((px - a[0]) * dx + (py - a[1]) * dy) / len2;
    if (t < 0) t = 0;
    else if (t > 1) t = 1;
  }
  const ex = px - (a[0] + t * dx);
  const ey = py - (a[1] + t * dy);
  return ex * ex + ey * ey;
}

function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : v > hi ? hi : v;
}

/** Labels every cell (spec §4.2–4.3). */
export function labelCells(lines: PenLine[], viewBox: XY = DRAWN_VIEW_BOX, p: DrawnParams = DRAWN_PARAMS): LabelGrid {
  const { cols, rows, blocked } = blockedCells(lines, viewBox, p);
  const n = cols * rows;
  const labels = new Int32Array(n).fill(-1);
  const seen = new Uint8Array(n);
  let regionCount = 0;
  const stack: number[] = [];
  const members: number[] = [];
  // §4.2: enclosed areas, found in row-major order of their first cell.
  for (let start = 0; start < n; start++) {
    if (blocked[start] || seen[start]) continue;
    members.length = 0;
    let border = false;
    stack.push(start);
    seen[start] = 1;
    while (stack.length > 0) {
      const k = stack.pop()!;
      members.push(k);
      const i = k % cols;
      const j = (k - i) / cols;
      if (i === 0 || j === 0 || i === cols - 1 || j === rows - 1) border = true;
      for (const m of neighbours(i, j, cols, rows)) {
        if (!blocked[m] && !seen[m]) {
          seen[m] = 1;
          stack.push(m);
        }
      }
    }
    let label = -1;
    if (border) label = 0;
    else if (members.length >= p.minCells && regionCount < p.maxRegions) label = ++regionCount;
    if (label >= 0) for (const m of members) labels[m] = label;
  }
  // §4.3: every other cell joins the nearest labelled area (breadth first).
  const queue = new Int32Array(n);
  let head = 0;
  let tail = 0;
  for (let k = 0; k < n; k++) if (labels[k]! >= 0) queue[tail++] = k;
  while (head < tail) {
    const k = queue[head++]!;
    const i = k % cols;
    const j = (k - i) / cols;
    for (const m of neighbours(i, j, cols, rows)) {
      if (labels[m] === -1) {
        labels[m] = labels[k]!;
        queue[tail++] = m;
      }
    }
  }
  return { cols, rows, labels, regionCount };
}

/** Left, right, up, down: the order is part of the spec (§4.3). */
function neighbours(i: number, j: number, cols: number, rows: number): number[] {
  const out: number[] = [];
  if (i > 0) out.push(j * cols + i - 1);
  if (i < cols - 1) out.push(j * cols + i + 1);
  if (j > 0) out.push((j - 1) * cols + i);
  if (j < rows - 1) out.push((j + 1) * cols + i);
  return out;
}

/** Directions: 0 east (+x), 1 south (+y), 2 west, 3 north. */
const DX = [1, 0, -1, 0];
const DY = [0, 1, 0, -1];

interface Edge {
  x: number;
  y: number;
  dir: number;
  used: boolean;
}

/**
 * The outline of one label's cells as closed loops of grid corners (spec
 * §4.4): the region is always on the right, so outer loops run clockwise on
 * screen and holes counter-clockwise.
 */
export function labelLoops(grid: LabelGrid, label: number): XY[][] {
  const { cols, rows, labels } = grid;
  const at = (i: number, j: number): boolean => i >= 0 && j >= 0 && i < cols && j < rows && labels[j * cols + i] === label;
  const edges: Edge[] = [];
  for (let j = 0; j < rows; j++) {
    for (let i = 0; i < cols; i++) {
      if (labels[j * cols + i] !== label) continue;
      if (!at(i, j - 1)) edges.push({ x: i, y: j, dir: 0, used: false });
      if (!at(i + 1, j)) edges.push({ x: i + 1, y: j, dir: 1, used: false });
      if (!at(i, j + 1)) edges.push({ x: i + 1, y: j + 1, dir: 2, used: false });
      if (!at(i - 1, j)) edges.push({ x: i, y: j + 1, dir: 3, used: false });
    }
  }
  // Start order: by y, then x, then direction.
  edges.sort((a, b) => a.y - b.y || a.x - b.x || a.dir - b.dir);
  const key = (x: number, y: number): number => y * (cols + 1) + x;
  const outgoing = new Map<number, Edge[]>();
  for (const e of edges) {
    const k = key(e.x, e.y);
    const list = outgoing.get(k);
    if (list) list.push(e);
    else outgoing.set(k, [e]);
  }
  const loops: XY[][] = [];
  for (const first of edges) {
    if (first.used) continue;
    first.used = true;
    const corners: XY[] = [[first.x, first.y]];
    let x = first.x + DX[first.dir]!;
    let y = first.y + DY[first.dir]!;
    let dir = first.dir;
    for (;;) {
      const candidates = (outgoing.get(key(x, y)) ?? []).filter((e) => !e.used);
      const atStart = x === first.x && y === first.y;
      let next: Edge | undefined;
      let closes = false;
      for (const turn of [1, 0, 3]) {
        const want = (dir + turn) % 4;
        if (atStart && first.dir === want) {
          closes = true;
          break;
        }
        next = candidates.find((e) => e.dir === want);
        if (next) break;
      }
      if (closes || !next) break;
      next.used = true;
      if (next.dir !== dir) corners.push([x, y]);
      dir = next.dir;
      x += DX[dir]!;
      y += DY[dir]!;
    }
    loops.push(corners);
  }
  return loops;
}

export interface DrawnRegion {
  id: string;
  /** Profile path data (spec/svg-profile-v1.md §3), fill-rule nonzero. */
  d: string;
  /** Coordinate pairs in `d`. */
  points: number;
}

export function regionId(k: number): string {
  return `shape_${String(k).padStart(2, '0')}`;
}

/** Region paths for a labelled grid (spec §4.4). */
export function regionPaths(grid: LabelGrid, cell: number): DrawnRegion[] {
  const out: DrawnRegion[] = [];
  for (let k = 1; k <= grid.regionCount; k++) {
    const loops = labelLoops(grid, k);
    const parts: string[] = [];
    let points = 0;
    for (const loop of loops) {
      parts.push(`M ${loop[0]![0] * cell} ${loop[0]![1] * cell}`);
      for (const [x, y] of loop.slice(1)) parts.push(`L ${x * cell} ${y * cell}`);
      parts.push('Z');
      points += loop.length;
    }
    out.push({ id: regionId(k), d: parts.join(' '), points });
  }
  return out;
}

/** The whole of §4: regions for a drawing, trying coarser cells while the paths are too big. */
export function drawnRegions(
  lines: PenLine[],
  viewBox: XY = DRAWN_VIEW_BOX,
  gap: number = DRAWN_PARAMS.gap,
): { cell: number; regions: DrawnRegion[] } {
  let result: { cell: number; regions: DrawnRegion[] } = { cell: CELL_SIZES[0]!, regions: [] };
  for (const cell of CELL_SIZES) {
    const grid = labelCells(lines, viewBox, { ...DRAWN_PARAMS, gap, cell, minCells: Math.ceil((DRAWN_PARAMS.minCells * 16) / (cell * cell)) });
    result = { cell, regions: regionPaths(grid, cell) };
    if (result.regions.reduce((s, r) => s + r.points, 0) <= MAX_REGION_POINTS) break;
  }
  return result;
}
