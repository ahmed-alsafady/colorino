import ArtworkStorage
import BookMaker
import ColoringCore
import ColoringRender
import ContentCatalog
import CoreGraphics
import DrawTrace
import Foundation
import NamePages
import Observation
import SVGProfile

typealias LocalizedName = ContentCatalog.LocalizedText

/// A book of coloring pages from the bundled catalog (content/catalog.json,
/// spec/catalog-v1.md).
struct Book: Identifiable, Hashable, Sendable {
    let id: String
    let title: LocalizedName
    let pastel: Brand.Pastel
    let section: String
    let style: CatalogDocument.Style
    let ages: ClosedRange<Int>
    /// The pack that unlocks this book; nil for a free book.
    let packID: String?
    let pages: [String]
}

/// A shelf in the Books tab.
struct BookSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: LocalizedName
    let symbol: String
    let books: [String]
}

/// Something a parent can buy: one purchase unlocks every book in it.
struct Pack: Identifiable, Hashable, Sendable {
    let id: String
    let productID: String
    let title: LocalizedName
    let description: LocalizedName
    let pastel: Brand.Pastel
    /// Placeholder pages while the repository is public (ADR 013).
    let sample: Bool
    let books: [String]
}

struct CatalogPage: Identifiable, Hashable, Sendable {
    let id: String
    let title: LocalizedName
}

/// The books, sections and packs that ship inside the app.
struct Catalog: Sendable {
    let document: CatalogDocument?
    let sections: [BookSection]
    let packs: [Pack]
    let books: [Book]
    let pages: [String: CatalogPage]

    func book(_ id: String) -> Book? { books.first { $0.id == id } }

    func book(containing pageID: String) -> Book? { books.first { $0.pages.contains(pageID) } }

    func pack(_ id: String?) -> Pack? { id.flatMap { id in packs.first { $0.id == id } } }

    func pack(forProductID productID: String) -> Pack? { packs.first { $0.productID == productID } }

    /// Every page's access for the packs this device owns (spec/catalog-v1.md §3).
    func pageAccess(ownedPacks: Set<String>) -> [String: PageAccess] {
        document?.pageAccess(ownedPacks: ownedPacks) ?? [:]
    }

    static let empty = Catalog(document: nil, sections: [], packs: [], books: [], pages: [:])

    /// Symbols for the catalog's section icon tokens.
    static func symbol(for icon: String) -> String {
        switch icon {
        case "paw": "pawprint.fill"
        case "leaf": "leaf.fill"
        case "wheel": "car.fill"
        case "shapes": "star.fill"
        case "compass": "safari.fill"
        default: "book.fill"
        }
    }

    /// Reads the bundled catalog and the title of every page it lists. A
    /// catalog that breaks the rules is refused; pages whose files are
    /// missing are left out rather than shown broken.
    static func loadBundled(bundle: Bundle = .main) -> Catalog {
        guard let url = bundle.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let document = try? CatalogDocument.decode(data),
              document.issues().isEmpty
        else { return .empty }
        var pages: [String: CatalogPage] = [:]
        var books: [Book] = []
        for entry in document.books {
            var ids: [String] = []
            for id in entry.pages {
                guard let manifest = try? PageAssets.manifest(id, bundle: bundle) else { continue }
                pages[id] = CatalogPage(id: id, title: LocalizedName(en: manifest.title.text(for: "en"), ar: manifest.title.text(for: "ar")))
                ids.append(id)
            }
            guard !ids.isEmpty else { continue }
            books.append(Book(
                id: entry.id,
                title: entry.title,
                pastel: Brand.Pastel(rawValue: entry.color) ?? .lavender,
                section: entry.section,
                style: entry.style,
                ages: entry.minAge ... entry.maxAge,
                packID: entry.pack,
                pages: ids
            ))
        }
        let sections = document.sections.compactMap { section -> BookSection? in
            let ids = books.filter { $0.section == section.id }.map(\.id)
            return ids.isEmpty ? nil : BookSection(id: section.id, title: section.title, symbol: symbol(for: section.icon), books: ids)
        }
        let packs = document.packs.map { pack in
            Pack(
                id: pack.id,
                productID: pack.productIDs.ios,
                title: pack.title,
                description: pack.description,
                pastel: Brand.Pastel(rawValue: pack.color) ?? .lavender,
                sample: pack.sample ?? false,
                books: books.filter { $0.packID == pack.id }.map(\.id)
            )
        }
        return Catalog(document: document, sections: sections, packs: packs, books: books, pages: pages)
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
        // Name pages are generated on the device (spec/name-pages-v1.md §8).
        if id.hasPrefix("name_") {
            guard let root = try? NamePageStore.defaultRoot() else { throw LoadError.missingFile(id) }
            return NamePageStore(root: root).folder(for: id)
        }
        // The child's own drawings are built on the device (spec/drawn-pages-v1.md §2).
        if id.hasPrefix("drawn_") {
            guard let root = try? DrawingStore.defaultRoot() else { throw LoadError.missingFile(id) }
            return DrawingStore(root: root).folder(for: id)
        }
        // Book pages are built on the device too (spec/book-pages-v1.md §6).
        if id.hasPrefix("bookpage_") {
            guard let root = try? BookStore.defaultRoot() else { throw LoadError.missingFile(id) }
            return BookStore(root: root).pageFolder(for: id)
        }
        // Trace-the-dots pages ship in their own folder (spec/trace-pages-v1.md §1).
        let group = id.hasPrefix("trace_") ? "trace" : "illustrations"
        guard let root = bundle.resourceURL?.appendingPathComponent("\(group)/\(id)") else {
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
    /// Pages outside the catalog that can still be colored: the child's name pages.
    var extraPages: [String: CatalogPage] = [:]

    @ObservationIgnored private var scenes: [String: RenderScene] = [:]
    @ObservationIgnored private var images: [String: (revision: Int, size: CGSize, image: CGImage)] = [:]

    init(store: ArtworkStore?) {
        self.store = store
    }

    func revision(of pageID: String) -> Int { revisions[pageID, default: 0] }

    /// A page's file changed (a drawing was built again): read it afresh
    /// and render its thumbnails again.
    func pageChanged(_ pageID: String) {
        scenes[pageID] = nil
        images = images.filter { !$0.key.hasPrefix("\(pageID)|") }
        revisions[pageID, default: 0] += 1
    }

    /// A page that no longer exists (a deleted drawing): drop it from the
    /// recent list and its cached pictures.
    func forget(_ pageID: String) {
        recent.removeAll { $0 == pageID }
        pageChanged(pageID)
    }

    /// A page's title entry, from the catalog or the name pages.
    func page(_ id: String, in catalog: Catalog) -> CatalogPage? {
        catalog.pages[id] ?? extraPages[id]
    }

    /// Called by a coloring screen after each save.
    func didSave(_ pageID: String) {
        revisions[pageID, default: 0] += 1
        if recent.first != pageID {
            recent.removeAll { $0 == pageID }
            recent.insert(pageID, at: 0)
        }
    }

    /// The page's shapes, read off the main thread: a book of detailed pages
    /// would otherwise stop the screen while its thumbnails load.
    func scene(for pageID: String) async -> RenderScene? {
        if let cached = scenes[pageID] { return cached }
        let revision = revision(of: pageID)
        let scene = await Task.detached(priority: .userInitiated) { () -> RenderScene? in
            guard let loaded = try? PageAssets.load(pageID) else { return nil }
            return RenderScene(document: loaded.document, defaultColors: loaded.manifest.defaultColors)
        }.value
        // The file may have changed meanwhile (a drawing built again): do not
        // keep the older shapes.
        guard let scene, revision == self.revision(of: pageID) else { return scene }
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
        guard let scene = await scene(for: pageID),
              let image = BitmapRenderer.image(scene, state: state, canvas: Size(width: size.width, height: size.height), scale: scale)
        else { return nil }
        images[key] = (current, size, image)
        return image
    }

    /// Finds pages the child has colored before, newest first.
    func refreshRecent(in catalog: Catalog) async {
        guard let store else { return }
        var dated: [(String, String)] = []
        for id in Array(catalog.pages.keys) + Array(extraPages.keys) {
            if let saved = await store.latest(for: id), !(saved.artwork.fills.isEmpty && saved.artwork.strokes.isEmpty) {
                dated.append((id, saved.artwork.updatedAt))
            }
        }
        recent = dated.sorted { $0.1 > $1.1 }.map(\.0)
    }
}
