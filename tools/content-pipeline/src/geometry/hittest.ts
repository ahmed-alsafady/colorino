import { flattenSubpath } from './flatten.js';
import { boundaryDistance, bounds, containsPoint, rectContains } from './polygon.js';
import type { FillRule, Point, Polygon, Rect, Subpath } from './types.js';
import type { ViewBox } from './transform.js';
import { PROFILE } from '../profile/rules.js';

export interface HitRegion {
  id: string;
  fillRule: FillRule;
  polygons: Polygon[];
  bounds: Rect;
}

export function buildHitRegion(id: string, fillRule: FillRule, subpaths: Subpath[]): HitRegion {
  const polygons = subpaths.map((sp) => flattenSubpath(sp, PROFILE.flattenTolerance));
  return { id, fillRule, polygons, bounds: bounds(polygons) };
}

/**
 * Reference region picking, as specified in spec/svg-profile-v1.md
 * ("Region hit-testing"). `regions` are in file (paint) order.
 */
export function hitTestExact(regions: HitRegion[], p: Point): string | null {
  for (let i = regions.length - 1; i >= 0; i--) {
    const r = regions[i]!;
    if (!rectContains(r.bounds, p)) continue;
    if (containsPoint(r.polygons, r.fillRule, p)) return r.id;
  }
  return null;
}

/**
 * Exact hit first; if nothing contains the point, the region whose edge is
 * nearest, provided it is within `toleranceSvg` SVG units. Ties go to the
 * top-most region.
 */
export function hitTest(regions: HitRegion[], p: Point, toleranceSvg: number): string | null {
  const exact = hitTestExact(regions, p);
  if (exact !== null) return exact;
  let best: string | null = null;
  let bestDistance = Infinity;
  for (let i = regions.length - 1; i >= 0; i--) {
    const r = regions[i]!;
    // Cheap reject: the bounding box grown by the tolerance must contain p.
    const grown = {
      minX: r.bounds.minX - toleranceSvg,
      minY: r.bounds.minY - toleranceSvg,
      maxX: r.bounds.maxX + toleranceSvg,
      maxY: r.bounds.maxY + toleranceSvg,
    };
    if (!rectContains(grown, p)) continue;
    const d = boundaryDistance(r.polygons, p);
    if (d <= toleranceSvg && d < bestDistance) {
      best = r.id;
      bestDistance = d;
    }
  }
  return best;
}

/**
 * The full touch target (spec/svg-profile-v1.md §8 step 5): a region as
 * `hitTest` picks it; otherwise the page background when the point lies
 * inside the viewBox; otherwise null.
 */
export function pickTarget(regions: HitRegion[], p: Point, toleranceSvg: number, viewBox: ViewBox): string | null {
  const region = hitTest(regions, p, toleranceSvg);
  if (region !== null) return region;
  const inside = p.x >= 0 && p.y >= 0 && p.x <= viewBox.width && p.y <= viewBox.height;
  return inside ? PROFILE.backgroundId : null;
}
