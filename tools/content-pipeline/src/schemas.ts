import { readFileSync } from 'node:fs';
import path from 'node:path';
import { Ajv2020, type ErrorObject, type ValidateFunction } from 'ajv/dist/2020.js';
import addFormatsModule from 'ajv-formats';
import { SCHEMA_DIR } from './paths.js';

// ajv-formats ships CommonJS; normalise the default export under NodeNext.
const addFormats = (addFormatsModule as unknown as { default?: typeof addFormatsModule }).default ?? addFormatsModule;

export type SchemaName = 'illustration-manifest-v1' | 'artwork-v1' | 'stroke-v1' | 'catalog-v1' | 'name-template-v1' | 'free-names-v1' | 'trace-page-v1' | 'trace-pages-v1' | 'drawing-v1';

let ajv: Ajv2020 | undefined;

function instance(): Ajv2020 {
  if (ajv) return ajv;
  ajv = new Ajv2020({ allErrors: true, strict: true, strictRequired: false, allowUnionTypes: true });
  (addFormats as unknown as (a: Ajv2020) => void)(ajv);
  for (const name of ['stroke-v1', 'artwork-v1', 'illustration-manifest-v1', 'catalog-v1', 'name-template-v1', 'free-names-v1', 'trace-page-v1', 'trace-pages-v1', 'drawing-v1'] as const) {
    const schema = JSON.parse(readFileSync(path.join(SCHEMA_DIR, `${name}.schema.json`), 'utf8'));
    ajv.addSchema(schema, `${name}.schema.json`);
  }
  return ajv;
}

export function validator(name: SchemaName): ValidateFunction {
  const fn = instance().getSchema(`${name}.schema.json`);
  if (!fn) throw new Error(`Schema ${name} not found.`);
  return fn;
}

export function formatSchemaErrors(errors: ErrorObject[] | null | undefined): string[] {
  return (errors ?? []).map((e) => `${e.instancePath || '/'} ${e.message ?? 'is invalid'}`);
}
