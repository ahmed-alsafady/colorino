import { createHash } from 'node:crypto';
import { IssueList } from '../issues.js';
import { formatSchemaErrors, validator } from '../schemas.js';
import type { ProfileDocument } from '../profile/validate-svg.js';

export interface ManifestRegion {
  id: string;
  default_color: string;
  suggested_color?: string;
  label: { en: string; ar: string };
}

export interface Manifest {
  illustration_id: string;
  version: number;
  profile_version: 1;
  view_box: [0, 0, number, number];
  svg_file: string;
  svg_sha256: string;
  title: { en: string; ar: string };
  regions: ManifestRegion[];
  suggested_background?: string;
  retired_regions?: string[];
  geometry_compatible_with?: number[];
  license?: { owner: string; terms: string; notes?: string };
}

export function sha256Hex(bytes: Buffer | string): string {
  return createHash('sha256').update(bytes).digest('hex');
}

/** Checks the manifest against its JSON Schema. Returns the typed manifest when valid. */
export function validateManifestSchema(json: unknown, issues: IssueList): Manifest | null {
  const validate = validator('illustration-manifest-v1');
  if (!validate(json)) {
    for (const message of formatSchemaErrors(validate.errors)) issues.error('manifest.schema', message);
    return null;
  }
  const manifest = json as Manifest;
  const seen = new Set<string>();
  for (const region of manifest.regions) {
    if (seen.has(region.id)) issues.error('manifest.duplicate_region', `Region "${region.id}" is listed twice.`, region.id);
    seen.add(region.id);
  }
  return manifest;
}

/** Cross-checks a schema-valid manifest against the parsed SVG and its bytes. */
export function crossCheck(manifest: Manifest, doc: ProfileDocument, svgBytes: Buffer, svgFileName: string, issues: IssueList): void {
  if (manifest.svg_file !== svgFileName) {
    issues.error('manifest.svg_file_mismatch', `Manifest names "${manifest.svg_file}" but the file is "${svgFileName}".`);
  }
  if (manifest.illustration_id !== doc.illustrationId) {
    issues.error('manifest.id_mismatch', `Manifest id "${manifest.illustration_id}" differs from SVG id "${doc.illustrationId}".`);
  }
  if (manifest.version !== doc.version) {
    issues.error('manifest.version_mismatch', `Manifest version ${manifest.version} differs from SVG version ${doc.version}.`);
  }
  const [, , w, h] = manifest.view_box;
  if (w !== doc.viewBox.width || h !== doc.viewBox.height) {
    issues.error('manifest.view_box_mismatch', `Manifest view_box differs from the SVG viewBox.`);
  }
  const actual = sha256Hex(svgBytes);
  if (manifest.svg_sha256 !== actual) {
    issues.error('manifest.sha256_mismatch', `svg_sha256 does not match the file (actual ${actual}).`);
  }
  const svgIds = doc.regions.map((r) => r.id);
  const manifestIds = manifest.regions.map((r) => r.id);
  for (const id of svgIds) {
    if (!manifestIds.includes(id)) issues.error('manifest.region_missing_in_manifest', `SVG region "${id}" is not in the manifest.`, id);
  }
  for (const id of manifestIds) {
    if (!svgIds.includes(id)) issues.error('manifest.region_missing_in_svg', `Manifest region "${id}" is not in the SVG.`, id);
  }
  const shared = svgIds.filter((id) => manifestIds.includes(id));
  const manifestOrder = manifestIds.filter((id) => svgIds.includes(id));
  if (shared.join(',') !== manifestOrder.join(',')) {
    issues.warn('manifest.region_order', 'Manifest regions are not in SVG paint order.');
  }
  for (const id of manifest.retired_regions ?? []) {
    if (svgIds.includes(id)) issues.error('manifest.retired_region_present', `Retired region "${id}" is still in the SVG.`, id);
  }
  checkSuggestions(manifest, issues);
}

/** Color ideas (spec §13.1): all regions or none, so the colored preview has no blank parts. */
export function checkSuggestions(manifest: Manifest, issues: IssueList): void {
  const missing = manifest.regions.filter((r) => r.suggested_color === undefined).map((r) => r.id);
  const hasAny = missing.length < manifest.regions.length || manifest.suggested_background !== undefined;
  if (hasAny && missing.length > 0) {
    issues.warn(
      'manifest.suggestions_incomplete',
      `Some regions have a suggested color and these do not: ${missing.join(', ')}. The preview leaves them white.`,
    );
  }
}

/** Compares with the previously published manifest of the same illustration. */
export function compareWithPrevious(current: Manifest, previous: Manifest, issues: IssueList): void {
  if (previous.illustration_id !== current.illustration_id) {
    issues.error('manifest.id_mismatch', 'The previous manifest belongs to a different illustration.');
    return;
  }
  if (previous.svg_sha256 !== current.svg_sha256 && current.version <= previous.version) {
    issues.error('manifest.version_not_incremented', `The SVG changed but version ${current.version} is not greater than ${previous.version}.`);
  }
  const currentIds = new Set(current.regions.map((r) => r.id));
  const retired = new Set(current.retired_regions ?? []);
  for (const region of previous.regions) {
    if (!currentIds.has(region.id) && !retired.has(region.id)) {
      issues.error('manifest.region_removed', `Region "${region.id}" disappeared without being listed in retired_regions.`, region.id);
    }
  }
}
