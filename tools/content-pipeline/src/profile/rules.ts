/**
 * Numeric limits and vocabularies of the Colorino SVG Profile v1.
 * The normative text is spec/svg-profile-v1.md; keep the two in sync.
 */
export const PROFILE = {
  version: 1,
  maxDecimals: 3,
  maxRegions: 300,
  maxFileBytes: 1_048_576,
  maxPathPoints: 50_000,
  regionIdPattern: /^[a-z][a-z0-9_]{0,47}$/,
  /** The page background's target id (spec §8.1). Reserved: never a region id. */
  backgroundId: 'background',
  illustrationIdPattern: /^[a-z][a-z0-9_]{0,63}$/,
  colorPattern: /^#[0-9A-Fa-f]{6}$/,
  /** Flattening tolerance for curves, in SVG units. */
  flattenTolerance: 0.25,
  /** Reference phone canvas used for size warnings, in points. */
  referenceCanvas: { width: 360, height: 520 },
  /** Minimum comfortable tap target at the reference canvas, in points. */
  minTapTargetPt: 24,
  /** Average region width below which a region is reported as thin, in points. */
  minAverageWidthPt: 6,
  /** Geometry may exceed the viewBox by at most this many SVG units (rounding). */
  viewBoxEpsilon: 0.5,
  /** Subpaths with less absolute area than this (SVG units squared) are degenerate. */
  minSubpathArea: 1,
} as const;

export const ALLOWED_ELEMENTS = new Set(['svg', 'g', 'path', 'title', 'desc']);

export const ALLOWED_ATTRIBUTES: Record<string, Set<string>> = {
  svg: new Set(['xmlns', 'viewBox', 'width', 'height', 'version', 'data-colorino-id', 'data-colorino-version']),
  g: new Set(['id']),
  regionPath: new Set(['id', 'd', 'fill-rule']),
  lineartPath: new Set(['d', 'fill', 'fill-rule', 'id']),
  title: new Set([]),
  desc: new Set([]),
};

export const SVG_NAMESPACE = 'http://www.w3.org/2000/svg';
export const REGIONS_GROUP_ID = 'regions';
export const LINEART_GROUP_ID = 'lineart';
