import Foundation

/// A broken consistency rule (spec/catalog-v1.md §2).
public struct CatalogIssue: Hashable, Sendable, CustomStringConvertible {
    public let code: String
    public let location: String

    public var description: String { "\(code) [\(location)]" }
}

/// How a child may use a page (spec/catalog-v1.md §3).
public enum PageAccess: String, Hashable, Sendable {
    case free, owned, preview, locked

    /// Free, owned and preview pages open for coloring, printing and sharing.
    public var opens: Bool { self != .locked }
}

extension CatalogDocument {
    /// Checks the consistency rules; an empty list means the catalog is valid.
    public func issues() -> [CatalogIssue] {
        var out: [CatalogIssue] = []
        func add(_ code: String, _ location: String) { out.append(CatalogIssue(code: "catalog.\(code)", location: location)) }
        func duplicates(_ ids: [String], _ kind: String) {
            var seen = Set<String>()
            for id in ids {
                if !seen.insert(id).inserted { add("duplicate_id", "\(kind):\(id)") }
            }
        }
        if catalogVersion != 1 { add("unsupported_version", "catalog_version") }
        duplicates(sections.map(\.id), "section")
        duplicates(packs.map(\.id), "pack")
        duplicates(books.map(\.id), "book")
        duplicates(books.flatMap(\.pages), "page")

        let sectionIDs = Set(sections.map(\.id))
        let packIDs = Set(packs.map(\.id))
        for book in books {
            if !sectionIDs.contains(book.section) { add("unknown_section", "book:\(book.id)") }
            if let pack = book.pack, !packIDs.contains(pack) { add("unknown_pack", "book:\(book.id)") }
            if book.ages.count != 2 || book.minAge > book.maxAge { add("bad_ages", "book:\(book.id)") }
            if let free = book.freePages, book.pack == nil || free >= book.pages.count || free < 0 {
                add("bad_free_pages", "book:\(book.id)")
            }
        }
        for section in sections where !books.contains(where: { $0.section == section.id }) {
            add("empty_section", "section:\(section.id)")
        }
        for pack in packs where !books.contains(where: { $0.pack == pack.id }) {
            add("empty_pack", "pack:\(pack.id)")
        }
        for (platform, id) in [("ios", \Pack.ProductIDs.ios), ("android", \Pack.ProductIDs.android)] {
            var seen = Set<String>()
            for pack in packs where !seen.insert(pack.productIDs[keyPath: id]).inserted {
                add("duplicate_product", "\(platform):\(pack.productIDs[keyPath: id])")
            }
        }
        return out
    }

    /// The access of every page, given the packs the device owns.
    public func pageAccess(ownedPacks: Set<String>) -> [String: PageAccess] {
        var out: [String: PageAccess] = [:]
        for book in books {
            let free = book.freePages ?? 1
            for (index, page) in book.pages.enumerated() {
                if let pack = book.pack {
                    if ownedPacks.contains(pack) {
                        out[page] = .owned
                    } else {
                        out[page] = index < free ? .preview : .locked
                    }
                } else {
                    out[page] = .free
                }
            }
        }
        return out
    }

    /// The pack whose iOS product id is `productID`.
    public func pack(forProductID productID: String) -> Pack? {
        packs.first { $0.productIDs.ios == productID }
    }
}
