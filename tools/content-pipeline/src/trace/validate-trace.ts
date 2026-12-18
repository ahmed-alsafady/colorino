/**
 * Checks for trace-the-dots pages (spec/trace-pages-v1.md §6): the page
 * list, each page's trace.json, and that every guide line lies on the
 * page's own line art.
 */
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { TRACE_DIR } from '../paths.js';
import { formatSchemaErrors, validator } from '../schemas.js';
import { validateIllustrationDir } from '../validate-illustration.js';
import { buildHitRegion, hitTestExact } from '../geometry/hittest.js';
import { checkpoints, DOT_SPACING, length, type GuideLine } from './trace.js';

export interface TraceIssue {
  code: string;
  where: string;
}

export interface TracePageFile {
  trace_version: 1;
  page_id: string;
  version: number;
  level: 'dots' | 'numbers';
  lines: GuideLine[];
}

export interface TracePageList {
  trace_pages_version: 1;
  pages: Array<{ page_id: string; level: 'dots' | 'numbers' }>;
}

/** Most numbered stops on one page, so every number stays readable. */
export const MAX_STOPS = 30;

/** Checks one page folder: the illustration, trace.json and the guide lines. */
export function checkTracePageDir(dir: string): { trace?: TracePageFile; issues: TraceIssue[] } {
  const issues: TraceIssue[] = [];
  const add = (code: string, where: string) => issues.push({ code, where });
  const name = path.basename(dir);
  const report = validateIllustrationDir(dir);
  for (const e of report.issues.errors) add(e.code, e.where ?? name);
  const file = path.join(dir, 'trace.json');
  if (!existsSync(file)) {
    add('trace.missing', name);
    return { issues };
  }
  const json = JSON.parse(readFileSync(file, 'utf8')) as unknown;
  const validate = validator('trace-page-v1');
  if (!validate(json)) {
    for (const m of formatSchemaErrors(validate.errors)) add('trace.schema', `${name}: ${m}`);
    return { issues };
  }
  const t = json as TracePageFile;
  if (!report.manifest || !report.document) return { trace: t, issues };
  if (t.page_id !== name || t.page_id !== report.manifest.illustration_id || t.version !== report.manifest.version) {
    add('trace.id_mismatch', name);
  }
  const { width, height } = report.document.viewBox;
  const lineArt = report.document.lineart.map((l, k) => buildHitRegion(`lineart_${k}`, l.fillRule, l.subpaths));
  t.lines.forEach((line, i) => {
    if (line.points.some(([x, y]) => x < 0 || y < 0 || x > width || y > height)) add('trace.outside', `${name} line ${i + 1}`);
    if (line.closed && line.points.length < 3) add('trace.closed_too_short', `${name} line ${i + 1}`);
    if (t.level === 'dots' && length(line) < 2 * DOT_SPACING) add('trace.line_too_short', `${name} line ${i + 1}`);
    const off = checkpoints(line).filter(([x, y]) => hitTestExact(lineArt, { x, y }) === null);
    if (off.length > 0) add('trace.off_line', `${name} line ${i + 1}: ${off.length} checkpoints not on the line art`);
  });
  if (t.level === 'numbers' && t.lines.reduce((s, l) => s + l.points.length, 0) > MAX_STOPS) add('trace.too_many_stops', name);
  return { trace: t, issues };
}

/** Checks the page list and every page it names (spec §2, §6). */
export function checkTraceContent(root = TRACE_DIR): Array<{ name: string; issues: TraceIssue[] }> {
  const out: Array<{ name: string; issues: TraceIssue[] }> = [];
  const listIssues: TraceIssue[] = [];
  const add = (code: string, where: string) => listIssues.push({ code, where });
  const list = JSON.parse(readFileSync(path.join(root, 'trace-pages.json'), 'utf8')) as unknown;
  const validate = validator('trace-pages-v1');
  if (!validate(list)) {
    for (const m of formatSchemaErrors(validate.errors)) add('trace.list_schema', m);
    return [{ name: 'trace-pages.json', issues: listIssues }];
  }
  const seen = new Set<string>();
  for (const entry of (list as TracePageList).pages) {
    if (seen.has(entry.page_id)) add('trace.duplicate_id', entry.page_id);
    seen.add(entry.page_id);
    const dir = path.join(root, entry.page_id);
    if (!existsSync(path.join(dir, 'manifest.json'))) {
      add('trace.unknown_page', entry.page_id);
      continue;
    }
    const { trace, issues } = checkTracePageDir(dir);
    if (trace && trace.level !== entry.level) issues.push({ code: 'trace.level_mismatch', where: entry.page_id });
    out.push({ name: entry.page_id, issues });
  }
  out.unshift({ name: 'trace-pages.json', issues: listIssues });
  return out;
}
