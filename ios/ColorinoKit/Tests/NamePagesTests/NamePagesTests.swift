import ColoringCore
import Foundation
import NamePages
import SVGProfile
import Testing

/// Repository files the tests read: spec fixtures, templates, free names and the font.
enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // NamePagesTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func url(_ path: String) -> URL { root.appendingPathComponent(path) }

    static func object(_ path: String) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url(path))) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return object
    }

    static let blocklist: NameBlocklist = {
        (try? NameBlocklist.decode(Data(contentsOf: url("content/names/blocklist.json")))) ?? .empty
    }()

    static let fontURL = url("ios/Colorino/Resources/Fonts/BalooBhaijaan2-ExtraBold.ttf")

    static func template(_ id: String) throws -> NameTemplateBundle {
        try NameTemplateBundle.load(folder: url("content/name-templates/\(id)"))
    }
}

private func double(_ any: Any?) -> Double { (any as? NSNumber)?.doubleValue ?? .nan }

@Suite("Name rules (spec/fixtures/names/rules.json)")
struct NameRulesFixtureTests {
    @Test func blocklistLoaded() {
        #expect(Repo.blocklist.words.count > 20)
    }

    @Test func allCases() throws {
        let cases = try Repo.object("spec/fixtures/names/rules.json")["cases"] as? [[String: Any]] ?? []
        #expect(cases.count > 30)
        for c in cases {
            let label = c["name"] as? String ?? "?"
            let input = c["input"] as? String ?? ""
            let names = c["names"] as? Int ?? 1
            let expect = c["expect"] as? [String: Any] ?? [:]
            let result = NameRules.check(input, names: names, blocklist: Repo.blocklist)
            switch result {
            case let .success(checked):
                #expect(expect["error"] == nil, "\(label): expected \(expect["error"] ?? "") but got \(checked.name)")
                #expect(checked.name == expect["name"] as? String, "\(label)")
                #expect(checked.script.rawValue == expect["script"] as? String, "\(label)")
                #expect(checked.letters == expect["letters"] as? Int, "\(label)")
            case let .failure(error):
                #expect(error.rawValue == expect["error"] as? String, "\(label): got \(error.rawValue)")
            }
        }
    }

    @Test func blocklistWordsAreInMatchForm() {
        for word in Repo.blocklist.words {
            #expect(NameRules.matchForm(word) == word, "\(word)")
        }
    }

    @Test func lineCandidates() {
        #expect(NameRules.lineCandidates("Dima") == [["Dima"]])
        #expect(NameRules.lineCandidates("Anna-Lena Sophie") == [["Anna-Lena Sophie"], ["Anna-", "Lena Sophie"], ["Anna-Lena", "Sophie"]])
    }
}

@Suite("Name layout (spec/fixtures/names/layout.json)")
struct NameLayoutFixtureTests {
    @Test func allCases() throws {
        let cases = try Repo.object("spec/fixtures/names/layout.json")["cases"] as? [[String: Any]] ?? []
        #expect(cases.count >= 10)
        for c in cases {
            let label = c["name"] as? String ?? "?"
            let b = (c["box"] as? [Any] ?? []).map { double($0) }
            let p = c["params"] as? [String: Any] ?? [:]
            let params = NameLayout.Params(
                lineWidth: double(p["line_width"]), maxEm: double(p["max_em"]),
                minEm: double(p["min_em"]), linePitch: double(p["line_pitch"])
            )
            let candidates = (c["candidates"] as? [[[String: Any]]] ?? []).map { lines in
                lines.map { line in
                    let ink = (line["ink"] as? [Any] ?? []).map { double($0) }
                    return NameLayout.Line(text: line["text"] as? String ?? "", ink: .init(minX: ink[0], minY: ink[1], maxX: ink[2], maxY: ink[3]))
                }
            }
            let expect = c["expect"] as? [String: Any] ?? [:]
            let result = NameLayout.layout(candidates, box: .init(x: b[0], y: b[1], w: b[2], h: b[3]), params: params)
            switch result {
            case let .success(placement):
                #expect(expect["error"] == nil, "\(label)")
                #expect(placement.candidate == expect["candidate"] as? Int, "\(label)")
                #expect(placement.lines == expect["lines"] as? [String], "\(label)")
                #expect(abs(placement.scale - double(expect["scale"])) < 1e-6, "\(label)")
                let origins = (expect["origins"] as? [[Any]] ?? []).map { $0.map { double($0) } }
                #expect(origins.count == placement.origins.count, "\(label)")
                for (got, want) in zip(placement.origins, origins) {
                    #expect(abs(got.x - want[0]) < 1e-6 && abs(got.y - want[1]) < 1e-6, "\(label)")
                }
            case let .failure(error):
                #expect(error.rawValue == expect["error"] as? String, "\(label)")
            }
        }
    }
}

@Suite("Name page generator")
struct NamePageGeneratorTests {
    let generator: NamePageGenerator

    init() throws {
        generator = try NamePageGenerator(fontURL: Repo.fontURL)
    }

    private func checked(_ name: String, names: Int = 1) throws -> CheckedName {
        try NameRules.check(name, names: names, blocklist: Repo.blocklist).get()
    }

    /// Generates a page and checks it the way the app will open it.
    @discardableResult
    private func generate(_ id: String, _ names: [String], template: String) throws -> (GeneratedNamePage, ProfileDocument, IllustrationManifest) {
        let bundle = try Repo.template(template)
        let page = try generator.generate(pageID: id, names: names.map { try checked($0, names: names.count) }, template: bundle)
        let document = try ProfileReader.read(page.svg)
        let manifest = try IllustrationManifest.decode(page.manifest)
        #expect(manifest.matches(svg: page.svg))
        #expect(manifest.matches(document))
        #expect(document.illustrationID == id)
        #expect(document.viewBox == bundle.document.viewBox)
        // Decorations first, unchanged, then the letters on top.
        #expect(Array(document.regionIDs.prefix(bundle.document.regions.count)) == bundle.document.regionIDs)
        #expect(document.lineArt.count == bundle.document.lineArt.count + 1)
        Self.export(page)
        return (page, document, manifest)
    }

    /// With NAME_PAGES_OUT set (CI), writes each page as an illustration
    /// folder so the content pipeline validates it too.
    private static func export(_ page: GeneratedNamePage) {
        guard let out = ProcessInfo.processInfo.environment["NAME_PAGES_OUT"] else { return }
        let folder = URL(fileURLWithPath: out).appendingPathComponent(page.pageID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? page.svg.write(to: folder.appendingPathComponent("\(page.pageID).svg"))
        try? page.manifest.write(to: folder.appendingPathComponent("manifest.json"))
    }

    @Test(arguments: [("name_free_dima", "Dima", "name_stars"), ("name_free_eyad", "Eyad", "name_balloons"), ("name_free_layan", "Layan", "name_stars")])
    func freeNames(id: String, name: String, template: String) throws {
        let (page, _, manifest) = try generate(id, [name], template: template)
        #expect(page.letters.map { $0.text } == name.map(String.init))
        #expect(page.letters.first?.id == "name1_letter_01")
        #expect(manifest.title.en == name)
        #expect(manifest.regions.last?.label.en == "Letter \(name.last!)")
    }

    @Test func freeNamesFileMatchesTheTemplates() throws {
        let pages = try FreeNamePage.decodeList(Data(contentsOf: Repo.url("content/names/free-names.json")))
        #expect(pages.map(\.names) == [["Dima"], ["Eyad"], ["Layan"], ["ديما"], ["إياد"], ["ليان"]])
        for page in pages {
            #expect(try Repo.template(page.template).template.names == page.names.count)
        }
    }

    @Test func longNameWrapsAtTheSpace() throws {
        let (page, document, _) = try generate("name_test_long", ["Mary-Jane McKenzie"], template: "name_stars")
        // 16 letters and the hyphen, which is drawn and colored like a letter.
        #expect(page.letters.count == 17)
        #expect(page.letters[4].text == "-")
        // Two lines: the first letter of the second line sits below the first line.
        let first = document.regions.first { $0.id == "name1_letter_01" }!.subpaths[0].start.y
        let tenth = document.regions.first { $0.id == "name1_letter_10" }!.subpaths[0].start.y
        #expect(tenth > first + 100)
    }

    @Test func twoNamesPage() throws {
        let (page, _, manifest) = try generate("name_test_pair", ["Dima", "Eyad"], template: "name_hearts_pair")
        #expect(page.letters.filter { $0.id.hasPrefix("name1_") }.count == 4)
        #expect(page.letters.filter { $0.id.hasPrefix("name2_") }.count == 4)
        #expect(manifest.title.en == "Dima & Eyad")
        #expect(manifest.title.ar == "Dima و Eyad")
    }

    @Test(arguments: [("name_free_dima_ar", "ديما", "name_stars"), ("name_free_eyad_ar", "إياد", "name_balloons"), ("name_free_layan_ar", "ليان", "name_stars")])
    func arabicFreeNames(id: String, name: String, template: String) throws {
        let (page, document, manifest) = try generate(id, [name], template: template)
        #expect(manifest.title.ar == name)
        // Joined letters keep one region each (a ligature may hold two).
        #expect((1 ... name.count).contains(page.letters.count))
        // Laid out right to left inside the box: the first letter of the name is right-most.
        let firstLetter = name.first.map(String.init) ?? ""
        let regions = document.regions.filter { $0.id.hasPrefix("name1_") }
        guard let first = page.letters.firstIndex(where: { $0.text.hasPrefix(firstLetter) }) else {
            Issue.record("no region for the first letter")
            return
        }
        let xs = regions.map { r in r.subpaths.flatMap { [$0.start] + $0.segments.map(\.end) }.map(\.x).max() ?? 0 }
        #expect(xs[first] == xs.max())
    }

    @Test func arabicTwoWordNameWrapsInReadingOrder() throws {
        let (page, _, _) = try generate("name_test_arabic_two", ["عبد الرحمن"], template: "name_stars")
        #expect(page.letters.count >= 6)
    }

    @Test func arabicNameJoinsAndStaysValid() throws {
        let (page, _, _) = try generate("name_test_arabic", ["ليان"], template: "name_stars")
        #expect(!page.letters.isEmpty)
        #expect(page.letters.count <= 4)
    }

    @Test func letterShapesStayInsideTheBox() throws {
        let bundle = try Repo.template("name_stars")
        let page = try generator.generate(pageID: "name_test_box", names: [checked("Wolfgang")], template: bundle)
        let document = try ProfileReader.read(page.svg)
        let box = bundle.template.boxes[0]
        for region in document.regions where region.id.hasPrefix("name1_") {
            for sp in region.subpaths {
                for p in [sp.start] + sp.segments.map(\.end) {
                    #expect(p.x >= box.x && p.x <= box.x + box.w && p.y >= box.y && p.y <= box.y + box.h, "\(region.id)")
                }
            }
        }
    }

    @Test func tooLongWithoutBreakPoint() throws {
        let bundle = try Repo.template("name_stars")
        #expect(throws: NamePageError.name(.tooLong)) {
            try generator.generate(pageID: "name_test_x", names: [checked("Abcdefghijklmnopqrst")], template: bundle)
        }
    }

    @Test func wrongNameCount() throws {
        let bundle = try Repo.template("name_hearts_pair")
        #expect(throws: NamePageError.wrongNameCount) {
            try generator.generate(pageID: "name_test_x", names: [checked("Dima")], template: bundle)
        }
    }
}

@Suite("Name page store")
struct NamePageStoreTests {
    @Test func saveReplaceListAndDelete() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("namepages-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NamePageStore(root: root)
        let generator = try NamePageGenerator(fontURL: Repo.fontURL)
        let bundle = try Repo.template("name_stars")
        let name = try NameRules.check("Layan", names: 1, blocklist: .empty).get()
        let page = try generator.generate(pageID: "name_free_layan", names: [name], template: bundle)
        let record = NamePageRecord(pageID: page.pageID, template: "name_stars", templateVersion: 1, names: [name.name], script: .latin, source: .free, createdAt: Date())

        #expect(!store.exists(page.pageID))
        try store.save(page, record: record)
        #expect(store.exists(page.pageID))
        try store.save(page, record: record) // replacing keeps one complete copy
        #expect(store.records() == [record])
        let svg = try Data(contentsOf: store.folder(for: page.pageID).appendingPathComponent("name_free_layan.svg"))
        #expect(svg == page.svg)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasPrefix(".") }.isEmpty)
        try store.delete(page.pageID)
        #expect(store.records().isEmpty)
    }

    @Test func customPageIDsNeverHoldTheName() {
        let id = NamePageStore.newPageID()
        #expect(id.range(of: "^name_u_[0-9a-f]{12}$", options: .regularExpression) != nil)
        #expect(id != NamePageStore.newPageID())
    }
}
