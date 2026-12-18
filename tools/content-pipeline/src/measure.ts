import { flattenSubpath } from './geometry/flatten.js';
import { bounds, rectContains, windingNumber } from './geometry/polygon.js';
import { fit } from './geometry/transform.js';
import type { FillRule, Point, Polygon, Rect } from './geometry/types.js';
import { PROFILE } from './profile/rules.js';
import type { ProfileDocument } from './profile/validate-svg.js';

/**
 * Finger-size report for one page: for every region, the largest circle a
 * finger can land in and still pick that region with the exact hit-test
 * (spec/svg-profile-v1.md §8): inside the region, not under a region painted
 * later, and not on line art. Sizes are diameters in points at the reference
 * phone canvas at zoom 1 (spec §6). This is guidance for choosing a book's
 * ages; it never blocks publishing.
 */

/**
 * A spot under this diameter (pt) needs a careful finger or zooming in.
 * Half the comfortable tap target of spec §6.
 */
export const SMALL_SPOT_PT = PROFILE.minTapTargetPt / 2;

/**
 * The youngest age a page suits, by how many of its regions have only a
 * small spot (under SMALL_SPOT_PT). One small detail (an eye) is fine for
 * the youngest children: a grown-up can zoom in. See README "Finger-size report".
 */
export const TOUCH_BANDS = [
  { maxSmallSpots: 1, minAge: 2 },
  { maxSmallSpots: 3, minAge: 4 },
  { maxSmallSpots: Infinity, minAge: 6 },
] as const;

export interface RegionTouchSpot {
  id: string;
  /** Largest tappable circle, diameter in pt at the reference canvas (0: fully covered). */
  diameterPt: number;
  /** Centre of that circle, in SVG units. */
  center: Point | null;
}

export interface PageTouchReport {
  regions: RegionTouchSpot[];
  smallest: RegionTouchSpot | null;
  /** Regions under the comfortable tap target (24 pt). */
  underTarget: number;
  /** Regions under SMALL_SPOT_PT (12 pt). */
  smallSpots: number;
  /** Zoom needed to bring the smallest region up to 24 pt; Infinity when it is fully covered. */
  zoomNeeded: number;
  /** Youngest age the page suits, from TOUCH_BANDS. */
  suggestedMinAge: number;
}

interface Shape {
  fillRule: FillRule;
  polygons: Polygon[];
  bounds: Rect;
  /** One rect per polygon, to skip far edges cheaply. */
  polygonBounds: Rect[];
}

function shape(fillRule: FillRule, polygons: Polygon[]): Shape {
  return { fillRule, polygons, bounds: bounds(polygons), polygonBounds: polygons.map((p) => bounds([p])) };
}

const intersects = (a: Rect, b: Rect) => a.minX <= b.maxX && b.minX <= a.maxX && a.minY <= b.maxY && b.minY <= a.maxY;

/**
 * Every edge of some shapes, bucketed in a uniform grid over `box`, for
 * nearest-edge queries from points inside the box. Edges wholly outside the
 * box are left out: they are never nearer than the region's own outline.
 */
class EdgeIndex {
  private readonly edges: number[] = [];
  private readonly cells: number[][];
  private readonly stamp: number[] = [];
  private query = 0;
  private readonly cw: number;
  private readonly ch: number;

  constructor(
    shapes: Shape[],
    private readonly box: Rect,
    private readonly n = 32,
  ) {
    this.cw = (box.maxX - box.minX) / n || 1;
    this.ch = (box.maxY - box.minY) / n || 1;
    this.cells = Array.from({ length: n * n }, () => []);
    for (const s of shapes) {
      for (const poly of s.polygons) {
        for (let i = 0; i < poly.length; i++) {
          const a = poly[i]!;
          const b = poly[(i + 1) % poly.length]!;
          const e = { minX: Math.min(a.x, b.x), minY: Math.min(a.y, b.y), maxX: Math.max(a.x, b.x), maxY: Math.max(a.y, b.y) };
          if (!intersects(e, box)) continue;
          const id = this.edges.length / 4;
          this.edges.push(a.x, a.y, b.x, b.y);
          this.stamp.push(0);
          const [x0, y0] = this.cell(e.minX, e.minY);
          const [x1, y1] = this.cell(e.maxX, e.maxY);
          for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) this.cells[y * n + x]!.push(id);
        }
      }
    }
  }

  private cell(x: number, y: number): [number, number] {
    const clamp = (v: number) => Math.min(this.n - 1, Math.max(0, Math.floor(v)));
    return [clamp((x - this.box.minX) / this.cw), clamp((y - this.box.minY) / this.ch)];
  }

  /** Distance from p (inside the box) to the nearest edge. */
  nearest(p: Point): number {
    this.query += 1;
    const [cx, cy] = this.cell(p.x, p.y);
    let best = Infinity;
    for (let k = 0; k < this.n; k++) {
      for (let x = cx - k; x <= cx + k; x++) {
        for (let y = cy - k; y <= cy + k; y++) {
          if (x < 0 || y < 0 || x >= this.n || y >= this.n) continue;
          if (Math.max(Math.abs(x - cx), Math.abs(y - cy)) !== k) continue;
          for (const id of this.cells[y * this.n + x]!) {
            if (this.stamp[id] === this.query) continue;
            this.stamp[id] = this.query;
            const e = this.edges;
            best = Math.min(best, segmentDistance(p, e[4 * id]!, e[4 * id + 1]!, e[4 * id + 2]!, e[4 * id + 3]!));
          }
        }
      }
      // Every edge not yet seen lies outside the (2k+1)-cell block around p.
      const left = p.x - (this.box.minX + (cx - k) * this.cw);
      const right = this.box.minX + (cx + k + 1) * this.cw - p.x;
      const top = p.y - (this.box.minY + (cy - k) * this.ch);
      const bottom = this.box.minY + (cy + k + 1) * this.ch - p.y;
      if (best <= Math.min(left, right, top, bottom)) break;
    }
    return best;
  }
}

function segmentDistance(p: Point, ax: number, ay: number, bx: number, by: number): number {
  const dx = bx - ax;
  const dy = by - ay;
  const len2 = dx * dx + dy * dy;
  const t = len2 === 0 ? 0 : Math.max(0, Math.min(1, ((p.x - ax) * dx + (p.y - ay) * dy) / len2));
  return Math.hypot(p.x - (ax + t * dx), p.y - (ay + t * dy));
}

/** containsPoint, skipping polygons whose box misses p (a closed polygon winds 0 outside its box). */
function inside(s: Shape, p: Point): boolean {
  if (!rectContains(s.bounds, p)) return false;
  let wn = 0;
  for (let i = 0; i < s.polygons.length; i++) {
    if (rectContains(s.polygonBounds[i]!, p)) wn += windingNumber([s.polygons[i]!], p);
  }
  return s.fillRule === 'nonzero' ? wn !== 0 : Math.abs(wn) % 2 === 1;
}

/**
 * The part of a shape that can matter inside `box`: a polygon whose box
 * misses it can neither contain a point there nor come closer to one than
 * the region's own outline (a tappable circle lies inside the region).
 */
function clip(s: Shape, box: Rect): Shape | null {
  const keep = s.polygons.map((_, i) => i).filter((i) => intersects(s.polygonBounds[i]!, box));
  if (keep.length === 0) return null;
  const polygons = keep.map((i) => s.polygons[i]!);
  return { fillRule: s.fillRule, polygons, bounds: bounds(polygons), polygonBounds: keep.map((i) => s.polygonBounds[i]!) };
}

/** The free radius at p for `own`, or 0 when p would not pick it. */
function freeRadius(own: Shape, covers: Shape[], edges: EdgeIndex, p: Point): number {
  if (!inside(own, p)) return 0;
  for (const c of covers) if (inside(c, p)) return 0;
  return edges.nearest(p);
}

/**
 * Largest free circle by grid search with refinement: a coarse grid over the
 * region, then finer grids around the best few points. Accurate to well
 * under a point at the reference canvas, which is all a size report needs.
 */
function largestCircle(own: Shape, covers: Shape[]): { radius: number; center: Point | null } {
  const b = own.bounds;
  const edges = new EdgeIndex([own, ...covers], b);
  const n = 24;
  let step = Math.max(b.maxX - b.minX, b.maxY - b.minY) / n;
  if (!(step > 0)) return { radius: 0, center: null };
  let candidates: { p: Point; r: number }[] = [];
  for (let i = 0; i <= n; i++) {
    for (let j = 0; j <= n; j++) {
      const p = { x: b.minX + ((i + 0.5) * (b.maxX - b.minX)) / (n + 1), y: b.minY + ((j + 0.5) * (b.maxY - b.minY)) / (n + 1) };
      const r = freeRadius(own, covers, edges, p);
      if (r > 0) candidates.push({ p, r });
    }
  }
  if (candidates.length === 0) {
    // A sliver the coarse grid missed: sample along its own outline, just inside.
    for (const poly of own.polygons) {
      for (let k = 0; k < poly.length; k++) {
        const a = poly[k]!;
        const c = poly[(k + 1) % poly.length]!;
        const mid = { x: (a.x + c.x) / 2, y: (a.y + c.y) / 2 };
        const nx = -(c.y - a.y);
        const ny = c.x - a.x;
        const len = Math.hypot(nx, ny) || 1;
        for (const sign of [1, -1]) {
          const p = { x: mid.x + (sign * nx * 0.05) / len, y: mid.y + (sign * ny * 0.05) / len };
          const r = freeRadius(own, covers, edges, p);
          if (r > 0) candidates.push({ p, r });
        }
      }
    }
    if (candidates.length === 0) return { radius: 0, center: null };
    step = Math.max(...candidates.map((c) => c.r)) * 2;
  }
  for (let round = 0; round < 7; round++) {
    candidates.sort((x, y) => y.r - x.r);
    candidates = candidates.slice(0, 6);
    const next = [...candidates];
    step /= 2;
    for (const { p } of candidates) {
      for (let i = -2; i <= 2; i++) {
        for (let j = -2; j <= 2; j++) {
          if (i === 0 && j === 0) continue;
          const q = { x: p.x + i * step, y: p.y + j * step };
          const r = freeRadius(own, covers, edges, q);
          if (r > 0) next.push({ p: q, r });
        }
      }
    }
    candidates = next;
  }
  candidates.sort((x, y) => y.r - x.r);
  const best = candidates[0]!;
  return { radius: best.r, center: best.p };
}

export function measureTouchSpots(doc: ProfileDocument): PageTouchReport {
  const scale = fit(PROFILE.referenceCanvas, doc.viewBox).scale;
  // Coarser than rendering: a tenth of a point at the reference canvas is plenty here.
  const tolerance = Math.max(PROFILE.flattenTolerance, 0.1 / scale);
  const flatten = (subpaths: ProfileDocument['regions'][number]['subpaths']) => subpaths.map((sp) => flattenSubpath(sp, tolerance));
  const regions = doc.regions.map((r) => shape(r.fillRule, flatten(r.subpaths)));
  const lineart = doc.lineart.map((l) => shape(l.fillRule, flatten(l.subpaths)));

  const spots: RegionTouchSpot[] = doc.regions.map((r, index) => {
    const own = regions[index]!;
    const covers = [...regions.slice(index + 1), ...lineart].flatMap((s) => clip(s, own.bounds) ?? []);
    const { radius, center } = largestCircle(own, covers);
    return { id: r.id, diameterPt: 2 * radius * scale, center };
  });

  const smallest = spots.reduce<RegionTouchSpot | null>((m, s) => (m === null || s.diameterPt < m.diameterPt ? s : m), null);
  const minDiameter = smallest?.diameterPt ?? Infinity;
  const smallSpots = spots.filter((s) => s.diameterPt < SMALL_SPOT_PT).length;
  const band = TOUCH_BANDS.find((b) => smallSpots <= b.maxSmallSpots)!;
  return {
    regions: spots,
    smallest,
    underTarget: spots.filter((s) => s.diameterPt < PROFILE.minTapTargetPt).length,
    smallSpots,
    zoomNeeded: minDiameter > 0 ? Math.max(1, PROFILE.minTapTargetPt / minDiameter) : Infinity,
    suggestedMinAge: band.minAge,
  };
}
