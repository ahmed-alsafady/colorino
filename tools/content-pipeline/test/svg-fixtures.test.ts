import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { validateProfileSvg } from '../src/profile/validate-svg.js';
import { fixture, readJson } from './helpers.js';

const cases = readJson<{ valid: string[]; invalid: Record<string, { code: string }> }>(fixture('svg', 'cases.json'));

describe('shared SVG fixtures (spec/fixtures/svg)', () => {
  it.each(cases.valid)('%s passes', (file) => {
    const result = validateProfileSvg(readFileSync(fixture('svg', file), 'utf8'));
    expect(result.issues.errors).toEqual([]);
    expect(result.document).toBeDefined();
  });

  it.each(Object.entries(cases.invalid))('%s is rejected with %o', (file, { code }) => {
    const result = validateProfileSvg(readFileSync(fixture('svg', file), 'utf8'));
    expect(result.issues.ok).toBe(false);
    expect(result.document).toBeUndefined();
    expect(result.issues.errors.map((e) => e.code)).toContain(code);
  });

  it('rejects files over 1 MB', () => {
    const big = readFileSync(fixture('svg', 'valid', 'minimal.svg'), 'utf8').replace('</svg>', `<desc>${'x'.repeat(1_100_000)}</desc></svg>`);
    expect(validateProfileSvg(big).issues.errors.map((e) => e.code)).toContain('file.too_large');
  });

  it('rejects more than 300 regions', () => {
    const regions = Array.from({ length: 301 }, (_, i) => `<path id="r${i}" fill-rule="nonzero" d="M 1 1 L 9 1 L 9 9 Z"/>`).join('');
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10" data-colorino-id="many" data-colorino-version="1"><g id="regions">${regions}</g><g id="lineart"/></svg>`;
    expect(validateProfileSvg(svg).issues.errors.map((e) => e.code)).toContain('svg.too_many_regions');
  });

  it('rejects more than 50,000 path points', () => {
    const segs = Array.from({ length: 50_001 }, (_, i) => `L ${(i % 9) + 1} ${(i % 7) + 1}`).join(' ');
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10" data-colorino-id="dense" data-colorino-version="1"><g id="regions"><path id="a" fill-rule="nonzero" d="M 0 0 ${segs} Z"/></g><g id="lineart"/></svg>`;
    expect(validateProfileSvg(svg).issues.errors.map((e) => e.code)).toContain('svg.too_many_points');
  });
});
