import type { Point } from './types.js';

/**
 * The view transform from spec/svg-profile-v1.md ("Coordinates"):
 * screen = T(pan) · S(zoom) · F(fit) · svg.
 * All values are in canvas points except the viewBox, which is in SVG units.
 */
export interface ViewState {
  zoom: number;
  panX: number;
  panY: number;
}

export interface Canvas {
  width: number;
  height: number;
}

export interface ViewBox {
  width: number;
  height: number;
}

/** Affine matrix [a, b, c, d, tx, ty]: x' = a·x + c·y + tx, y' = b·x + d·y + ty. */
export type Matrix = [number, number, number, number, number, number];

export const ZOOM_MIN = 1;
export const ZOOM_MAX = 6;
/** Fraction of the artwork's on-screen width and height that must stay visible. */
export const MIN_VISIBLE_FRACTION = 0.25;
/** Tap tolerance for the nearest-edge fallback, in canvas points. */
export const TAP_TOLERANCE_PT = 12;

export function fit(canvas: Canvas, viewBox: ViewBox): { scale: number; offsetX: number; offsetY: number } {
  const scale = Math.min(canvas.width / viewBox.width, canvas.height / viewBox.height);
  return {
    scale,
    offsetX: (canvas.width - viewBox.width * scale) / 2,
    offsetY: (canvas.height - viewBox.height * scale) / 2,
  };
}

export function viewMatrix(canvas: Canvas, viewBox: ViewBox, view: ViewState): Matrix {
  const f = fit(canvas, viewBox);
  const k = view.zoom * f.scale;
  return [k, 0, 0, k, view.zoom * f.offsetX + view.panX, view.zoom * f.offsetY + view.panY];
}

export function apply(m: Matrix, p: Point): Point {
  return { x: m[0] * p.x + m[2] * p.y + m[4], y: m[1] * p.x + m[3] * p.y + m[5] };
}

export function invert(m: Matrix): Matrix {
  const [a, b, c, d, tx, ty] = m;
  const det = a * d - b * c;
  if (det === 0) throw new Error('Matrix is not invertible.');
  return [d / det, -b / det, -c / det, a / det, (c * ty - d * tx) / det, (b * tx - a * ty) / det];
}

export function screenToSvg(canvas: Canvas, viewBox: ViewBox, view: ViewState, p: Point): Point {
  return apply(invert(viewMatrix(canvas, viewBox, view)), p);
}

/** Converts the screen tap tolerance to SVG units for the current view. */
export function toleranceInSvgUnits(canvas: Canvas, viewBox: ViewBox, view: ViewState): number {
  return TAP_TOLERANCE_PT / (fit(canvas, viewBox).scale * view.zoom);
}

/** Clamps the pan so at least MIN_VISIBLE_FRACTION of the artwork stays on screen on each axis. */
export function clampPan(canvas: Canvas, viewBox: ViewBox, view: ViewState): ViewState {
  const f = fit(canvas, viewBox);
  const clampAxis = (pan: number, canvasSize: number, offset: number, size: number) => {
    const shown = view.zoom * size * f.scale;
    const base = view.zoom * offset;
    const min = MIN_VISIBLE_FRACTION * shown - shown - base;
    const max = canvasSize - MIN_VISIBLE_FRACTION * shown - base;
    return Math.min(max, Math.max(min, pan));
  };
  return {
    zoom: view.zoom,
    panX: clampAxis(view.panX, canvas.width, f.offsetX, viewBox.width),
    panY: clampAxis(view.panY, canvas.height, f.offsetY, viewBox.height),
  };
}

/**
 * Applies a pinch of factor `k` anchored at canvas point `anchor`: the SVG
 * point under the anchor stays under it. Zoom is clamped to [1, 6], then the
 * pan is clamped.
 */
export function pinch(canvas: Canvas, viewBox: ViewBox, view: ViewState, k: number, anchor: Point): ViewState {
  const zoom = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, view.zoom * k));
  const r = zoom / view.zoom;
  const next = {
    zoom,
    panX: anchor.x - r * (anchor.x - view.panX),
    panY: anchor.y - r * (anchor.y - view.panY),
  };
  return clampPan(canvas, viewBox, next);
}
