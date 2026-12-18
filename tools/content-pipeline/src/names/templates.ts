/**
 * Checks for name page templates (spec/name-pages-v1.md §3) and the free
 * names list (§6).
 */
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { REPO_ROOT } from '../paths.js';
import { formatSchemaErrors, validator } from '../schemas.js';
import { validateIllustrationDir } from '../validate-illustration.js';
import type { Rect, Subpath } from '../geometry/types.js';
import { bentBox, type Box } from './layout.js';
import { checkName } from './name-rules.js';

export const NAME_TEMPLATE_DIR = path.join(REPO_ROOT, 'content', 'name-templates');
export const NAMES_DIR = path.join(REPO_ROOT, 'content', 'names');

export interface NameTemplate {
  template_id: string;
  version: number;
  names: 1 | 2;
  title: { en: string; ar: string };
  boxes: Box[];
  line_width: number;
  max_em: number;
  min_em: number;
  line_pitch: number;
  tracking_em: number;
  style?: 'plain' | 'arc' | 'letter_balloons' | 'patterns';
  arc_radius?: number;
}

export interface TemplateIssue {
  code: string;
  where: string;
}

/** Bounds of a subpath's points and control points (they contain the curve). */
function hull(sp: Subpath): Rect {
  const xs = [sp.start.x];
  const ys = [sp.start.y];
  for (const s of sp.segments) {
    const pts = s.type === 'L' ? [s.to] : s.type === 'Q' ? [s.c, s.to] : [s.c1, s.c2, s.to];
    for (const p of pts) {
      xs.push(p.x);
      ys.push(p.y);
    }
  }
  return { minX: Math.min(...xs), minY: Math.min(...ys), maxX: Math.max(...xs), maxY: Math.max(...ys) };
}

const meets = (a: Rect, b: Rect) => a.minX <= b.maxX && b.minX <= a.maxX && a.minY <= b.maxY && b.minY <= a.maxY;
const boxRect = ([x, y, w, h]: Box): Rect => ({ minX: x, minY: y, maxX: x + w, maxY: y + h });

export function templateDirs(root = NAME_TEMPLATE_DIR): string[] {
  if (!existsSync(root)) return [];
  return readdirSync(root, { withFileTypes: true })
    .filter((d) => d.isDirectory() && existsSync(path.join(root, d.name, 'name-template.json')))
    .map((d) => path.join(root, d.name))
    .sort();
}

/** Validates one template folder: the decoration illustration and name-template.json. */
export function checkTemplateDir(dir: string): { template?: NameTemplate; issues: TemplateIssue[] } {
  const issues: TemplateIssue[] = [];
  const add = (code: string, where: string) => issues.push({ code, where });
  const report = validateIllustrationDir(dir);
  for (const e of report.issues.errors) add(e.code, e.where ?? path.basename(dir));
  const json = JSON.parse(readFileSync(path.join(dir, 'name-template.json'), 'utf8')) as unknown;
  const validate = validator('name-template-v1');
  if (!validate(json)) {
    for (const m of formatSchemaErrors(validate.errors)) add('template.schema', m);
    return { issues };
  }
  const t = json as NameTemplate;
  if (!report.manifest || !report.document) return { template: t, issues };
  if (t.template_id !== report.manifest.illustration_id || t.version !== report.manifest.version) {
    add('template.id_mismatch', t.template_id);
  }
  if (t.boxes.length !== t.names) add('template.box_count', `${t.boxes.length} boxes`);
  const { width, height } = report.document.viewBox;
  const style = t.style ?? 'plain';
  if ((style === 'letter_balloons' || style === 'patterns') && t.names !== 1) add('template.style', `${style} with ${t.names} names`);
  if (style === 'arc') {
    const R = t.arc_radius!;
    t.boxes.forEach(([, , w, h], i) => {
      if (!(R > h / 2) || !(w / (2 * R) < Math.PI / 2)) add('template.arc', `box ${i}`);
    });
  }
  /** The area a name may cover: its box, or for an arc its bent box grown by the line width (§3). */
  const nameArea = (b: Box): Rect => {
    if (style !== 'arc') return boxRect(b);
    const [minX, minY, maxX, maxY] = bentBox(b, t.arc_radius!);
    const g = t.line_width;
    return { minX: minX - g, minY: minY - g, maxX: maxX + g, maxY: maxY + g };
  };
  t.boxes.forEach((b, i) => {
    const r = nameArea(b);
    if (r.minX < 0 || r.minY < 0 || r.maxX > width || r.maxY > height) add('template.box_outside', `box ${i}`);
    t.boxes.forEach((other, j) => {
      if (j > i && meets(r, nameArea(other))) add('template.box_overlap', `box ${i} and box ${j}`);
    });
    for (const region of report.document!.regions) {
      if (region.subpaths.some((sp) => meets(hull(sp), r))) add('template.box_overlap', `${region.id} and box ${i}`);
    }
    report.document!.lineart.forEach((l, k) => {
      if (l.subpaths.some((sp) => meets(hull(sp), r))) add('template.box_overlap', `lineart ${k} and box ${i}`);
    });
  });
  for (const region of report.document.regions) {
    if (/^name[12]_/.test(region.id)) add('template.reserved_id', region.id);
  }
  return { template: t, issues };
}

export interface FreeNames {
  free_names_version: 1;
  pages: Array<{ page_id: string; template: string; names: string[] }>;
}

export function loadBlocklist(file = path.join(NAMES_DIR, 'blocklist.json')): Set<string> {
  const json = JSON.parse(readFileSync(file, 'utf8')) as { words: string[] };
  return new Set(json.words);
}

/** Checks the free names list against the templates (§6). */
export function checkFreeNames(doc: unknown, templates: Map<string, NameTemplate>, blocklist: Set<string>): TemplateIssue[] {
  const issues: TemplateIssue[] = [];
  const add = (code: string, where: string) => issues.push({ code, where });
  const validate = validator('free-names-v1');
  if (!validate(doc)) {
    for (const m of formatSchemaErrors(validate.errors)) add('free.schema', m);
    return issues;
  }
  const seen = new Set<string>();
  for (const page of (doc as FreeNames).pages) {
    if (seen.has(page.page_id)) add('free.duplicate_id', page.page_id);
    seen.add(page.page_id);
    const t = templates.get(page.template);
    if (!t) {
      add('free.unknown_template', page.page_id);
      continue;
    }
    if (t.names !== page.names.length) add('free.name_count', page.page_id);
    for (const name of page.names) {
      const r = checkName(name, t.names, blocklist);
      if (!r.ok || r.name !== name) add('free.name_invalid', `${page.page_id}: ${name}`);
    }
  }
  return issues;
}
