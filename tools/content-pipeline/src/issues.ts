/**
 * Validation findings. Every finding has a stable machine-readable `code`
 * (listed in spec/svg-profile-v1.md, "Error codes") so tests on every
 * platform can assert on codes instead of on message text.
 */
export type Severity = 'error' | 'warning';

export interface Issue {
  code: string;
  severity: Severity;
  message: string;
  /** Element id or JSON pointer the finding refers to, when there is one. */
  where?: string;
}

export class IssueList {
  readonly items: Issue[] = [];

  error(code: string, message: string, where?: string): void {
    this.items.push(where === undefined ? { code, severity: 'error', message } : { code, severity: 'error', message, where });
  }

  warn(code: string, message: string, where?: string): void {
    this.items.push(where === undefined ? { code, severity: 'warning', message } : { code, severity: 'warning', message, where });
  }

  get errors(): Issue[] {
    return this.items.filter((i) => i.severity === 'error');
  }

  get warnings(): Issue[] {
    return this.items.filter((i) => i.severity === 'warning');
  }

  get ok(): boolean {
    return this.errors.length === 0;
  }
}
