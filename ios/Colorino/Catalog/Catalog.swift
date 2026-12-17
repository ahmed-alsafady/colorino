import ArtworkStorage
import ColoringCore
import ColoringRender
import CoreGraphics
import Foundation
import Observation
import SVGProfile

/// Text in both app languages.
struct LocalizedName: Decodable, Hashable, Sendable {
    let en: String
    let ar: String

    func text(for languageCode: String) -> String {
        languageCode == "ar" ? ar : en
    }
}

/// A book of coloring pages from the bundled catalog (content/catalog.json,
/// spec/schemas/catalog-v1.schema.json).
struct Book: Identifiable, Hashable, Sendable {
    let id: String
    let title: LocalizedName
    let pastel: Brand.Pastel
    let pages: [String]
}

struct CatalogPage: Identifiable, Hashable, Sendable {
    let id: String
    let title: LocalizedName
}

/// The books and pages that ship inside the app.
struct Catalog: Sendable {
    let books: [Book]
    let pages: [String: CatalogPage]

    func book(_ id: String) -> Book? { books.first { $0.id == id } }

    func book(containing pageID: String) -> Book? { books.first { $0.pages.contains(pageID) } }

    static let empty = Catalog(books: [], pages: [:])

    private struct File: Decodable {
        struct Entry: Decodable {
            let book_id: String
            let title: LocalizedName
            let color: String
            let pages: [String]
        }

        let catalog_version: Int
        let books: [Entry]
    }

    /// Reads the bundled catalog and the title of every page it lists.
    /// Pages whose files are missing are left out rather than shown broken.
    static func loadBundled(bundle: Bundle = .main) -> Catalog {
        guard let url = bundle.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data),
              file.catalog_version == 1
        else { return .empty }
        var pages: [String: CatalogPage] = [:]
        var books: [Book] = []
        for entry in file.books {
            var ids: [String] = []
            for id in entry.pages {
                guard let manifest = try? PageAssets.manifest(id, bundle: bundle) else { continue }
                pages[id] = CatalogPage(id: id, title: LocalizedName(en: manifest.title.text(for: "en"), ar: manifest.title.text(for: "ar")))
                ids.append(id)
            }
            guard !ids.isEmpty else { continue }
            books.append(Book(id: entry.book_id, title: entry.title, pastel: Brand.Pastel(rawValue: entry.color) ?? .lavender, pages: ids))
        }
        return Catalog(books: books, pages: pages)
    }
}

/// Bundled illustration files (Milestone 01 ships them inside the app).
enum PageAssets {
    enum LoadError: Error, CustomStringConvertible {
        case missingFile(String)
        case invalidSVG([ProfileIssue])
        case manifestMismatch(String)

        var description: String {
            switch self {
            case let .missingFile(name): "Missing bundled file \(name)"
            case let .invalidSVG(issues): "Invalid illustration: \(issues.map(\.description).joined(separator: "; "))"
            case let .manifestMismatch(id): "Manifest does not match the SVG for \(id)"
            }
        }
    }

    static func folder(_ id: String, bundle: Bundle) throws -> URL {
        guard let root = bundle.resourceURL?.appendingPathComponent("illustrations/\(id)") else {
            throw LoadError.missingFile(id)
        }
        return root
    }

    static func manifest(_ id: String, bundle: Bundle = .main) throws -> IllustrationManifest {
        let url = try folder(id, bundle: bundle).appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: url) else { throw LoadError.missingFile("\(id)/manifest.json") }
        return try IllustrationManifest.decode(data)
    }

    /// Reads and checks an illustration: the SVG must match the manifest's
    /// hash and pass the profile reader (spec/svg-profile-v1.md §1, §11).
    static func load(_ id: String, bundle: Bundle = .main) throws -> (document: ProfileDocument, manifest: IllustrationManifest) {
        let manifest = try manifest(id, bundle: bundle)
        guard let svg = try? Data(contentsOf: folder(id, bundle: bundle).appendingPathComponent(manifest.svgFile)) else {
            throw LoadError.missingFile("\(id)/\(manifest.svgFile)")
        }
        guard manifest.matches(svg: svg) else { throw LoadError.manifestMismatch(id) }
        let document: ProfileDocument
        do {
            document = try ProfileReader.read(svg)
        } catch let ProfileReader.ReadError.invalid(issues) {
            throw LoadError.invalidSVG(issues)
        }
        guard manifest.matches(document) else { throw LoadError.manifestMismatch(id) }
        return (document, manifest)
    }
}

/// Thumbnails of pages with the child's latest coloring. Coloring screens
/// report each save, and thumbnails of that page render again.
@MainActor
@Observable
final class PageLibrary {
    let store: ArtworkStore?
    private(set) var revisions: [String: Int] = [:]
    /// Pages with saved coloring, most recent first (filled in by `refreshRecent`).
    private(set) var recent: [String] = []

    @ObservationIgnored private var scenes: [String: RenderScene] = [:]
    @ObservationIgnored private var images: [String: (revision: Int, size: CGSize, image: CGImage)] = [:]

    init(store: ArtworkStore?) {
        self.store = store
    }

    func revision(of pageID: String) -> Int { revisions[pageID, default: 0] }

    /// Called by a coloring screen after each save.
    func didSave(_ pageID: String) {
        revisions[pageID, default: 0] += 1
        if recent.first != pageID {
            recent.removeAll { $0 == pageID }
            recent.insert(pageID, at: 0)
        }
    }

    func scene(for pageID: String) -> RenderScene? {
        if let cached = scenes[pageID] { return cached }
        guard let loaded = try? PageAssets.load(pageID) else { return nil }
        let scene = RenderScene(document: loaded.document, defaultColors: loaded.manifest.defaultColors)
        scenes[pageID] = scene
        return scene
    }

    /// The page with its latest saved coloring (or blank), `size` points at `scale`.
    func thumbnail(for pageID: String, size: CGSize, scale: CGFloat, coloring: Bool = true) async -> CGImage? {
        let key = "\(pageID)|\(coloring)"
        let current = coloring ? revision(of: pageID) : 0
        if let cached = images[key], cached.revision == current, cached.size == size { return cached.image }
        var state = ArtworkState.empty
        if coloring, let store, let saved = await store.latest(for: pageID) {
            state = ArtworkState(fills: saved.artwork.fills, strokes: saved.artwork.strokesNeedReview == true ? [] : saved.artwork.strokes)
        }
        guard let scene = scene(for: pageID),
              let image = BitmapRenderer.image(scene, state: state, canvas: Size(width: size.width, height: size.height), scale: scale)
        else { return nil }
        images[key] = (current, size, image)
        return image
    }

    /// Finds pages the child has colored before, newest first.
    func refreshRecent(in catalog: Catalog) async {
        guard let store else { return }
        var dated: [(String, String)] = []
        for id in catalog.pages.keys {
            if let saved = await store.latest(for: id), !(saved.artwork.fills.isEmpty && saved.artwork.strokes.isEmpty) {
                dated.append((id, saved.artwork.updatedAt))
            }
        }
        recent = dated.sorted { $0.1 > $1.1 }.map(\.0)
    }
}
