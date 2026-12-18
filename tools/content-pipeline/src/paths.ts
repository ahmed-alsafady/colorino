import { fileURLToPath } from 'node:url';
import path from 'node:path';

const here = path.dirname(fileURLToPath(import.meta.url));

/** Repository root (tools/content-pipeline/src -> ../../..). */
export const REPO_ROOT = path.resolve(here, '..', '..', '..');
export const SPEC_DIR = path.join(REPO_ROOT, 'spec');
export const SCHEMA_DIR = path.join(SPEC_DIR, 'schemas');
export const FIXTURE_DIR = path.join(SPEC_DIR, 'fixtures');
export const CONTENT_DIR = path.join(REPO_ROOT, 'content', 'illustrations');
/** Trace-the-dots pages (spec/trace-pages-v1.md). */
export const TRACE_DIR = path.join(REPO_ROOT, 'content', 'trace');
