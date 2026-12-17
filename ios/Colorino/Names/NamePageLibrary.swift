import Foundation
import NamePages
import Observation

/// The child's name pages (spec/name-pages-v1.md, ADR 014): the free names
/// shipped in the app and, from Milestone N3, pages a grown-up made. Pages
/// are generated once on the device, stored, and then opened like any other
/// page through `PageAssets`.
@MainActor
@Observable
final class NamePageLibrary {
    /// Free pages from content/names/free-names.json, in file order.
    let freePages: [FreeNamePage]
    /// Stored pages by id (free ones once generated).
    private(set) var records: [String: NamePageRecord] = [:]

    @ObservationIgnored private let store: NamePageStore?
    @ObservationIgnored private let bundle: Bundle
    @ObservationIgnored private var started = false

    init(store: NamePageStore?, bundle: Bundle = .main) {
        self.store = store
        self.bundle = bundle
        freePages = bundle.url(forResource: "free-names", withExtension: "json", subdirectory: "names")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? FreeNamePage.decodeList($0) } ?? []
    }

    /// Free pages that are ready to open, in file order.
    var readyFreePages: [String] {
        freePages.map(\.pageID).filter { records[$0] != nil }
    }

    /// Titles of every stored name page, for shelves and My Art.
    var pages: [String: CatalogPage] {
        records.mapValues { record in
            let joined = record.names.joined(separator: " & ")
            return CatalogPage(id: record.pageID, title: LocalizedName(en: joined, ar: record.names.joined(separator: " و ")))
        }
    }

    /// Reads stored pages, then generates any free page not made yet.
    func start() async {
        guard !started, let store else { return }
        started = true
        reload()
        let missing = freePages.filter { records[$0.pageID] == nil }
        guard !missing.isEmpty,
              let fontURL = bundle.url(forResource: "BalooBhaijaan2-ExtraBold", withExtension: "ttf"),
              let templates = bundle.resourceURL?.appendingPathComponent("name-templates")
        else { return }
        let blocklist = bundle.url(forResource: "blocklist", withExtension: "json", subdirectory: "names")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? NameBlocklist.decode($0) } ?? .empty
        await Task.detached(priority: .userInitiated) {
            Self.generate(missing, store: store, fontURL: fontURL, templates: templates, blocklist: blocklist)
        }.value
        reload()
    }

    private func reload() {
        guard let store else { return }
        records = Dictionary(store.records().map { ($0.pageID, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Generates and stores free pages. A page that fails is skipped (and
    /// tried again on the next launch); it never blocks the others.
    nonisolated private static func generate(_ entries: [FreeNamePage], store: NamePageStore, fontURL: URL, templates: URL, blocklist: NameBlocklist) {
        guard let generator = try? NamePageGenerator(fontURL: fontURL) else { return }
        for entry in entries {
            guard let bundle = try? NameTemplateBundle.load(folder: templates.appendingPathComponent(entry.template)) else { continue }
            var checked: [CheckedName] = []
            for name in entry.names {
                if case let .success(c) = NameRules.check(name, names: entry.names.count, blocklist: blocklist) { checked.append(c) }
            }
            guard checked.count == entry.names.count,
                  let page = try? generator.generate(pageID: entry.pageID, names: checked, template: bundle)
            else { continue }
            let record = NamePageRecord(
                pageID: entry.pageID, template: bundle.template.templateID, templateVersion: bundle.template.version,
                names: checked.map(\.name), script: checked[0].script, source: .free, createdAt: Date()
            )
            try? store.save(page, record: record)
        }
    }
}
