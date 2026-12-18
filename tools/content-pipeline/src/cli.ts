import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { Command } from 'commander';
import type { Issue } from './issues.js';
import { IssueList } from './issues.js';
import { findIllustrationDirs, validateIllustrationDir } from './validate-illustration.js';
import { validateProfileSvg } from './profile/validate-svg.js';
import { normalizeSvg } from './normalize/normalize.js';
import { validateManifestSchema, type Manifest } from './manifest/validate-manifest.js';
import { buildHitRegion, hitTest } from './geometry/hittest.js';
import { formatSchemaErrors, validator } from './schemas.js';
import { measureTouchSpots, type PageTouchReport } from './measure.js';
import { checkTraceContent } from './trace/validate-trace.js';
import { checkFreeNames, checkTemplateDir, loadBlocklist, NAMES_DIR, templateDirs, type NameTemplate } from './names/templates.js';

function printIssues(label: string, issues: Issue[]): void {
  for (const issue of issues) {
    const where = issue.where ? ` [${issue.where}]` : '';
    const stream = issue.severity === 'error' ? process.stderr : process.stdout;
    stream.write(`${label}: ${issue.severity} ${issue.code}${where}: ${issue.message}\n`);
  }
}

const program = new Command();
program.name('colorino-content').description('Colorino content pipeline for SVG Profile v1 illustrations.');

program
  .command('validate')
  .description('Validate an illustration folder (manifest.json + SVG), or a folder of them.')
  .argument('<target>', 'illustration folder or parent folder')
  .option('--previous <manifest>', 'previously published manifest, to check that no region was lost')
  .option('--strict', 'treat warnings as errors')
  .action((target: string, opts: { previous?: string; strict?: boolean }) => {
    const dirs = findIllustrationDirs(path.resolve(target));
    if (dirs.length === 0) {
      process.stderr.write(`No illustration folders (with manifest.json) found in ${target}\n`);
      process.exitCode = 1;
      return;
    }
    let failed = false;
    for (const dir of dirs) {
      const report = validateIllustrationDir(dir, opts.previous);
      const name = path.basename(dir);
      printIssues(name, report.issues.items);
      const bad = !report.issues.ok || (opts.strict && report.issues.warnings.length > 0);
      if (bad) failed = true;
      process.stdout.write(`${name}: ${bad ? 'FAILED' : 'ok'} (${report.issues.errors.length} errors, ${report.issues.warnings.length} warnings)\n`);
    }
    if (failed) process.exitCode = 1;
  });

program
  .command('validate-names')
  .description('Validate the name page templates (content/name-templates) and free names (content/names).')
  .action(() => {
    const templates = new Map<string, NameTemplate>();
    let failed = false;
    for (const dir of templateDirs()) {
      const { template, issues } = checkTemplateDir(dir);
      for (const i of issues) process.stderr.write(`${path.basename(dir)}: error ${i.code} [${i.where}]\n`);
      if (template) templates.set(template.template_id, template);
      if (issues.length > 0) failed = true;
      process.stdout.write(`${path.basename(dir)}: ${issues.length > 0 ? 'FAILED' : 'ok'}\n`);
    }
    const free = JSON.parse(readFileSync(path.join(NAMES_DIR, 'free-names.json'), 'utf8')) as unknown;
    const issues = checkFreeNames(free, templates, loadBlocklist());
    for (const i of issues) process.stderr.write(`free-names.json: error ${i.code} [${i.where}]\n`);
    process.stdout.write(`free-names.json: ${issues.length > 0 ? 'FAILED' : 'ok'}\n`);
    if (failed || issues.length > 0) process.exitCode = 1;
  });

program
  .command('validate-trace')
  .description('Validate the trace-the-dots pages (content/trace).')
  .action(() => {
    let failed = false;
    for (const { name, issues } of checkTraceContent()) {
      for (const i of issues) process.stderr.write(`${name}: error ${i.code} [${i.where}]\n`);
      if (issues.length > 0) failed = true;
      process.stdout.write(`${name}: ${issues.length > 0 ? 'FAILED' : 'ok'}\n`);
    }
    if (failed) process.exitCode = 1;
  });

program
  .command('check-svg')
  .description('Check a single SVG file against the profile (no manifest).')
  .argument('<file>')
  .action((file: string) => {
    const result = validateProfileSvg(readFileSync(file, 'utf8'));
    printIssues(path.basename(file), result.issues.items);
    process.stdout.write(`${path.basename(file)}: ${result.issues.ok ? 'ok' : 'FAILED'}\n`);
    if (!result.issues.ok) process.exitCode = 1;
  });

program
  .command('check-artwork')
  .description('Check saved artwork JSON files against the artwork v1 schema.')
  .argument('<files...>')
  .action((files: string[]) => {
    const validate = validator('artwork-v1');
    for (const file of files) {
      let ok = false;
      let messages: string[] = [];
      try {
        ok = validate(JSON.parse(readFileSync(file, 'utf8'))) as boolean;
        messages = formatSchemaErrors(validate.errors);
      } catch (err) {
        messages = [`not valid JSON: ${(err as Error).message}`];
      }
      for (const m of messages) process.stderr.write(`${path.basename(file)}: ${m}\n`);
      process.stdout.write(`${path.basename(file)}: ${ok ? 'ok' : 'FAILED'}\n`);
      if (!ok) process.exitCode = 1;
    }
  });

program
  .command('normalize')
  .description('Convert an editor export into a profile SVG and manifest.')
  .argument('<input>', 'editor SVG with "regions" and "lineart" groups or layers')
  .requiredOption('--id <illustrationId>', 'stable illustration id, e.g. dinosaur_001')
  .requiredOption('--version <n>', 'content version (integer)', (v) => Number.parseInt(v, 10))
  .requiredOption('--out <dir>', 'output folder (gets <id>.svg and manifest.json)')
  .option('--manifest <file>', 'existing manifest whose labels, colors and license are kept')
  .action((input: string, opts: { id: string; version: number; out: string; manifest?: string }) => {
    let previousManifest: Manifest | undefined;
    if (opts.manifest) {
      const issues = new IssueList();
      previousManifest = validateManifestSchema(JSON.parse(readFileSync(opts.manifest, 'utf8')), issues) ?? undefined;
      if (!previousManifest) {
        printIssues(path.basename(opts.manifest), issues.items);
        process.exitCode = 1;
        return;
      }
    }
    const result = normalizeSvg(readFileSync(input, 'utf8'), {
      illustrationId: opts.id,
      version: opts.version,
      ...(previousManifest ? { previousManifest } : {}),
    });
    printIssues(path.basename(input), result.issues.items);
    if (!result.svg || !result.manifest) {
      process.stdout.write(`${path.basename(input)}: FAILED\n`);
      process.exitCode = 1;
      return;
    }
    mkdirSync(opts.out, { recursive: true });
    writeFileSync(path.join(opts.out, result.manifest.svg_file), result.svg);
    writeFileSync(path.join(opts.out, 'manifest.json'), `${JSON.stringify(result.manifest, null, 2)}\n`);
    process.stdout.write(`Wrote ${result.manifest.svg_file} and manifest.json to ${opts.out}\n`);
  });

program
  .command('hittest')
  .description('Print which region the reference hit-tester picks at an SVG point.')
  .argument('<svg>')
  .argument('<x>', 'x in SVG units', Number.parseFloat)
  .argument('<y>', 'y in SVG units', Number.parseFloat)
  .option('--tolerance <units>', 'nearest-edge tolerance in SVG units', Number.parseFloat, 0)
  .action((svg: string, x: number, y: number, opts: { tolerance: number }) => {
    const result = validateProfileSvg(readFileSync(svg, 'utf8'));
    if (!result.document) {
      printIssues(path.basename(svg), result.issues.items);
      process.exitCode = 1;
      return;
    }
    const regions = result.document.regions.map((r) => buildHitRegion(r.id, r.fillRule, r.subpaths));
    process.stdout.write(`${hitTest(regions, { x, y }, opts.tolerance) ?? '(none)'}\n`);
  });

program
  .command('measure')
  .description('Finger-size report: the smallest tappable spot on each page and the youngest age it suits.')
  .argument('<target>', 'illustration folder or parent folder')
  .option('--catalog <file>', 'catalog.json: warn when a book is for younger children than its pages suit')
  .option('--regions', 'list every region under the 24 pt tap target')
  .option('--json', 'print the report as JSON')
  .action((target: string, opts: { catalog?: string; regions?: boolean; json?: boolean }) => {
    const dirs = findIllustrationDirs(path.resolve(target));
    if (dirs.length === 0) {
      process.stderr.write(`No illustration folders (with manifest.json) found in ${target}\n`);
      process.exitCode = 1;
      return;
    }
    const reports = new Map<string, PageTouchReport>();
    for (const dir of dirs) {
      const name = path.basename(dir);
      const result = validateIllustrationDir(dir);
      if (!result.document) {
        printIssues(name, result.issues.errors);
        process.exitCode = 1;
        continue;
      }
      reports.set(result.manifest?.illustration_id ?? name, measureTouchSpots(result.document));
    }
    const pt = (n: number) => `${n.toFixed(1)} pt`;
    const zoom = (z: number) => (Number.isFinite(z) ? `${z.toFixed(1)}x` : 'never');
    const ageWarnings: string[] = [];
    if (opts.catalog) {
      const catalog = JSON.parse(readFileSync(opts.catalog, 'utf8')) as { books: { book_id: string; ages: [number, number]; pages: string[] }[] };
      for (const book of catalog.books) {
        for (const page of book.pages) {
          const report = reports.get(page);
          if (report && report.suggestedMinAge > book.ages[0]) {
            ageWarnings.push(`${book.book_id}/${page}: book is for ages ${book.ages[0]}-${book.ages[1]}, but the page suits ${report.suggestedMinAge}+ (smallest spot ${pt(report.smallest?.diameterPt ?? 0)}, ${report.smallest?.id})`);
          }
        }
      }
    }
    if (opts.json) {
      process.stdout.write(`${JSON.stringify({ pages: Object.fromEntries(reports), ageWarnings }, (_k, v) => (v === Infinity ? null : v), 2)}\n`);
      return;
    }
    for (const [id, r] of reports) {
      const s = r.smallest;
      process.stdout.write(
        `${id}: ${r.regions.length} regions, smallest ${s ? `${pt(s.diameterPt)} (${s.id})` : '-'}, ` +
          `${r.underTarget} under 24 pt, ${r.smallSpots} under 12 pt, zoom for 24 pt ${zoom(r.zoomNeeded)}, ages ${r.suggestedMinAge}+\n`,
      );
      if (Number.isFinite(r.zoomNeeded) && r.zoomNeeded > 6) {
        process.stdout.write(`${id}: warning region.small_at_max_zoom: ${s?.id} is still under 24 pt at the 6x zoom limit\n`);
      } else if (!Number.isFinite(r.zoomNeeded)) {
        process.stdout.write(`${id}: warning region.covered: ${s?.id} has no spot left to tap (covered by later regions or line art)\n`);
      }
      if (opts.regions) {
        for (const spot of r.regions.filter((x) => x.diameterPt < 24).sort((a, b) => a.diameterPt - b.diameterPt)) {
          process.stdout.write(`  ${spot.id}: ${pt(spot.diameterPt)}\n`);
        }
      }
    }
    for (const w of ageWarnings) process.stdout.write(`warning page.too_detailed_for_age: ${w}\n`);
  });

program.parse();
