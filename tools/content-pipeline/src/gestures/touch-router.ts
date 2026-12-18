/**
 * Reference touch router for the coloring canvas (spec/svg-profile-v1.md §9.1).
 * The apps implement the same rules natively; all three are checked against
 * spec/fixtures/gestures/touch-routing.json.
 */
export type TouchKind = 'finger' | 'pencil';

export type RouterAction =
  | { type: 'begin' | 'move' | 'end' | 'cancel'; touch: string }
  | { type: 'pinch' | 'pinch-move'; a: string; b: string }
  | { type: 'pinch-end' };

export const formatAction = (a: RouterAction): string => {
  switch (a.type) {
    case 'pinch':
    case 'pinch-move':
      return `${a.type} ${a.a} ${a.b}`;
    case 'pinch-end':
      return 'pinch-end';
    default:
      return `${a.type} ${a.touch}`;
  }
};

export interface RouterOptions {
  /** Seconds after the Pencil lifts during which one finger does not paint. */
  pencilGrace: number;
  /** The system "only draw with Apple Pencil" setting. */
  pencilOnly: boolean;
}

export class TouchRouter {
  private primary: string | undefined;
  private fingers: string[] = [];
  private ignored = new Set<string>();
  private pinching = false;
  private pencil: string | undefined;
  private pencilSeen = false;
  private pencilLiftedAt: number | undefined;

  constructor(private readonly options: RouterOptions) {}

  private fingersBlocked(time: number): boolean {
    if (!this.pencilSeen) return false;
    if (this.pencil !== undefined || this.options.pencilOnly) return true;
    return this.pencilLiftedAt !== undefined && time - this.pencilLiftedAt < this.options.pencilGrace;
  }

  private pair(): [string, string] | undefined {
    return this.fingers.length >= 2 ? [this.fingers[0]!, this.fingers[1]!] : undefined;
  }

  down(touch: string, kind: TouchKind, time: number): RouterAction[] {
    const out: RouterAction[] = [];
    if (kind === 'pencil') {
      if (this.pencil !== undefined) return out;
      this.pencil = touch;
      this.pencilSeen = true;
      if (this.pinching) {
        this.pinching = false;
        out.push({ type: 'pinch-end' });
      } else if (this.primary !== undefined) {
        out.push({ type: 'cancel', touch: this.primary });
      }
      for (const f of this.fingers) this.ignored.add(f);
      this.fingers = [];
      this.primary = touch;
      out.push({ type: 'begin', touch });
      return out;
    }
    if (this.pencil !== undefined) {
      this.ignored.add(touch);
      return out;
    }
    const blocked = this.fingersBlocked(time);
    this.fingers.push(touch);
    const pair = this.pair();
    if (pair) {
      if (!this.pinching) {
        if (this.primary !== undefined) out.push({ type: 'cancel', touch: this.primary });
        this.primary = undefined;
        this.pinching = true;
      }
      out.push({ type: 'pinch', a: pair[0], b: pair[1] });
    } else if (!this.pinching && !blocked) {
      this.primary = touch;
      out.push({ type: 'begin', touch });
    }
    return out;
  }

  move(touch: string, _time: number): RouterAction[] {
    if (this.pinching) {
      const pair = this.pair();
      return pair && this.fingers.includes(touch) ? [{ type: 'pinch-move', a: pair[0], b: pair[1] }] : [];
    }
    return touch === this.primary ? [{ type: 'move', touch }] : [];
  }

  up(touch: string, time: number): RouterAction[] {
    return this.lift(touch, time, 'end');
  }

  cancel(touch: string, time: number): RouterAction[] {
    return this.lift(touch, time, 'cancel');
  }

  private lift(touch: string, time: number, type: 'end' | 'cancel'): RouterAction[] {
    const out: RouterAction[] = [];
    if (touch === this.pencil) {
      this.pencil = undefined;
      this.pencilLiftedAt = time;
    }
    if (touch === this.primary) {
      out.push({ type, touch });
      this.primary = undefined;
    }
    this.ignored.delete(touch);
    const wasFinger = this.fingers.includes(touch);
    this.fingers = this.fingers.filter((f) => f !== touch);
    if (this.pinching && wasFinger) {
      const pair = this.pair();
      if (this.fingers.length === 0) {
        this.pinching = false;
        out.push({ type: 'pinch-end' });
      } else if (pair) {
        out.push({ type: 'pinch', a: pair[0], b: pair[1] });
      }
    }
    return out;
  }
}
