import { describe, expect, it } from 'vitest';
import { checkCatalog, pageAccess, type CatalogDocument } from '../src/catalog.js';
import { validator } from '../src/schemas.js';
import { fixture, readJson } from './helpers.js';

interface AccessFixture {
  catalog: CatalogDocument;
  cases: Array<{ name: string; owned_packs: string[]; expect: Record<string, string> }>;
}

interface InvalidFixture {
  cases: Array<{ name: string; patch: Record<string, unknown>; expect: string[] }>;
}

const access = readJson<AccessFixture>(fixture('catalog', 'access.json'));
const invalid = readJson<InvalidFixture>(fixture('catalog', 'invalid.json'));

function applyPatch(doc: unknown, patch: Record<string, unknown>): unknown {
  const copy = structuredClone(doc) as Record<string, unknown>;
  for (const [pointer, value] of Object.entries(patch)) {
    const parts = pointer.split('/').slice(1);
    let node = copy as Record<string, unknown>;
    for (const p of parts.slice(0, -1)) node = node[p] as Record<string, unknown>;
    node[parts[parts.length - 1]!] = value;
  }
  return copy;
}

describe('catalog fixtures (spec/fixtures/catalog)', () => {
  it('the base catalog matches the schema and is consistent', () => {
    const validate = validator('catalog-v1');
    expect(validate(access.catalog), JSON.stringify(validate.errors)).toBe(true);
    expect(checkCatalog(access.catalog)).toEqual([]);
  });

  for (const c of access.cases) {
    it(`access: ${c.name}`, () => {
      const got = Object.fromEntries(pageAccess(access.catalog, c.owned_packs));
      expect(got).toEqual(c.expect);
    });
  }

  for (const c of invalid.cases) {
    it(`rules: ${c.name}`, () => {
      const doc = applyPatch(access.catalog, c.patch) as CatalogDocument;
      const validate = validator('catalog-v1');
      expect(validate(doc), JSON.stringify(validate.errors)).toBe(true);
      const codes = [...new Set(checkCatalog(doc).map((i) => i.code))].sort();
      expect(codes).toEqual(c.expect);
    });
  }
});
