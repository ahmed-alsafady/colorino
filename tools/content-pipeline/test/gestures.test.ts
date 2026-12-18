import { describe, expect, it } from 'vitest';
import { formatAction, TouchRouter, type RouterAction, type TouchKind } from '../src/gestures/touch-router.js';
import { fixture, readJson } from './helpers.js';

const data = readJson<any>(fixture('gestures', 'touch-routing.json'));

describe('touch routing fixture (spec §9.1)', () => {
  it.each((data.cases as any[]).map((c): [string, any] => [c.id, c]))('%s', (_id, c: any) => {
    const router = new TouchRouter({ pencilGrace: data.pencil_grace, pencilOnly: c.pencil_only ?? false });
    const actions: RouterAction[] = [];
    for (const event of c.events as any[]) {
      const [type, touch] = event as [string, string];
      switch (type) {
        case 'down':
          actions.push(...router.down(touch, event[2] as TouchKind, event[3] as number));
          break;
        case 'move':
          actions.push(...router.move(touch, event[2] as number));
          break;
        case 'up':
          actions.push(...router.up(touch, event[2] as number));
          break;
        case 'cancel':
          actions.push(...router.cancel(touch, event[2] as number));
          break;
        default:
          throw new Error(`unknown event ${type}`);
      }
    }
    expect(actions.map(formatAction)).toEqual(c.actions);
  });

  it('has unique case ids', () => {
    const ids = (data.cases as any[]).map((c) => c.id);
    expect(new Set(ids).size).toBe(ids.length);
  });
});
