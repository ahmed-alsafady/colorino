/**
 * Reference implementation of the name rules (spec/name-pages-v1.md §2):
 * normalizing, checking and the blocklist. The apps implement the same rules
 * and pass the same fixtures in spec/fixtures/names/rules.json.
 */

export type NameScript = 'latin' | 'arabic';

export type NameCheck =
  | { ok: true; name: string; script: NameScript; letters: number }
  | { ok: false; code: NameErrorCode };

export type NameErrorCode =
  | 'name.empty'
  | 'name.invalid_character'
  | 'name.mixed_script'
  | 'name.bad_separator'
  | 'name.too_long'
  | 'name.blocked';

/** Most letters per name, by how many names the page holds (§2.2). */
export const MAX_LETTERS: Record<1 | 2, number> = { 1: 20, 2: 12 };

const SEPARATORS = new Set([' ', '-', "'"]);
const EXTRA_ARABIC = new Set([0x0671, 0x067e, 0x0686, 0x0698, 0x06a4, 0x06a9, 0x06af, 0x06cc]);

export function isLatinLetter(cp: number): boolean {
  if ((cp >= 0x41 && cp <= 0x5a) || (cp >= 0x61 && cp <= 0x7a)) return true;
  return cp >= 0xc0 && cp <= 0x24f && cp !== 0xd7 && cp !== 0xf7;
}

export function isArabicLetter(cp: number): boolean {
  return (cp >= 0x0621 && cp <= 0x063a) || (cp >= 0x0641 && cp <= 0x064a) || EXTRA_ARABIC.has(cp);
}

/** §2.1 steps 1–4 (no capitalising). */
function clean(input: string): string {
  return input
    .normalize('NFC')
    .replace(/[\u2019\u2018\u02BC\u02B9]/g, "'")
    .replace(/[\u2010\u2011\u2012\u2013\u2014]/g, '-')
    .replace(/[\u0640\u064B-\u065F\u0670]/g, '')
    .replace(/\s+/gu, ' ')
    .trim();
}

/** §2.1 step 5: upper-case the first letter of each word of a Latin name. */
function capitalise(name: string): string {
  let out = '';
  let start = true;
  for (const ch of name) {
    out += start && isLatinLetter(ch.codePointAt(0)!) ? ch.toUpperCase() : ch;
    start = ch === ' ' || ch === '-';
  }
  return out;
}

/** The match form of a word or name (§2.3). */
export function matchForm(text: string): string {
  return text
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/[\u0623\u0625\u0622\u0671]/g, '\u0627')
    .replace(/\u0629/g, '\u0647')
    .replace(/\u0649/g, '\u064A')
    .normalize('NFC');
}

/** True when the name, or any word of it, is on the blocklist (§2.3). */
export function isBlocked(name: string, blocklist: ReadonlySet<string>): boolean {
  const words = name.split(/[ \-']/).filter(Boolean);
  const whole = words.join('');
  return [whole, ...words].some((w) => blocklist.has(matchForm(w)));
}

/** Normalizes and checks one name for a page holding `names` names. */
export function checkName(input: string, names: 1 | 2, blocklist: ReadonlySet<string>): NameCheck {
  const cleaned = clean(input);
  if (cleaned.length === 0) return { ok: false, code: 'name.empty' };

  const chars = [...cleaned];
  let latin = 0;
  let arabic = 0;
  for (const ch of chars) {
    const cp = ch.codePointAt(0)!;
    if (isLatinLetter(cp)) latin++;
    else if (isArabicLetter(cp)) arabic++;
    else if (!SEPARATORS.has(ch)) return { ok: false, code: 'name.invalid_character' };
  }
  if (latin > 0 && arabic > 0) return { ok: false, code: 'name.mixed_script' };

  for (let i = 0; i < chars.length; i++) {
    if (!SEPARATORS.has(chars[i]!)) continue;
    if (i === 0 || i === chars.length - 1 || SEPARATORS.has(chars[i + 1]!)) return { ok: false, code: 'name.bad_separator' };
  }

  const letters = latin + arabic;
  if (letters > MAX_LETTERS[names]) return { ok: false, code: 'name.too_long' };

  const script: NameScript = arabic > 0 ? 'arabic' : 'latin';
  const name = script === 'latin' ? capitalise(cleaned) : cleaned;
  if (isBlocked(name, blocklist)) return { ok: false, code: 'name.blocked' };
  return { ok: true, name, script, letters };
}

/**
 * The two-line candidates of a name (§4): one per space (dropped) or hyphen
 * (kept at the end of the first line), in reading order.
 */
export function lineCandidates(name: string): string[][] {
  const out: string[][] = [[name]];
  const chars = [...name];
  chars.forEach((ch, i) => {
    if (ch === ' ') out.push([chars.slice(0, i).join(''), chars.slice(i + 1).join('')]);
    else if (ch === '-') out.push([chars.slice(0, i + 1).join(''), chars.slice(i + 1).join('')]);
  });
  return out;
}
