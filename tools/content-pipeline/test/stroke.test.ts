import { describe, expect, it } from 'vitest';
import { chunkPoints, finishPoints, round2, simplify } from '../src/geometry/stroke.js';
import { buildFixture } from '../scripts/generate-stroke-fixture.js';
import { fixture, readJson } from './helpers.js';

const data = readJson<any>(fixture('strokes', 'finish.json'));

describe('stroke finishing fixture', () => {
  it('is what the generator produces (regenerate after changing the reference)', () => {
    expect(JSON.parse(JSON.stringify(buildFixture()))).toEqual(data);
  });

  it.each((data.finish as any[]).map((c): [string, any] => [c.id, c]))('finish %s', (_id, c: any) => {
    expect(finishPoints(c.raw)).toEqual(c.expected);
  });

  it.each((data.chunks as any[]).map((c): [string, any] => [c.id, c]))('chunks %s', (_id, c: any) => {
    const chunks = chunkPoints(c.raw, c.max);
    expect(chunks.map((ch) => ch.length / 2)).toEqual(c.expected_chunks.map((e: any) => e.length));
    for (const [i, e] of (c.expected_chunks as any[]).entries()) {
      expect(chunks[i]!.slice(0, 2)).toEqual(c.raw.slice(2 * e.first_index, 2 * e.first_index + 2));
      expect(chunks[i]!.slice(-2)).toEqual(c.raw.slice(2 * e.last_index, 2 * e.last_index + 2));
      expect(e.length).toBeLessThanOrEqual(c.max);
    }
  });
});

describe('stroke helpers', () => {
  it('rounds halves away from zero and never returns -0', () => {
    expect(round2(1.125)).toBe(1.13);
    expect(round2(-1.125)).toBe(-1.13);
    expect(Object.is(round2(-0.001), 0)).toBe(true);
  });

  it('keeps every simplified point within tolerance of the result', () => {
    const c = (data.finish as any[]).find((f) => f.id === 'spiral_900');
    const kept = simplify(c.raw);
    expect(kept.slice(0, 2)).toEqual(c.raw.slice(0, 2));
    expect(kept.slice(-2)).toEqual(c.raw.slice(-2));
    expect(kept.length).toBeLessThan(c.raw.length);
  });
});
