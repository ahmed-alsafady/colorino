import { IssueList } from './issues.js';
import { PROFILE } from './profile/rules.js';
import { formatSchemaErrors, validator } from './schemas.js';

/**
 * Reference behaviour for saved artwork (spec/artwork-format-v1.md). The
 * mobile apps implement the same rules natively and run the same fixtures.
 */
export interface Stroke {
  id: string;
  tool: 'brush' | 'eraser';
  region_id: string;
  color: string | null;
  width: number;
  points: number[];
  [extra: string]: unknown;
}

export interface Artwork {
  schema_version: 1;
  artwork_id: string;
  illustration_id: string;
  illustration_version: number;
  view_box: [0, 0, number, number];
  created_at: string;
  updated_at: string;
  fills: Record<string, string>;
  strokes: Stroke[];
  orphaned: { fills: Record<string, string>; strokes: Stroke[]; [extra: string]: unknown };
  strokes_need_review?: boolean;
  [extra: string]: unknown;
}

export interface CurrentIllustration {
  illustration_id: string;
  version: number;
  view_box: [0, 0, number, number];
  region_ids: string[];
  geometry_compatible_with?: number[];
}

export const SUPPORTED_SCHEMA_VERSION = 1;

/** Schema plus the rules JSON Schema cannot express. */
export function validateArtwork(json: unknown): IssueList {
  const issues = new IssueList();
  if (typeof json === 'object' && json !== null && 'schema_version' in json) {
    const v = (json as { schema_version: unknown }).schema_version;
    if (typeof v === 'number' && v > SUPPORTED_SCHEMA_VERSION) {
      issues.error('artwork.newer_schema', `schema_version ${v} is newer than this app supports; do not open or overwrite it.`);
      return issues;
    }
  }
  const validate = validator('artwork-v1');
  if (!validate(json)) {
    for (const message of formatSchemaErrors(validate.errors)) issues.error('artwork.schema', message);
    return issues;
  }
  const artwork = json as Artwork;
  const ids = new Set<string>();
  for (const [i, stroke] of [...artwork.strokes, ...artwork.orphaned.strokes].entries()) {
    if (stroke.points.length % 2 !== 0) issues.error('artwork.points_odd', 'points must hold x,y pairs (even length).', `stroke ${i}`);
    if (ids.has(stroke.id)) issues.error('artwork.duplicate_stroke_id', `Stroke id ${stroke.id} appears twice.`, `stroke ${i}`);
    ids.add(stroke.id);
  }
  return issues;
}

const sameViewBox = (a: number[], b: number[]) => a.length === b.length && a.every((v, i) => v === b[i]);

/**
 * Reconciles saved artwork with the illustration version installed now.
 * Fills and strokes for regions that no longer exist move to `orphaned`;
 * orphaned data whose region exists again comes back. Nothing is deleted.
 */
export function reconcile(artwork: Artwork, current: CurrentIllustration): Artwork {
  if (artwork.illustration_id !== current.illustration_id) {
    throw new Error(`Artwork belongs to ${artwork.illustration_id}, not ${current.illustration_id}.`);
  }
  // The page background always exists (spec/svg-profile-v1.md §8.1).
  const exists = new Set([...current.region_ids, PROFILE.backgroundId]);
  const fills: Record<string, string> = {};
  const orphanedFills: Record<string, string> = {};
  // Live fills win over orphaned ones for the same region.
  for (const [id, color] of Object.entries({ ...artwork.orphaned.fills, ...artwork.fills })) {
    (exists.has(id) ? fills : orphanedFills)[id] = color;
  }
  const strokes: Stroke[] = [];
  const orphanedStrokes: Stroke[] = [];
  // Orphaned strokes were drawn before the current ones, so they come first.
  for (const stroke of [...artwork.orphaned.strokes, ...artwork.strokes]) {
    (exists.has(stroke.region_id) ? strokes : orphanedStrokes).push(stroke);
  }

  const result: Artwork = {
    ...artwork,
    illustration_version: current.version,
    fills,
    strokes,
    orphaned: { ...artwork.orphaned, fills: orphanedFills, strokes: orphanedStrokes },
  };
  if (!sameViewBox(artwork.view_box, current.view_box)) {
    const compatible = current.geometry_compatible_with?.includes(artwork.illustration_version) ?? false;
    if (compatible) {
      result.view_box = current.view_box;
      result.strokes_need_review = false;
    } else {
      result.strokes_need_review = true;
    }
  }
  return result;
}
