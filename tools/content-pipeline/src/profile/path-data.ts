import type { Point, Segment, Subpath } from '../geometry/types.js';
import { PROFILE } from './rules.js';

export interface PathIssue {
  code: string;
  message: string;
}

export interface PathParseResult {
  subpaths: Subpath[];
  issues: PathIssue[];
  /** Number of coordinate pairs in the data, used for the file-wide point limit. */
  pointCount: number;
}

const ARITY: Record<string, number> = { M: 2, L: 2, Q: 4, C: 6, Z: 0 };
const NUMBER = /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/;

type Token = { kind: 'cmd'; value: string } | { kind: 'num'; value: number; raw: string };

function tokenize(d: string, issues: PathIssue[]): Token[] | null {
  const tokens: Token[] = [];
  // Numbers may be glued to a following sign ("10-5") as SVG allows; split on
  // separators and command letters first, then on embedded signs.
  const re = /([A-Za-z])|([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)|([\s,]+)|(.)/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(d)) !== null) {
    const [, letter, num, , other] = m;
    if (letter !== undefined) {
      tokens.push({ kind: 'cmd', value: letter });
    } else if (num !== undefined) {
      if (/[eE]/.test(num)) {
        issues.push({ code: 'path.exponent', message: `Number "${num}" uses exponent notation; write plain decimals.` });
        return null;
      }
      if (!NUMBER.test(num)) {
        issues.push({ code: 'path.syntax', message: `Invalid number "${num}".` });
        return null;
      }
      const dot = num.indexOf('.');
      if (dot >= 0 && num.length - dot - 1 > PROFILE.maxDecimals) {
        issues.push({ code: 'path.precision', message: `Number "${num}" has more than ${PROFILE.maxDecimals} decimals.` });
        return null;
      }
      tokens.push({ kind: 'num', value: Number(num), raw: num });
    } else if (other !== undefined) {
      issues.push({ code: 'path.syntax', message: `Unexpected character "${other}" in path data.` });
      return null;
    }
  }
  return tokens;
}

/**
 * Parses path data under the profile's strict rules: absolute M, L, Q, C, Z
 * only, every segment with its own command letter, plain decimals with at
 * most three decimal places, and every subpath closed with Z.
 */
export function parseProfilePathData(d: string): PathParseResult {
  const issues: PathIssue[] = [];
  const tokens = tokenize(d, issues);
  const subpaths: Subpath[] = [];
  let pointCount = 0;
  if (!tokens) return { subpaths, issues, pointCount };
  if (tokens.length === 0) {
    issues.push({ code: 'path.empty', message: 'Path data is empty.' });
    return { subpaths, issues, pointCount };
  }

  let current: Subpath | null = null;
  let i = 0;
  while (i < tokens.length) {
    const token = tokens[i]!;
    if (token.kind !== 'cmd') {
      issues.push({
        code: 'path.implicit_command',
        message: 'Every segment must start with its own command letter (no implicit repetition).',
      });
      return { subpaths, issues, pointCount };
    }
    const cmd = token.value;
    if (!(cmd in ARITY)) {
      issues.push({
        code: 'path.command_not_allowed',
        message: `Path command "${cmd}" is not allowed; only absolute M, L, Q, C and Z are.`,
      });
      return { subpaths, issues, pointCount };
    }
    const arity = ARITY[cmd]!;
    const nums: number[] = [];
    for (let k = 1; k <= arity; k++) {
      const t = tokens[i + k];
      if (!t || t.kind !== 'num') {
        issues.push({ code: 'path.syntax', message: `Command "${cmd}" needs ${arity} numbers.` });
        return { subpaths, issues, pointCount };
      }
      nums.push(t.value);
    }
    i += arity + 1;
    const pt = (k: number): Point => ({ x: nums[k]!, y: nums[k + 1]! });

    if (cmd === 'M') {
      if (current && !current.closed) {
        issues.push({ code: 'path.unclosed_subpath', message: 'Every subpath must be closed with Z before the next M.' });
      }
      if (current && current.segments.length === 0) {
        issues.push({ code: 'path.empty_subpath', message: 'A subpath has no segments.' });
      }
      current = { start: pt(0), segments: [], closed: false };
      subpaths.push(current);
      pointCount += 1;
      continue;
    }
    if (!current) {
      issues.push({ code: 'path.must_start_with_move', message: 'Path data must start with M.' });
      return { subpaths, issues, pointCount };
    }
    if (current.closed) {
      issues.push({ code: 'path.must_start_with_move', message: 'A command after Z must be M.' });
      return { subpaths, issues, pointCount };
    }
    if (cmd === 'Z') {
      if (current.segments.length === 0) {
        issues.push({ code: 'path.empty_subpath', message: 'A subpath has no segments.' });
      }
      current.closed = true;
      continue;
    }
    let seg: Segment;
    if (cmd === 'L') seg = { type: 'L', to: pt(0) };
    else if (cmd === 'Q') seg = { type: 'Q', c: pt(0), to: pt(2) };
    else seg = { type: 'C', c1: pt(0), c2: pt(2), to: pt(4) };
    current.segments.push(seg);
    pointCount += arity / 2;
  }
  if (current && !current.closed) {
    issues.push({ code: 'path.unclosed_subpath', message: 'Every subpath must be closed with Z.' });
  }
  return { subpaths, issues, pointCount };
}
