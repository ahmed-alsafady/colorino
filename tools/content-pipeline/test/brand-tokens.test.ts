import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { REPO_ROOT } from '../src/paths.js';
import { parseXml, type XmlElement } from '../src/xml/xml-tree.js';

const BRAND_DIR = path.join(REPO_ROOT, 'brand');
const tokens: any = JSON.parse(readFileSync(path.join(BRAND_DIR, 'tokens', 'colorino.tokens.json'), 'utf8'));

/** Follows a `{group.name}` reference to its `$value`, recursively. */
function resolve(value: unknown, seen: string[] = []): unknown {
  if (typeof value !== 'string' || !/^\{[^}]+\}$/.test(value)) return value;
  const ref = value.slice(1, -1);
  if (seen.includes(ref)) throw new Error(`reference cycle: ${[...seen, ref].join(' -> ')}`);
  let node: any = tokens;
  for (const key of ref.split('.')) {
    node = node?.[key];
    if (node === undefined) throw new Error(`unknown token reference ${value}`);
  }
  return resolve(node.$value ?? node, [...seen, ref]);
}

function luminance(hex: string): number {
  const channels = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  const [r, g, b] = channels.map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4)) as [number, number, number];
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x) as [number, number];
  return (hi + 0.05) / (lo + 0.05);
}

/** Every leaf `$value` under the color group, with its dotted path. */
function colorLeaves(node: any, prefix = 'color'): Array<[string, unknown]> {
  if (node && typeof node === 'object' && '$value' in node) return [[prefix, node.$value]];
  return Object.entries(node ?? {})
    .filter(([key]) => !key.startsWith('$'))
    .flatMap(([key, child]) => colorLeaves(child, `${prefix}.${key}`));
}

function walk(el: XmlElement, visit: (el: XmlElement) => void): void {
  visit(el);
  for (const child of el.children) walk(child, visit);
}

describe('brand tokens', () => {
  it('every color resolves to a #RRGGBB value', () => {
    const leaves = colorLeaves(tokens.color);
    expect(leaves.length).toBeGreaterThan(20);
    for (const [name, value] of leaves) {
      expect(resolve(value), name).toMatch(/^#[0-9A-F]{6}$/);
    }
  });

  const contrastPairs: Array<{ fg: string; bg: string; min: number; use: string }> = tokens.contrast.pairs;

  it.each(contrastPairs.map((p) => ({ ...p })))('meets contrast: $use', (pair) => {
    const fg = resolve(pair.fg) as string;
    const bg = resolve(pair.bg) as string;
    expect(contrast(fg, bg), `${pair.fg} on ${pair.bg}`).toBeGreaterThanOrEqual(pair.min);
  });

  it('typography uses only the three approved families and their shipped weights', () => {
    const families: Record<string, number[]> = {};
    for (const key of ['latin', 'arabicDisplay', 'arabicBody']) {
      families[tokens.font.family[key].$value] = tokens.font.weight[key].$value;
    }
    expect(Object.keys(families).sort()).toEqual(['Baloo Bhaijaan 2', 'Nunito', 'Tajawal']);
    for (const [role, spec] of Object.entries<any>(tokens.typography)) {
      if (role.startsWith('$')) continue;
      for (const script of ['latin', 'arabic']) {
        const family = resolve(spec[script].family) as string;
        expect(families[family], `${role}.${script}`).toBeDefined();
        expect(families[family], `${role}.${script} weight`).toContain(spec[script].weight);
      }
      expect(resolve(spec.latin.family), `${role} latin`).toBe('Nunito');
    }
    expect(resolve(tokens.typography.body.arabic.family)).toBe('Tajawal');
    expect(resolve(tokens.typography.title.arabic.family)).toBe('Baloo Bhaijaan 2');
  });

  it('child touch targets keep the ADR 004 minimum', () => {
    expect(tokens.touch.childTool.$value).toBeGreaterThanOrEqual(56);
    expect(tokens.touch.childPrimary.$value).toBeGreaterThanOrEqual(tokens.touch.childTool.$value);
  });

  it('large-window sizes only grow, and compact matches the touch minimums (ADR 015)', () => {
    const { compact, regular } = tokens.layout;
    expect(Object.keys(regular).sort()).toEqual(Object.keys(compact).sort());
    for (const key of Object.keys(compact)) {
      expect(regular[key].$value, key).toBeGreaterThanOrEqual(compact[key].$value);
    }
    expect(compact.childTool.$value).toBe(tokens.touch.childTool.$value);
    expect(compact.parentBadge.$value).toBe(tokens.touch.parentIOS.$value);
  });

  it('the iOS theme uses the layout token values (ADR 015)', () => {
    const theme = readFileSync(path.join(REPO_ROOT, 'ios', 'Colorino', 'Design', 'Theme.swift'), 'utf8');
    const block = (name: string) => theme.slice(theme.indexOf(`static let ${name} = Metrics(`)).split('\n        )')[0]!;
    const regular = block('regular');
    for (const key of ['childTool', 'parentBadge', 'gridMinimum', 'mascot', 'readableWidth', 'bookCard', 'pageWidth']) {
      expect(regular, key).toContain(`${key}: ${tokens.layout.regular[key].$value}`);
    }
    expect(regular).toContain(`width: ${tokens.layout.regular.shelfThumbnailWidth.$value},`);
    expect(regular).toContain(`width: ${tokens.layout.regular.heroThumbnailWidth.$value},`);
  });

  it('splash stays short and skippable, with only a few soft sound cues', () => {
    const s = tokens.splash;
    const end = (phase: any) => {
      const parts = Object.entries<any>(phase).flatMap(([key, value]) =>
        key === 'exit' ? [] : Array.isArray(value) ? value : [value],
      );
      return Math.max(...parts.map((p: any) => p.start + p.duration));
    };
    // The last movement ends at exit; then the finished logo holds briefly. Real time is timeline time × pace.
    expect(end(s.full)).toBe(s.full.exit.$value);
    expect(s.pace.$value).toBeGreaterThanOrEqual(1);
    expect(s.holdAfterEnd.$value).toBeGreaterThanOrEqual(100);
    expect(s.holdAfterEnd.$value).toBeLessThanOrEqual(300);
    expect(s.full.exit.$value * s.pace.$value + s.holdAfterEnd.$value).toBeLessThanOrEqual(s.maxFullBeforeExit.$value);
    expect(s.full.scribble.map((x: any) => x.region)).toEqual(['grape', 'tangerine', 'sunny']);
    const b = s.full.bounce;
    const lift = b.lift.map((k: any) => k.at);
    expect(lift).toEqual([...lift].sort((x: number, y: number) => x - y));
    expect(lift[0]).toBe(b.start);
    expect(b.lift[0].value).toBe(0);
    expect(b.lift.at(-1).value).toBe(0);
    expect(Math.max(...b.squashAt) + b.squash.at(-1).offset).toBeLessThanOrEqual(b.start + b.duration);
    expect(b.squash.at(-1)).toMatchObject({ scaleX: 1, scaleY: 1 });
    expect(s.everyLaunch.$value).toBe(true);
    expect(tokens.preferences.openingAnimation.$value).toBe(true);
    expect(s.short).toBeUndefined();
    expect(s.tapToSkip).toBe(true);
    // Splash sound: a few soft cues inside the show, none under Reduce Motion, never louder than normal.
    for (const variant of ['full'] as const) {
      for (const cue of s.sound[variant]) {
        expect(cue.at).toBeLessThan(s[variant].exit.$value);
        expect(cue.volume).toBeGreaterThan(0);
        expect(cue.volume).toBeLessThanOrEqual(1);
        expect(['scribble', 'boing', 'twinkle']).toContain(cue.effect);
        expect(existsSync(path.join(REPO_ROOT, 'ios/Colorino/Resources/Sounds', `${cue.effect}.wav`))).toBe(true);
      }
    }
    expect(s.sound.full.length).toBeLessThanOrEqual(4);
    expect(s.sound.still).toEqual([]);
    expect(tokens.preferences.soundEffectsEnabled.$value).toBe(true);
    expect(tokens.preferences.backgroundMusic.$value).toBe(false);
  });
});

describe('brand SVG masters', () => {
  const files = ['logo', 'app-icon', 'mascot'].flatMap((dir) =>
    readdirSync(path.join(BRAND_DIR, dir))
      .filter((f) => f.endsWith('.svg'))
      .map((f) => path.join(dir, f)),
  );

  it('exist', () => {
    expect(files.length).toBeGreaterThanOrEqual(15);
  });

  it.each(files)('%s is plain, self-contained SVG', (file) => {
    const root = parseXml(readFileSync(path.join(BRAND_DIR, file), 'utf8'));
    expect(root.name).toBe('svg');
    expect(root.attributes.viewBox).toMatch(/^0 0 \d+(\.\d+)? \d+(\.\d+)?$/);
    const names = new Set<string>();
    walk(root, (el) => {
      names.add(el.name);
      for (const [attr, value] of Object.entries(el.attributes ?? {})) {
        if (attr === 'xmlns') continue;
        expect(attr.startsWith('on'), `${file}: event handler ${attr}`).toBe(false);
        expect(String(value), `${file}: external reference in ${attr}`).not.toMatch(/url\(|https?:|javascript:/i);
      }
    });
    for (const banned of ['script', 'style', 'image', 'text', 'foreignObject', 'use']) {
      expect(names.has(banned), `${file} contains <${banned}>`).toBe(false);
    }
    expect(names.has('title'), `${file} has no <title>`).toBe(true);
  });
});
