import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { IssueList } from './issues.js';
import { compareWithPrevious, crossCheck, validateManifestSchema, type Manifest } from './manifest/validate-manifest.js';
import { validateProfileSvg, type ProfileDocument } from './profile/validate-svg.js';

export interface IllustrationReport {
  dir: string;
  issues: IssueList;
  manifest?: Manifest;
  document?: ProfileDocument;
}

/**
 * Validates one illustration folder: manifest.json plus the SVG it names.
 * `previousManifestPath` enables the "no region lost" check.
 */
export function validateIllustrationDir(dir: string, previousManifestPath?: string): IllustrationReport {
  const issues = new IssueList();
  const manifestPath = path.join(dir, 'manifest.json');
  if (!existsSync(manifestPath)) {
    issues.error('manifest.missing', 'manifest.json is missing.');
    return { dir, issues };
  }
  let json: unknown;
  try {
    json = JSON.parse(readFileSync(manifestPath, 'utf8'));
  } catch (err) {
    issues.error('manifest.json_invalid', `manifest.json is not valid JSON: ${(err as Error).message}`);
    return { dir, issues };
  }
  const manifest = validateManifestSchema(json, issues);
  if (!manifest) return { dir, issues };

  const svgPath = path.join(dir, manifest.svg_file);
  if (!existsSync(svgPath)) {
    issues.error('manifest.svg_missing', `${manifest.svg_file} is missing.`);
    return { dir, issues, manifest };
  }
  const svgBytes = readFileSync(svgPath);
  const svg = validateProfileSvg(svgBytes.toString('utf8'));
  issues.items.push(...svg.issues.items);
  if (svg.document) crossCheck(manifest, svg.document, svgBytes, path.basename(svgPath), issues);

  if (previousManifestPath) {
    const previous = validateManifestSchema(JSON.parse(readFileSync(previousManifestPath, 'utf8')), new IssueList());
    if (previous) compareWithPrevious(manifest, previous, issues);
    else issues.error('manifest.previous_invalid', 'The previous manifest is not a valid manifest.');
  }
  return svg.document ? { dir, issues, manifest, document: svg.document } : { dir, issues, manifest };
}

/** Accepts either one illustration folder or a folder of illustration folders. */
export function findIllustrationDirs(target: string): string[] {
  if (existsSync(path.join(target, 'manifest.json'))) return [target];
  return readdirSync(target, { withFileTypes: true })
    .filter((e) => e.isDirectory() && existsSync(path.join(target, e.name, 'manifest.json')))
    .map((e) => path.join(target, e.name))
    .sort();
}
