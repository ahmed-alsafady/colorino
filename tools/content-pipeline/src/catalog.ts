/**
 * Reference implementation of the catalog rules (spec/catalog-v1.md §2) and
 * page access (§3). The apps implement the same rules and pass the same
 * fixtures in spec/fixtures/catalog/.
 */

export interface LocalizedText {
  en: string;
  ar: string;
}

export interface CatalogSection {
  section_id: string;
  title: LocalizedText;
  icon: string;
}

export interface CatalogPack {
  pack_id: string;
  product_ids: { ios: string; android: string };
  title: LocalizedText;
  description: LocalizedText;
  color: string;
  sample?: boolean;
}

export interface CatalogBook {
  book_id: string;
  title: LocalizedText;
  color: string;
  section: string;
  style: 'classic' | 'modern';
  ages: [number, number];
  pack?: string;
  free_pages?: number;
  pages: string[];
}

export interface CatalogDocument {
  catalog_version: 1;
  sections: CatalogSection[];
  packs: CatalogPack[];
  books: CatalogBook[];
}

export type PageAccess = 'free' | 'owned' | 'preview' | 'locked';

export interface CatalogIssue {
  code: string;
  where: string;
}

/** Checks the consistency rules; an empty list means the catalog is valid. */
export function checkCatalog(c: CatalogDocument): CatalogIssue[] {
  const issues: CatalogIssue[] = [];
  const add = (code: string, where: string) => issues.push({ code, where });
  const dupes = (ids: string[], kind: string) => {
    const seen = new Set<string>();
    for (const id of ids) {
      if (seen.has(id)) add('catalog.duplicate_id', `${kind}:${id}`);
      seen.add(id);
    }
  };
  dupes(c.sections.map((s) => s.section_id), 'section');
  dupes(c.packs.map((p) => p.pack_id), 'pack');
  dupes(c.books.map((b) => b.book_id), 'book');
  dupes(c.books.flatMap((b) => b.pages), 'page');

  const sections = new Set(c.sections.map((s) => s.section_id));
  const packs = new Set(c.packs.map((p) => p.pack_id));
  for (const b of c.books) {
    if (!sections.has(b.section)) add('catalog.unknown_section', `book:${b.book_id}`);
    if (b.pack !== undefined && !packs.has(b.pack)) add('catalog.unknown_pack', `book:${b.book_id}`);
    if (b.ages[0] > b.ages[1]) add('catalog.bad_ages', `book:${b.book_id}`);
    if (b.free_pages !== undefined && (b.pack === undefined || b.free_pages >= b.pages.length)) {
      add('catalog.bad_free_pages', `book:${b.book_id}`);
    }
  }
  for (const s of c.sections) {
    if (!c.books.some((b) => b.section === s.section_id)) add('catalog.empty_section', `section:${s.section_id}`);
  }
  for (const p of c.packs) {
    if (!c.books.some((b) => b.pack === p.pack_id)) add('catalog.empty_pack', `pack:${p.pack_id}`);
  }
  for (const platform of ['ios', 'android'] as const) {
    const seen = new Set<string>();
    for (const p of c.packs) {
      const id = p.product_ids[platform];
      if (seen.has(id)) add('catalog.duplicate_product', `${platform}:${id}`);
      seen.add(id);
    }
  }
  return issues;
}

/** The access of every page, given the packs the device owns (§3). */
export function pageAccess(c: CatalogDocument, ownedPacks: Iterable<string>): Map<string, PageAccess> {
  const owned = new Set(ownedPacks);
  const out = new Map<string, PageAccess>();
  for (const b of c.books) {
    const free = b.free_pages ?? 1;
    b.pages.forEach((page, index) => {
      if (b.pack === undefined) out.set(page, 'free');
      else if (owned.has(b.pack)) out.set(page, 'owned');
      else if (index < free) out.set(page, 'preview');
      else out.set(page, 'locked');
    });
  }
  return out;
}

export const opensForColoring = (a: PageAccess): boolean => a !== 'locked';
