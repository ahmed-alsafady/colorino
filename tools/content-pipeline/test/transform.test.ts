import { describe, expect, it } from 'vitest';
import { apply, clampPan, fit, invert, pinch, viewMatrix, type Canvas, type ViewBox, type ViewState } from '../src/geometry/transform.js';
import { fixture, readJson } from './helpers.js';

const data = readJson<any>(fixture('transform', 'view_transform.json'));
const close = (a: number, b: number) => expect(a).toBeCloseTo(b, 6);

describe('view transform fixture', () => {
  it.each((data.fit as any[]).map((c, i): [number, any] => [i, c]))('fit case %i', (_i, c: any) => {
    const f = fit(c.canvas, c.view_box);
    close(f.scale, c.expected.scale);
    close(f.offsetX, c.expected.offset_x);
    close(f.offsetY, c.expected.offset_y);
  });

  it.each((data.matrix as any[]).map((c): [string, any] => [c.id, c]))('matrix %s', (_id, c: any) => {
    viewMatrix(c.canvas, c.view_box, c.view).forEach((v, i) => close(v, c.expected_matrix[i]));
  });

  it.each((data.pinch as any[]).map((c): [string, any] => [c.id, c]))('pinch %s', (_id, c: any) => {
    const v = pinch(c.canvas, c.view_box, c.start, c.factor, { x: c.anchor[0], y: c.anchor[1] });
    close(v.zoom, c.expected.zoom);
    close(v.panX, c.expected.panX);
    close(v.panY, c.expected.panY);
  });

  it.each((data.clamp as any[]).map((c): [string, any] => [c.id, c]))('clamp %s', (_id, c: any) => {
    const v = clampPan(c.canvas, c.view_box, c.view);
    close(v.panX, c.expected.panX);
    close(v.panY, c.expected.panY);
  });
});

describe('transform properties (hand-checked values)', () => {
  const phone: Canvas = { width: 360, height: 520 };
  const vb: ViewBox = { width: 1200, height: 1600 };

  it('fits a 1200×1600 page into a 360×520 canvas at 0.3 with 20 pt letterbox', () => {
    expect(fit(phone, vb)).toEqual({ scale: 0.3, offsetX: 0, offsetY: 20 });
  });

  it('a centred 2x pinch keeps the centre point still', () => {
    const v = pinch(phone, vb, { zoom: 1, panX: 0, panY: 0 }, 2, { x: 180, y: 260 });
    expect(v).toEqual({ zoom: 2, panX: -180, panY: -260 });
    const before = apply(viewMatrix(phone, vb, { zoom: 1, panX: 0, panY: 0 }), { x: 600, y: 800 });
    const after = apply(viewMatrix(phone, vb, v), { x: 600, y: 800 });
    expect(after).toEqual(before);
  });

  it('inverse maps every screen point back to the same SVG point', () => {
    const views: ViewState[] = [
      { zoom: 1, panX: 0, panY: 0 },
      { zoom: 3.7, panX: -512.25, panY: -800.5 },
      { zoom: 6, panX: -1620, panY: -2280 },
    ];
    for (const view of views) {
      const m = viewMatrix(phone, vb, view);
      const inv = invert(m);
      for (const p of [{ x: 0, y: 0 }, { x: 1200, y: 1600 }, { x: 333.3, y: 1234.5 }]) {
        const back = apply(inv, apply(m, p));
        close(back.x, p.x);
        close(back.y, p.y);
      }
    }
  });
});
