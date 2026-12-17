import ContentCatalog
import Foundation
import Testing

/// Shared fixtures in spec/fixtures/catalog (spec/catalog-v1.md).
enum CatalogFixtures {
    static let folder: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // ContentCatalogTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root
        .appendingPathComponent("spec/fixtures/catalog")

    static func object(_ name: String) throws -> [String: Any] {
        let data = try Data(contentsOf: folder.appendingPathComponent(name))
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return object
    }

    /// Sets `value` at a JSON pointer such as `/books/1/pages/0`.
    static func patched(_ root: Any, pointer: String, value: Any) -> Any {
        let parts = pointer.split(separator: "/").map(String.init)
        func set(_ node: Any, _ path: ArraySlice<String>) -> Any {
            guard let key = path.first else { return value }
            if var array = node as? [Any], let index = Int(key) {
                array[index] = set(array[index], path.dropFirst())
                return array
            }
            var dict = node as? [String: Any] ?? [:]
            dict[key] = set(dict[key] as Any, path.dropFirst())
            return dict
        }
        return set(root, parts[...])
    }

    static func decode(_ json: Any) throws -> CatalogDocument {
        try CatalogDocument.decode(JSONSerialization.data(withJSONObject: json))
    }
}

@Suite("Catalog fixtures (spec/fixtures/catalog)")
struct CatalogFixtureTests {
    @Test func baseCatalogIsValid() throws {
        let access = try CatalogFixtures.object("access.json")
        let catalog = try CatalogFixtures.decode(try #require(access["catalog"]))
        #expect(catalog.issues().isEmpty)
    }

    @Test func pageAccessCases() throws {
        let access = try CatalogFixtures.object("access.json")
        let catalog = try CatalogFixtures.decode(try #require(access["catalog"]))
        let cases = try #require(access["cases"] as? [[String: Any]])
        #expect(cases.count >= 3)
        for c in cases {
            let name = c["name"] as? String ?? "?"
            let owned = Set(c["owned_packs"] as? [String] ?? [])
            let expected = try #require(c["expect"] as? [String: String])
            let got = catalog.pageAccess(ownedPacks: owned).mapValues(\.rawValue)
            #expect(got == expected, "\(name)")
        }
    }

    @Test func consistencyRuleCases() throws {
        let access = try CatalogFixtures.object("access.json")
        let base = try #require(access["catalog"])
        let invalid = try CatalogFixtures.object("invalid.json")
        let cases = try #require(invalid["cases"] as? [[String: Any]])
        #expect(cases.count >= 10)
        for c in cases {
            let name = c["name"] as? String ?? "?"
            let patch = try #require(c["patch"] as? [String: Any])
            var json = base
            for (pointer, value) in patch {
                json = CatalogFixtures.patched(json, pointer: pointer, value: value)
            }
            let catalog = try CatalogFixtures.decode(json)
            let codes = Set(catalog.issues().map(\.code)).sorted()
            #expect(codes == (c["expect"] as? [String] ?? []), "\(name)")
        }
    }

    @Test func bundledCatalogIsValid() throws {
        let url = CatalogFixtures.folder
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("content/catalog.json")
        let catalog = try CatalogDocument.decode(Data(contentsOf: url))
        #expect(catalog.issues().isEmpty)
        #expect(catalog.books.count >= 7)
        #expect(catalog.packs.allSatisfy { $0.sample == true })
    }
}
