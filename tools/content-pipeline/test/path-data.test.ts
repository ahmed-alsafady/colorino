import { describe, expect, it } from 'vitest';
import { parseProfilePathData } from '../src/profile/path-data.js';

describe('parseProfilePathData', () => {
  it('parses absolute M L Q C Z into subpaths', () => {
    const r = parseProfilePathData('M 0 0 L 10 0 Q 10 10 5 10 C 2 10 0 5 0 0 Z M 1 1 L 2 1 L 2 2 Z');
    expect(r.issues).toEqual([]);
    expect(r.subpaths).toHaveLength(2);
    expect(r.subpaths[0]!.segments.map((s) => s.type)).toEqual(['L', 'Q', 'C']);
    expect(r.subpaths.every((s) => s.closed)).toBe(true);
    expect(r.pointCount).toBe(1 + 1 + 2 + 3 + 1 + 2);
  });

  it('accepts commas, missing spaces and signs as separators', () => {
    const r = parseProfilePathData('M0,0L10-5L-3.5.5Z');
    expect(r.issues).toEqual([]);
    expect(r.subpaths[0]!.segments).toEqual([
      { type: 'L', to: { x: 10, y: -5 } },
      { type: 'L', to: { x: -3.5, y: 0.5 } },
    ]);
  });

  it.each([
    ['m 0 0 l 1 0 l 0 1 z', 'path.command_not_allowed'],
    ['M 0 0 H 1 V 1 Z', 'path.command_not_allowed'],
    ['M 0 0 L 1 0 1 1 Z', 'path.implicit_command'],
    ['M 0 0 L 1.0001 0 L 1 1 Z', 'path.precision'],
    ['M 0 0 L 1e2 0 L 1 1 Z', 'path.exponent'],
    ['M 0 0 L 1 0 L 1 1', 'path.unclosed_subpath'],
    ['L 1 0 L 1 1 Z', 'path.must_start_with_move'],
    ['M 0 0 Z', 'path.empty_subpath'],
    ['M 0 0 L 1', 'path.syntax'],
    ['', 'path.empty'],
  ])('rejects %s with %s', (d, code) => {
    expect(parseProfilePathData(d).issues.map((i) => i.code)).toContain(code);
  });
});
