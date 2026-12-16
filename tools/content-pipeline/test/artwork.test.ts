import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { reconcile, validateArtwork, type Artwork, type CurrentIllustration } from '../src/artwork.js';
import { fixture, readJson } from './helpers.js';

const exp = readJson<any>(fixture('artwork', 'expectations.json'));
const load = (rel: string) => JSON.parse(readFileSync(fixture('artwork', rel), 'utf8'));

describe('artwork fixtures (spec/fixtures/artwork)', () => {
  it.each(exp.valid as string[])('%s is valid', (rel) => {
    expect(validateArtwork(load(rel)).errors).toEqual([]);
  });

  it.each(Object.entries(exp.invalid as Record<string, string>))('%s is rejected with %s', (rel, code) => {
    expect(validateArtwork(load(rel)).errors.map((e) => e.code)).toContain(code);
  });

  it.each(exp.corrupt as string[])('%s is not readable JSON', (rel) => {
    expect(() => load(rel)).toThrow();
  });

  it.each(Object.entries(exp.future as Record<string, string>))('%s is refused with %s', (rel, code) => {
    expect(validateArtwork(load(rel)).errors.map((e) => e.code)).toEqual([code]);
  });

  it('unknown fields survive a read-modify-write round trip', () => {
    const original = load(exp.unknown_fields_must_round_trip);
    const reconciled = reconcile(original as Artwork, {
      illustration_id: 'dinosaur_001',
      version: 1,
      view_box: [0, 0, 1200, 1600],
      region_ids: ['tail', 'body', 'belly', 'spots', 'feet', 'head', 'eyes'],
    });
    const written = JSON.parse(JSON.stringify(reconciled));
    expect(written.future_feature).toEqual(original.future_feature);
    expect(written.strokes[0].pressure).toEqual(original.strokes[0].pressure);
  });
});

describe('reconcile scenarios (spec/fixtures/artwork/reconcile)', () => {
  const { scenarios } = readJson<{ scenarios: Array<{ id: string; artwork: Artwork; current: CurrentIllustration; expected: Artwork }> }>(
    fixture('artwork', 'reconcile', 'scenarios.json'),
  );

  it.each(scenarios.map((s) => [s.id, s]))('%s', (_id, s) => {
    expect(validateArtwork(s.artwork).errors).toEqual([]);
    const result = reconcile(s.artwork, s.current);
    expect(result).toEqual(s.expected);
    expect(validateArtwork(result).errors).toEqual([]);
  });

  it('never loses a fill or stroke', () => {
    for (const s of scenarios) {
      const r = reconcile(s.artwork, s.current);
      const count = (a: Artwork) => a.strokes.length + a.orphaned.strokes.length;
      expect(count(r)).toBe(count(s.artwork));
      const before = new Set([...Object.keys(s.artwork.fills), ...Object.keys(s.artwork.orphaned.fills)]);
      const after = new Set([...Object.keys(r.fills), ...Object.keys(r.orphaned.fills)]);
      expect(after).toEqual(before);
    }
  });
});
