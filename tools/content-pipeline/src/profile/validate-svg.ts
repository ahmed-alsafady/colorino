import { IssueList } from '../issues.js';
import { parseXml, XmlSecurityError, type XmlElement } from '../xml/xml-tree.js';
import { parseProfilePathData } from './path-data.js';
import {
  ALLOWED_ATTRIBUTES,
  ALLOWED_ELEMENTS,
  LINEART_GROUP_ID,
  PROFILE,
  REGIONS_GROUP_ID,
  SVG_NAMESPACE,
} from './rules.js';
import { flattenSubpath } from '../geometry/flatten.js';
import { bounds, perimeter, signedArea } from '../geometry/polygon.js';
import type { FillRule, Subpath } from '../geometry/types.js';

export interface ProfileRegion {
  id: string;
  fillRule: FillRule;
  d: string;
  subpaths: Subpath[];
}

export interface ProfileLineArt {
  fill: string;
  fillRule: FillRule;
  d: string;
  subpaths: Subpath[];
}

export interface ProfileDocument {
  illustrationId: string;
  version: number;
  viewBox: { width: number; height: number };
  regions: ProfileRegion[];
  lineart: ProfileLineArt[];
}

export interface SvgValidationResult {
  issues: IssueList;
  /** Present when the structure was readable enough to extract regions. */
  document?: ProfileDocument;
}

const isDescriptive = (e: XmlElement) => e.name === 'title' || e.name === 'desc';

function checkElementsAndAttributes(el: XmlElement, issues: IssueList, context: 'root' | 'regions' | 'lineart' | 'other'): void {
  if (!ALLOWED_ELEMENTS.has(el.name)) {
    issues.error('svg.element_not_allowed', `Element <${el.name}> is not allowed by the profile.`, `line ${el.line}`);
    return;
  }
  const allowedKey = el.name === 'path' ? (context === 'lineart' ? 'lineartPath' : 'regionPath') : el.name;
  const allowed = ALLOWED_ATTRIBUTES[allowedKey] ?? new Set<string>();
  for (const name of Object.keys(el.attributes)) {
    if (allowed.has(name)) continue;
    const where = el.attributes.id ?? `line ${el.line}`;
    if (name === 'transform') issues.error('svg.transform_not_allowed', 'transform attributes are not allowed; flatten transforms into path data.', where);
    else if (name === 'style' || name === 'class') issues.error('svg.style_not_allowed', `"${name}" is not allowed; use presentation attributes.`, where);
    else if (name.startsWith('stroke')) issues.error('svg.stroke_not_allowed', `"${name}" is not allowed; expand strokes to filled outlines.`, where);
    else if (name === 'href' || name.endsWith(':href')) issues.error('svg.external_reference', 'References to other resources are not allowed.', where);
    else issues.error('svg.attribute_not_allowed', `Attribute "${name}" is not allowed on <${el.name}>.`, where);
  }
  if (el.text !== '' && !isDescriptive(el)) {
    issues.error('svg.structure', `Text content is not allowed inside <${el.name}>.`, `line ${el.line}`);
  }
  for (const child of el.children) {
    const childContext = el.name === 'g' && el.attributes.id === REGIONS_GROUP_ID ? 'regions' : el.name === 'g' && el.attributes.id === LINEART_GROUP_ID ? 'lineart' : 'other';
    checkElementsAndAttributes(child, issues, childContext);
  }
}

function parseFillRule(value: string | undefined, issues: IssueList, where: string, required: boolean): FillRule | null {
  if (value === undefined) {
    if (required) issues.error('region.fill_rule_missing', 'Regions must state fill-rule="nonzero" or fill-rule="evenodd".', where);
    return required ? null : 'nonzero';
  }
  if (value === 'nonzero' || value === 'evenodd') return value;
  issues.error('svg.fill_rule_invalid', `fill-rule "${value}" must be "nonzero" or "evenodd".`, where);
  return null;
}

/** Validates an SVG source against the Colorino SVG Profile v1. */
export function validateProfileSvg(source: string): SvgValidationResult {
  const issues = new IssueList();
  if (Buffer.byteLength(source, 'utf8') > PROFILE.maxFileBytes) {
    issues.error('file.too_large', `File is larger than ${PROFILE.maxFileBytes} bytes.`);
  }

  let root: XmlElement;
  try {
    root = parseXml(source);
  } catch (err) {
    if (err instanceof XmlSecurityError) issues.error(err.code, err.message);
    else issues.error('xml.malformed', `Not well-formed XML: ${(err as Error).message}`);
    return { issues };
  }

  if (root.name !== 'svg') {
    issues.error('svg.root', 'The root element must be <svg>.');
    return { issues };
  }
  if (root.attributes.xmlns !== SVG_NAMESPACE) {
    issues.error('svg.namespace', `The root must declare xmlns="${SVG_NAMESPACE}".`);
  }
  checkElementsAndAttributes(root, issues, 'root');

  // viewBox
  let viewBox: { width: number; height: number } | undefined;
  const vb = root.attributes.viewBox;
  if (vb === undefined) {
    issues.error('svg.viewbox_missing', 'The root <svg> must have a viewBox.');
  } else {
    const parts = vb.trim().split(/[\s,]+/).map(Number);
    if (parts.length !== 4 || parts.some((n) => !Number.isFinite(n)) || parts[0] !== 0 || parts[1] !== 0 || parts[2]! <= 0 || parts[3]! <= 0) {
      issues.error('svg.viewbox_invalid', `viewBox "${vb}" must be "0 0 W H" with positive W and H.`);
    } else {
      viewBox = { width: parts[2]!, height: parts[3]! };
    }
  }

  // Identity metadata
  const illustrationId = root.attributes['data-colorino-id'];
  const versionText = root.attributes['data-colorino-version'];
  if (illustrationId === undefined || versionText === undefined) {
    issues.error('svg.metadata_missing', 'The root must carry data-colorino-id and data-colorino-version.');
  } else {
    if (!PROFILE.illustrationIdPattern.test(illustrationId)) {
      issues.error('svg.metadata_invalid', `data-colorino-id "${illustrationId}" does not match ${PROFILE.illustrationIdPattern}.`);
    }
    if (!/^[1-9]\d*$/.test(versionText)) {
      issues.error('svg.metadata_invalid', `data-colorino-version "${versionText}" must be a positive integer.`);
    }
  }

  // Structure: exactly <g id="regions"> then <g id="lineart">.
  const content = root.children.filter((c) => !isDescriptive(c));
  const [regionsGroup, lineartGroup] = content;
  if (
    content.length !== 2 ||
    regionsGroup?.name !== 'g' ||
    regionsGroup.attributes.id !== REGIONS_GROUP_ID ||
    lineartGroup?.name !== 'g' ||
    lineartGroup.attributes.id !== LINEART_GROUP_ID
  ) {
    issues.error('svg.structure', 'The root must contain exactly <g id="regions"> followed by <g id="lineart">.');
    return { issues };
  }
  for (const group of [regionsGroup, lineartGroup]) {
    for (const child of group.children) {
      if (child.name !== 'path' && !isDescriptive(child)) {
        issues.error('svg.structure', `<g id="${group.attributes.id}"> may only contain <path> elements.`, `line ${child.line}`);
      }
    }
  }

  const seenIds = new Set<string>([REGIONS_GROUP_ID, LINEART_GROUP_ID]);
  let pointCount = 0;
  const regions: ProfileRegion[] = [];
  const lineart: ProfileLineArt[] = [];

  regionsGroup.children.filter((c) => c.name === 'path').forEach((el, index) => {
    const id = el.attributes.id;
    const where = id ?? `regions[${index}]`;
    if (id === undefined) issues.error('region.id_missing', 'Every region path needs an id.', where);
    else if (!PROFILE.regionIdPattern.test(id)) issues.error('region.id_invalid', `Region id "${id}" does not match ${PROFILE.regionIdPattern}.`, where);
    else if (id === PROFILE.backgroundId) issues.error('region.id_reserved', `Region id "${id}" is reserved for the page background.`, where);
    else if (seenIds.has(id)) issues.error('svg.duplicate_id', `id "${id}" is used more than once.`, where);
    if (id !== undefined) seenIds.add(id);
    const fillRule = parseFillRule(el.attributes['fill-rule'], issues, where, true);
    const d = el.attributes.d ?? '';
    const parsed = parseProfilePathData(d);
    for (const issue of parsed.issues) issues.error(issue.code, issue.message, where);
    pointCount += parsed.pointCount;
    if (id !== undefined && fillRule !== null && parsed.issues.length === 0) {
      regions.push({ id, fillRule, d, subpaths: parsed.subpaths });
    }
  });

  lineartGroup.children.filter((c) => c.name === 'path').forEach((el, index) => {
    const where = el.attributes.id ?? `lineart[${index}]`;
    const id = el.attributes.id;
    if (id !== undefined) {
      if (seenIds.has(id)) issues.error('svg.duplicate_id', `id "${id}" is used more than once.`, where);
      seenIds.add(id);
    }
    const fill = el.attributes.fill;
    if (fill === undefined) issues.error('lineart.fill_missing', 'Line art paths need a solid fill="#RRGGBB".', where);
    else if (!PROFILE.colorPattern.test(fill)) issues.error('lineart.fill_invalid', `Line art fill "${fill}" must be #RRGGBB.`, where);
    const fillRule = parseFillRule(el.attributes['fill-rule'], issues, where, false);
    const d = el.attributes.d ?? '';
    const parsed = parseProfilePathData(d);
    for (const issue of parsed.issues) issues.error(issue.code, issue.message, where);
    pointCount += parsed.pointCount;
    if (fill !== undefined && fillRule !== null && parsed.issues.length === 0) {
      lineart.push({ fill, fillRule, d, subpaths: parsed.subpaths });
    }
  });

  const regionPathCount = regionsGroup.children.filter((c) => c.name === 'path').length;
  if (regionPathCount === 0) issues.error('svg.no_regions', 'The regions group has no fillable regions.');
  if (regionPathCount > PROFILE.maxRegions) issues.error('svg.too_many_regions', `More than ${PROFILE.maxRegions} regions.`);
  if (pointCount > PROFILE.maxPathPoints) issues.error('svg.too_many_points', `More than ${PROFILE.maxPathPoints} path points.`);

  if (viewBox) checkGeometry(regions, lineart, viewBox, issues);

  if (!issues.ok || !viewBox || illustrationId === undefined || versionText === undefined) return { issues };
  return {
    issues,
    document: { illustrationId, version: Number(versionText), viewBox, regions, lineart },
  };
}

function checkGeometry(
  regions: ProfileRegion[],
  lineart: ProfileLineArt[],
  viewBox: { width: number; height: number },
  issues: IssueList,
): void {
  const eps = PROFILE.viewBoxEpsilon;
  const ref = PROFILE.referenceCanvas;
  const fitScale = Math.min(ref.width / viewBox.width, ref.height / viewBox.height);

  const shapes: Array<{ where: string; subpaths: Subpath[]; isRegion: boolean }> = [
    ...regions.map((r) => ({ where: r.id, subpaths: r.subpaths, isRegion: true })),
    ...lineart.map((l, i) => ({ where: `lineart[${i}]`, subpaths: l.subpaths, isRegion: false })),
  ];
  for (const shape of shapes) {
    const polys = shape.subpaths.map((sp) => flattenSubpath(sp, PROFILE.flattenTolerance));
    const b = bounds(polys);
    if (b.minX < -eps || b.minY < -eps || b.maxX > viewBox.width + eps || b.maxY > viewBox.height + eps) {
      issues.error('geometry.outside_viewbox', 'Geometry extends outside the viewBox.', shape.where);
    }
    for (const poly of polys) {
      if (Math.abs(signedArea(poly)) < PROFILE.minSubpathArea) {
        issues.error('geometry.zero_area', 'A subpath encloses no area.', shape.where);
        break;
      }
    }
    if (!shape.isRegion) continue;
    // Each separate part of a region (each subpath) should be big enough to tap.
    for (const poly of polys) {
      const pb = bounds([poly]);
      const width = (pb.maxX - pb.minX) * fitScale;
      const height = (pb.maxY - pb.minY) * fitScale;
      if (Math.min(width, height) < PROFILE.minTapTargetPt) {
        issues.warn(
          'region.tiny',
          `A part of this region is ${width.toFixed(1)}×${height.toFixed(1)} pt at the reference phone size; under the ${PROFILE.minTapTargetPt} pt tap target.`,
          shape.where,
        );
        break;
      }
    }
    // Average width of each subpath ≈ 2·area / perimeter.
    for (const poly of polys) {
      const avgWidth = ((2 * Math.abs(signedArea(poly))) / perimeter(poly)) * fitScale;
      if (avgWidth < PROFILE.minAverageWidthPt) {
        issues.warn('region.thin', `A part of this region is about ${avgWidth.toFixed(1)} pt wide at the reference phone size.`, shape.where);
        break;
      }
    }
  }
}
