import { describe, expect, it } from 'vitest';
import { checkpoints, coveredCount, dots, isTraced, numberPositions, type GuideLine, type XY } from '../src/trace/trace.js';
import { checkTraceContent } from '../src/trace/validate-trace.js';
import { fixture, readJson } from './helpers.js';

interface GuidesFixture {
  dots: Array<{ name: string; line: GuideLine; dots: XY[]; checkpoints: number }>;
  numbers: { lines: GuideLine[]; positions: XY[] };
  coverage: { line: GuideLine; cases: Array<{ name: string; strokes: XY[][]; covered: number; total: number; traced: boolean }> };
}

const fx = readJson<GuidesFixture>(fixture('trace', 'guides.json'));

function expectClose(actual: XY[], expected: XY[]): void {
  expect(actual.length).toBe(expected.length);
  actual.forEach((p, i) => {
    expect(Math.abs(p[0] - expected[i]![0])).toBeLessThan(1e-6);
    expect(Math.abs(p[1] - expected[i]![1])).toBeLessThan(1e-6);
  });
}

describe('trace guides (spec/fixtures/trace/guides.json)', () => {
  for (const c of fx.dots) {
    it(`dots: ${c.name}`, () => {
      expectClose(dots(c.line), c.dots);
      expect(checkpoints(c.line).length).toBe(c.checkpoints);
    });
  }

  it('number positions', () => {
    expectClose(numberPositions(fx.numbers.lines), fx.numbers.positions);
  });

  for (const c of fx.coverage.cases) {
    it(`coverage: ${c.name}`, () => {
      expect(coveredCount(fx.coverage.line, c.strokes)).toEqual({ covered: c.covered, total: c.total });
      expect(isTraced(fx.coverage.line, c.strokes)).toBe(c.traced);
    });
  }

  it('starts on the first point and never puts two dots on the start of a closed line', () => {
    const square: GuideLine = { closed: true, points: [[0, 0], [100, 0], [100, 100], [0, 100]] };
    const d = dots(square);
    expect(d[0]).toEqual([0, 0]);
    expect(d.length).toBe(10);
  });
});

describe('trace content (content/trace)', () => {
  it('passes every check', () => {
    const problems = checkTraceContent().flatMap((r) => r.issues.map((i) => `${r.name}: ${i.code} ${i.where}`));
    expect(problems).toEqual([]);
  });
});
