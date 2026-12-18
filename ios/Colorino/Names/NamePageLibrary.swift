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
    @ObservationIgnored private var tools: Tools?

    /// The store products for a one-name and a two-name page (ADR 014).
    static let productIDs: [Int: String] = [1: "app.colorino.ios.name.one", 2: "app.colorino.ios.name.two"]

    /// What generating needs, loaded once: the fonts, the templates and the blocklist.
    struct Tools: Sendable {
        /// One generator per `NameFont.id`.
        let generators: [String: NamePageGenerator]
        let templates: [NameTemplateBundle]
        let blocklist: NameBlocklist

        var defaultGenerator: NamePageGenerator? { generators[NameFont.defaultID] }
        func generator(_ fontID: String) -> NamePageGenerator? { generators[fontID] }

        func template(_ id: String) -> NameTemplateBundle? { templates.first { $0.template.templateID == id } }
    }

    init(store: NamePageStore?, bundle: Bundle = .main) {
        self.store = store
        self.bundle = bundle
        freePages = bundle.url(forResource: "free-names", withExtension: "json", subdirectory: "names")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? FreeNamePage.decodeList($0) } ?? []
    }

    /// Custom pages a grown-up made, newest first.
    var customPages: [String] {
        records.values.filter { $0.source == .purchase }.sorted { $0.createdAt > $1.createdAt }.map(\.pageID)
    }

    /// Free pages that are ready to open, in file order, spelled in the app's
    /// language: Arabic names when the app is in Arabic, English otherwise.
    func readyFreePages(language: String) -> [String] {
        let script: NameScript = language == "ar" ? .arabic : .latin
        return freePages.map(\.pageID).filter { records[$0]?.script == script }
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
        guard !missing.isEmpty, let tools = await loadTools() else { return }
        await Task.detached(priority: .userInitiated) {
            Self.generate(missing, store: store, tools: tools)
        }.value
        reload()
    }

    /// Loads the generator and templates once (off the main thread).
    func loadTools() async -> Tools? {
        if let tools { return tools }
        guard let folder = bundle.resourceURL?.appendingPathComponent("name-templates") else { return nil }
        let fontURLs = NameFont.all.compactMap { font in bundle.url(forResource: font.file, withExtension: "ttf").map { (font.id, $0) } }
        let blocklist = bundle.url(forResource: "blocklist", withExtension: "json", subdirectory: "names")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? NameBlocklist.decode($0) } ?? .empty
        let loaded = await Task.detached(priority: .userInitiated) { () -> Tools? in
            var generators: [String: NamePageGenerator] = [:]
            for (id, url) in fontURLs {
                generators[id] = try? NamePageGenerator(fontURL: url)
            }
            guard generators[NameFont.defaultID] != nil else { return nil }
            let ids = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
            let templates = ids.compactMap { try? NameTemplateBundle.load(folder: folder.appendingPathComponent($0)) }
            return Tools(generators: generators, templates: templates, blocklist: blocklist)
        }.value
        tools = loaded
        return loaded
    }

    // MARK: Making a page (Milestone N3)

    /// A page made from a grown-up's names, not stored yet.
    struct Draft: Sendable {
        let page: GeneratedNamePage
        let names: [CheckedName]
        let template: NameTemplateBundle
        let fontID: String
    }

    /// Checks the names and builds the page in memory, for the preview.
    func makeDraft(names raw: [String], templateID: String, fontID: String = NameFont.defaultID, pageID: String? = nil) async -> Result<Draft, NameError> {
        guard let tools = await loadTools(), let template = tools.template(templateID),
              let generator = tools.generator(fontID)
        else { return .failure(.invalidCharacter) }
        return await Task.detached(priority: .userInitiated) { () -> Result<Draft, NameError> in
            var checked: [CheckedName] = []
            for name in raw {
                switch NameRules.check(name, names: raw.count, blocklist: tools.blocklist) {
                case let .success(c): checked.append(c)
                case let .failure(error): return .failure(error)
                }
            }
            do {
                let page = try generator.generate(pageID: pageID ?? NamePageStore.newPageID(), names: checked, template: template)
                return .success(Draft(page: page, names: checked, template: template, fontID: fontID))
            } catch let NamePageError.name(reason) {
                return .failure(reason)
            } catch {
                return .failure(.invalidCharacter)
            }
        }.value
    }

    /// What a purchase is for, kept until its page is saved, so an
    /// interrupted or Ask to Buy purchase can still be delivered.
    struct Request: Codable, Sendable {
        let token: UUID
        let pageID: String
        let names: [String]
        let template: String
        /// Missing in requests saved before fonts could be chosen.
        let font: String?
    }

    private var pendingFolder: URL? { store?.root.appendingPathComponent(".pending", isDirectory: true) }

    func remember(_ draft: Draft, token: UUID) {
        guard let folder = pendingFolder else { return }
        let request = Request(token: token, pageID: draft.page.pageID, names: draft.names.map(\.name), template: draft.template.template.templateID, font: draft.fontID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(request).write(to: folder.appendingPathComponent("\(token.uuidString).json"), options: .atomic)
    }

    private func request(for token: UUID) -> Request? {
        guard let url = pendingFolder?.appendingPathComponent("\(token.uuidString).json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Request.self, from: data)
    }

    private func forget(_ token: UUID) {
        guard let url = pendingFolder?.appendingPathComponent("\(token.uuidString).json") else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Saves a bought page. True when it is stored and the transaction may be finished.
    func savePurchased(_ draft: Draft, transactionID: String, token: UUID?) -> Bool {
        guard let store else { return false }
        let record = NamePageRecord(
            pageID: draft.page.pageID, template: draft.template.template.templateID, templateVersion: draft.template.template.version,
            names: draft.names.map(\.name), script: draft.names[0].script, source: .purchase, createdAt: Date(), transactionID: transactionID,
            font: draft.fontID
        )
        do {
            try store.save(draft.page, record: record)
        } catch {
            return false
        }
        if let token { forget(token) }
        reload()
        onChange?()
        return true
    }

    /// Delivers a name page bought outside the maker (Ask to Buy approved,
    /// or the app closed before saving). False leaves the transaction unfinished.
    func deliver(_ transaction: StoreTransaction) async -> Bool {
        guard Self.productIDs.values.contains(transaction.productID), let token = transaction.token,
              let request = request(for: token)
        else { return false }
        if records[request.pageID] != nil {
            forget(token)
            return true
        }
        guard case let .success(draft) = await makeDraft(names: request.names, templateID: request.template, fontID: request.font ?? NameFont.defaultID, pageID: request.pageID) else { return false }
        return savePurchased(draft, transactionID: transaction.transactionID, token: token)
    }

    /// Called after a page is saved, so page lists can refresh.
    @ObservationIgnored var onChange: (() -> Void)?

    private func reload() {
        guard let store else { return }
        records = Dictionary(store.records().map { ($0.pageID, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Generates and stores free pages. A page that fails is skipped (and
    /// tried again on the next launch); it never blocks the others.
    nonisolated private static func generate(_ entries: [FreeNamePage], store: NamePageStore, tools: Tools) {
        for entry in entries {
            guard let bundle = tools.template(entry.template) else { continue }
            var checked: [CheckedName] = []
            for name in entry.names {
                if case let .success(c) = NameRules.check(name, names: entry.names.count, blocklist: tools.blocklist) { checked.append(c) }
            }
            guard checked.count == entry.names.count,
                  let page = try? tools.defaultGenerator?.generate(pageID: entry.pageID, names: checked, template: bundle)
            else { continue }
            let record = NamePageRecord(
                pageID: entry.pageID, template: bundle.template.templateID, templateVersion: bundle.template.version,
                names: checked.map(\.name), script: checked[0].script, source: .free, createdAt: Date()
            )
            try? store.save(page, record: record)
        }
    }
}
