import Foundation

/// Text in both app languages.
public struct LocalizedText: Codable, Hashable, Sendable {
    public let en: String
    public let ar: String

    public init(en: String, ar: String) {
        self.en = en
        self.ar = ar
    }

    public func text(for languageCode: String) -> String {
        languageCode == "ar" ? ar : en
    }
}

/// The catalog file (spec/catalog-v1.md §1, spec/schemas/catalog-v1.schema.json).
public struct CatalogDocument: Codable, Hashable, Sendable {
    public struct Section: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let title: LocalizedText
        /// `paw`, `leaf`, `wheel`, `shapes` or `compass`; each app maps it to a symbol.
        public let icon: String

        enum CodingKeys: String, CodingKey {
            case id = "section_id", title, icon
        }
    }

    public struct Pack: Codable, Hashable, Sendable, Identifiable {
        public struct ProductIDs: Codable, Hashable, Sendable {
            public let ios: String
            public let android: String
        }

        public let id: String
        public let productIDs: ProductIDs
        public let title: LocalizedText
        public let description: LocalizedText
        public let color: String
        /// Placeholder pages while the repository is public (ADR 013).
        public let sample: Bool?

        enum CodingKeys: String, CodingKey {
            case id = "pack_id", productIDs = "product_ids", title, description, color, sample
        }
    }

    public enum Style: String, Codable, Hashable, Sendable, CaseIterable {
        case classic, modern
    }

    public struct Book: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let title: LocalizedText
        public let color: String
        public let section: String
        public let style: Style
        /// `[min, max]` years.
        public let ages: [Int]
        public let pack: String?
        public let freePages: Int?
        public let pages: [String]

        enum CodingKeys: String, CodingKey {
            case id = "book_id", title, color, section, style, ages, pack, freePages = "free_pages", pages
        }

        public var minAge: Int { ages.first ?? 2 }
        public var maxAge: Int { ages.count > 1 ? ages[1] : 10 }
    }

    public let catalogVersion: Int
    public let sections: [Section]
    public let packs: [Pack]
    public let books: [Book]

    enum CodingKeys: String, CodingKey {
        case catalogVersion = "catalog_version", sections, packs, books
    }

    public static func decode(_ data: Data) throws -> CatalogDocument {
        try JSONDecoder().decode(CatalogDocument.self, from: data)
    }
}
