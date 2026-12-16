export interface Point {
  x: number;
  y: number;
}

export type Segment =
  | { type: 'L'; to: Point }
  | { type: 'Q'; c: Point; to: Point }
  | { type: 'C'; c1: Point; c2: Point; to: Point };

export interface Subpath {
  start: Point;
  segments: Segment[];
  closed: boolean;
}

export type FillRule = 'nonzero' | 'evenodd';

export interface Rect {
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
}

/** A subpath flattened to a closed polygon (first point not repeated at the end). */
export type Polygon = Point[];
