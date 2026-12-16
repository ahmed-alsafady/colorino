import { readFileSync } from 'node:fs';
import path from 'node:path';
import { CONTENT_DIR, FIXTURE_DIR } from '../src/paths.js';
import { validateProfileSvg, type ProfileDocument } from '../src/profile/validate-svg.js';
import { buildHitRegion, type HitRegion } from '../src/geometry/hittest.js';

export const fixture = (...parts: string[]) => path.join(FIXTURE_DIR, ...parts);
export const readJson = <T = any>(file: string): T => JSON.parse(readFileSync(file, 'utf8')) as T;

export function loadIllustration(id: string): { doc: ProfileDocument; regions: HitRegion[] } {
  const result = validateProfileSvg(readFileSync(path.join(CONTENT_DIR, id, `${id}.svg`), 'utf8'));
  if (!result.document) throw new Error(`${id} did not parse: ${JSON.stringify(result.issues.errors)}`);
  return {
    doc: result.document,
    regions: result.document.regions.map((r) => buildHitRegion(r.id, r.fillRule, r.subpaths)),
  };
}
