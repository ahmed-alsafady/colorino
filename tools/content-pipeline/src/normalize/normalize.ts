import svgpath from 'svgpath';
import { IssueList } from '../issues.js';
import { parseXml, XmlSecurityError, type XmlElement } from '../xml/xml-tree.js';
import { LINEART_GROUP_ID, PROFILE, REGIONS_GROUP_ID, SVG_NAMESPACE } from '../profile/rules.js';
import { validateProfileSvg } from '../profile/validate-svg.js';
import { sha256Hex, type Manifest } from '../manifest/validate-manifest.js';

/**
 * Converts an editor export (Inkscape, Illustrator, Affinity, Figma) into a
 * Colorino SVG Profile v1 file. It only does mechanical conversions; it never
 * guesses intent. Anything it cannot convert safely is reported as an error
 * for the artist to fix in the editor.
 */
export interface NormalizeOptions {
  illustrationId: string;
  version: number;
  /** An existing manifest whose labels, colors, color ideas, title and license are kept. */
  previousManifest?: Manifest;
}

export interface NormalizeResult {
  issues: IssueList;
  svg?: string;
  manifest?: Manifest;
}

const NAMED_COLORS: Record<string, string> = { black: '#000000', white: '#FFFFFF' };
const SHAPES = new Set(['path', 'rect', 'circle', 'ellipse', 'polygon', 'polyline', 'line']);
const IGNORED = new Set(['title', 'desc', 'metadata', 'defs', 'sodipodi:namedview', 'style']);

interface Collected {
  el: XmlElement;
  transform: string;
  style: Record<string, string>;
}

function parseStyle(el: XmlElement): Record<string, string> {
  const out: Record<string, string> = {};
  for (const decl of (el.attributes.style ?? '').split(';')) {
    const [k, v] = decl.split(':');
    if (k && v) out[k.trim()] = v.trim();
  }
  for (const key of ['fill', 'fill-rule', 'stroke', 'stroke-width', 'display', 'opacity', 'fill-opacity']) {
    const v = el.attributes[key];
    if (v !== undefined) out[key] = v;
  }
  return out;
}

/** Editors name layers differently: match the id or the Inkscape layer label. */
function isNamedGroup(el: XmlElement, name: string): boolean {
  return el.attributes.id === name || el.attributes['inkscape:label'] === name;
}

function findGroup(el: XmlElement, id: string, transform: string): { group: XmlElement; transform: string } | null {
  for (const child of el.children) {
    if (child.name !== 'g') continue;
    const t = `${transform} ${child.attributes.transform ?? ''}`.trim();
    if (isNamedGroup(child, id)) return { group: child, transform: t };
    const found = findGroup(child, id, t);
    if (found) return found;
  }
  return null;
}

function collect(el: XmlElement, transform: string, inherited: Record<string, string>, out: Collected[], issues: IssueList): void {
  for (const child of el.children) {
    if (IGNORED.has(child.name)) continue;
    const style = { ...inherited, ...parseStyle(child) };
    if (style.display === 'none') continue;
    const t = `${transform} ${child.attributes.transform ?? ''}`.trim();
    if (child.name === 'g') collect(child, t, style, out, issues);
    else if (SHAPES.has(child.name)) out.push({ el: child, transform: t, style });
    else issues.error('normalize.unsupported_element', `<${child.name}> cannot be converted; remove it or convert it to a path in the editor.`, child.attributes.id);
  }
}

const num = (el: XmlElement, name: string, fallback = 0) => {
  const v = el.attributes[name];
  return v === undefined ? fallback : Number.parseFloat(v);
};

/** Builds raw (possibly relative, arc-containing) path data for any basic shape. */
function shapeToPathData(el: XmlElement): string | null {
  switch (el.name) {
    case 'path':
      return el.attributes.d ?? '';
    case 'rect': {
      const x = num(el, 'x');
      const y = num(el, 'y');
      const w = num(el, 'width');
      const h = num(el, 'height');
      let rx = el.attributes.rx !== undefined ? num(el, 'rx') : el.attributes.ry !== undefined ? num(el, 'ry') : 0;
      let ry = el.attributes.ry !== undefined ? num(el, 'ry') : rx;
      rx = Math.min(rx, w / 2);
      ry = Math.min(ry, h / 2);
      if (rx <= 0 || ry <= 0) return `M${x} ${y}H${x + w}V${y + h}H${x}Z`;
      return (
        `M${x + rx} ${y}H${x + w - rx}A${rx} ${ry} 0 0 1 ${x + w} ${y + ry}V${y + h - ry}` +
        `A${rx} ${ry} 0 0 1 ${x + w - rx} ${y + h}H${x + rx}A${rx} ${ry} 0 0 1 ${x} ${y + h - ry}` +
        `V${y + ry}A${rx} ${ry} 0 0 1 ${x + rx} ${y}Z`
      );
    }
    case 'circle':
    case 'ellipse': {
      const cx = num(el, 'cx');
      const cy = num(el, 'cy');
      const rx = el.name === 'circle' ? num(el, 'r') : num(el, 'rx');
      const ry = el.name === 'circle' ? num(el, 'r') : num(el, 'ry');
      return `M${cx + rx} ${cy}A${rx} ${ry} 0 0 1 ${cx} ${cy + ry}A${rx} ${ry} 0 0 1 ${cx - rx} ${cy}A${rx} ${ry} 0 0 1 ${cx} ${cy - ry}A${rx} ${ry} 0 0 1 ${cx + rx} ${cy}Z`;
    }
    case 'polygon':
    case 'polyline': {
      const nums = (el.attributes.points ?? '').trim().split(/[\s,]+/).map(Number);
      if (nums.length < 6) return null;
      let d = `M${nums[0]} ${nums[1]}`;
      for (let i = 2; i + 1 < nums.length; i += 2) d += `L${nums[i]} ${nums[i + 1]}`;
      return `${d}Z`;
    }
    default:
      return null;
  }
}

export function formatNumber(n: number): string {
  const rounded = Math.round(n * 10 ** PROFILE.maxDecimals) / 10 ** PROFILE.maxDecimals;
  const text = (Object.is(rounded, -0) ? 0 : rounded).toFixed(PROFILE.maxDecimals);
  return text.replace(/\.?0+$/, '');
}

/** Rewrites path data as absolute M/L/Q/C/Z with ≤3 decimals; closes open subpaths. */
export function normalizePathData(d: string, transform: string): { d: string; closedOpenSubpaths: boolean } {
  const out: string[] = [];
  let subpathOpen = false;
  let closedOpenSubpaths = false;
  const f = formatNumber;
  const p = svgpath(d).abs().unarc().unshort();
  if (transform) p.transform(transform);
  p.abs().unarc().unshort();
  p.iterate((seg, _index, x, y) => {
    const cmd = seg[0];
    const n = seg.slice(1) as number[];
    switch (cmd) {
      case 'M':
        if (subpathOpen) {
          out.push('Z');
          closedOpenSubpaths = true;
        }
        out.push(`M ${f(n[0]!)} ${f(n[1]!)}`);
        subpathOpen = true;
        break;
      case 'L':
        out.push(`L ${f(n[0]!)} ${f(n[1]!)}`);
        break;
      case 'H':
        out.push(`L ${f(n[0]!)} ${f(y)}`);
        break;
      case 'V':
        out.push(`L ${f(x)} ${f(n[0]!)}`);
        break;
      case 'Q':
        out.push(`Q ${n.map(f).join(' ')}`);
        break;
      case 'C':
        out.push(`C ${n.map(f).join(' ')}`);
        break;
      case 'Z':
        out.push('Z');
        subpathOpen = false;
        break;
      default:
        throw new Error(`Unexpected command ${cmd} after normalization.`);
    }
  });
  if (subpathOpen) {
    out.push('Z');
    closedOpenSubpaths = true;
  }
  return { d: out.join(' '), closedOpenSubpaths };
}

function normalizeColor(value: string | undefined): string | null {
  if (value === undefined) return '#000000'; // SVG default fill is black.
  const v = value.trim().toLowerCase();
  if (NAMED_COLORS[v]) return NAMED_COLORS[v]!;
  if (/^#[0-9a-f]{6}$/.test(v)) return v.toUpperCase();
  if (/^#[0-9a-f]{3}$/.test(v)) return `#${v[1]}${v[1]}${v[2]}${v[2]}${v[3]}${v[3]}`.toUpperCase();
  return null;
}

const humanize = (id: string) => id.replace(/_/g, ' ').replace(/^./, (c) => c.toUpperCase());

export function normalizeSvg(source: string, options: NormalizeOptions): NormalizeResult {
  const issues = new IssueList();
  if (!PROFILE.illustrationIdPattern.test(options.illustrationId)) {
    issues.error('normalize.bad_option', `Illustration id "${options.illustrationId}" is not valid.`);
    return { issues };
  }
  let root: XmlElement;
  try {
    root = parseXml(source, { allowPlainDoctype: true });
  } catch (err) {
    issues.error(err instanceof XmlSecurityError ? err.code : 'xml.malformed', (err as Error).message);
    return { issues };
  }
  if (root.name !== 'svg') {
    issues.error('svg.root', 'The root element must be <svg>.');
    return { issues };
  }
  const vb = (root.attributes.viewBox ?? '').trim().split(/[\s,]+/).map(Number);
  if (vb.length !== 4 || vb.some((n) => !Number.isFinite(n)) || vb[2]! <= 0 || vb[3]! <= 0) {
    issues.error('svg.viewbox_missing', 'The source needs a viewBox so geometry can be placed.');
    return { issues };
  }
  const [minX, minY, width, height] = vb as [number, number, number, number];
  const originShift = minX !== 0 || minY !== 0 ? `translate(${-minX} ${-minY})` : '';

  const regionsGroup = findGroup(root, REGIONS_GROUP_ID, '');
  const lineartGroup = findGroup(root, LINEART_GROUP_ID, '');
  if (!regionsGroup || !lineartGroup) {
    issues.error('normalize.groups_missing', 'Put fillable shapes in a group or layer named "regions" and outlines in one named "lineart".');
    return { issues };
  }

  const regionShapes: Collected[] = [];
  const lineShapes: Collected[] = [];
  collect(regionsGroup.group, `${originShift} ${regionsGroup.transform}`.trim(), parseStyle(regionsGroup.group), regionShapes, issues);
  collect(lineartGroup.group, `${originShift} ${lineartGroup.transform}`.trim(), parseStyle(lineartGroup.group), lineShapes, issues);

  const regionLines: string[] = [];
  const regionIds: string[] = [];
  for (const shape of regionShapes) {
    const id = shape.el.attributes.id;
    if (id === undefined || !PROFILE.regionIdPattern.test(id)) {
      issues.error('region.id_invalid', `Every region shape needs an id matching ${PROFILE.regionIdPattern} (found "${id ?? ''}").`, id);
      continue;
    }
    const raw = shapeToPathData(shape.el);
    if (raw === null || shape.el.name === 'line') {
      issues.error('normalize.no_area', `<${shape.el.name}> encloses no area and cannot be a region.`, id);
      continue;
    }
    const { d, closedOpenSubpaths } = normalizePathData(raw, shape.transform);
    if (closedOpenSubpaths) issues.warn('normalize.closed_subpath', 'An open subpath was closed; check the shape in the editor.', id);
    const rule = shape.style['fill-rule'] === 'evenodd' ? 'evenodd' : 'nonzero';
    regionLines.push(`    <path id="${id}" fill-rule="${rule}" d="${d}"/>`);
    regionIds.push(id);
  }

  const lineLines: string[] = [];
  lineShapes.forEach((shape, index) => {
    const where = shape.el.attributes.id ?? `lineart[${index}]`;
    const stroke = shape.style.stroke;
    if (stroke !== undefined && stroke !== 'none') {
      issues.error('normalize.stroke_needs_expansion', 'Line art must be filled outlines. Use "Stroke to Path" / "Outline Stroke" in the editor.', where);
      return;
    }
    if ((shape.style.opacity ?? '1') !== '1' || (shape.style['fill-opacity'] ?? '1') !== '1') {
      issues.error('normalize.opacity', 'Line art must be fully opaque.', where);
      return;
    }
    const fill = normalizeColor(shape.style.fill);
    if (fill === null) {
      issues.error('lineart.fill_invalid', `Line art fill "${shape.style.fill}" must be a solid color.`, where);
      return;
    }
    if (shape.style.fill === 'none') return;
    const raw = shapeToPathData(shape.el);
    if (raw === null || shape.el.name === 'line') {
      issues.error('normalize.no_area', 'Line art shapes must enclose an area (expand strokes first).', where);
      return;
    }
    const { d } = normalizePathData(raw, shape.transform);
    const rule = shape.style['fill-rule'] === 'evenodd' ? ' fill-rule="evenodd"' : '';
    lineLines.push(`    <path fill="${fill}"${rule} d="${d}"/>`);
  });

  if (!issues.ok) return { issues };

  const svg = [
    `<svg xmlns="${SVG_NAMESPACE}" viewBox="0 0 ${formatNumber(width)} ${formatNumber(height)}" data-colorino-id="${options.illustrationId}" data-colorino-version="${options.version}">`,
    `  <g id="${REGIONS_GROUP_ID}">`,
    ...regionLines,
    '  </g>',
    `  <g id="${LINEART_GROUP_ID}">`,
    ...lineLines,
    '  </g>',
    '</svg>',
    '',
  ].join('\n');

  // The output must itself satisfy the profile; anything else is a bug here.
  const check = validateProfileSvg(svg);
  issues.items.push(...check.issues.items);
  if (!check.issues.ok) return { issues };

  const previous = options.previousManifest;
  const previousRegions = new Map((previous?.regions ?? []).map((r) => [r.id, r]));
  const manifest: Manifest = {
    illustration_id: options.illustrationId,
    version: options.version,
    profile_version: 1,
    view_box: [0, 0, width, height],
    svg_file: `${options.illustrationId}.svg`,
    svg_sha256: sha256Hex(svg),
    title: previous?.title ?? { en: humanize(options.illustrationId), ar: '' },
    regions: regionIds.map(
      (id) => previousRegions.get(id) ?? { id, default_color: '#FFFFFF', label: { en: humanize(id), ar: '' } },
    ),
  };
  // Color ideas (spec §13.1) live only in the manifest, so they carry over like labels do.
  if (previous?.suggested_background) manifest.suggested_background = previous.suggested_background;
  if (previous?.retired_regions) manifest.retired_regions = previous.retired_regions;
  if (previous?.license) manifest.license = previous.license;
  for (const region of manifest.regions) {
    if (region.label.ar === '') issues.warn('normalize.translation_needed', `Add the Arabic label for "${region.id}" before publishing.`, region.id);
  }
  return { issues, svg, manifest };
}
