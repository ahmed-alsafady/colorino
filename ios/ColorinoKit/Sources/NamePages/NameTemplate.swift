import ColoringCore
import Foundation
import SVGProfile

/// `name-template.json` (spec/name-pages-v1.md §3).
public struct NameTemplate: Decodable, Equatable, Sendable {
    public struct Title: Decodable, Equatable, Sendable {
        public let en: String
        public let ar: String
    }

    public let templateID: String
    public let version: Int
    public let names: Int
    public let title: Title
    public let boxes: [NameLayout.Box]
    public let lineWidth: Double
    public let maxEm: Double
    public let minEm: Double
    public let linePitch: Double
    public let trackingEm: Double
    public let style: Style
    /// Radius of the arch for `.arc` (spec §4.1).
    public let arcRadius: Double?

    /// How the name is drawn (spec/name-pages-v1.md §3, §4).
    public enum Style: String, Decodable, Sendable {
        case plain
        case arc
        case letterBalloons = "letter_balloons"
        case patterns
    }

    enum CodingKeys: String, CodingKey {
        case version, names, title, boxes
        case templateID = "template_id"
        case lineWidth = "line_width"
        case maxEm = "max_em"
        case minEm = "min_em"
        case linePitch = "line_pitch"
        case trackingEm = "tracking_em"
        case style
        case arcRadius = "arc_radius"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        templateID = try c.decode(String.self, forKey: .templateID)
        version = try c.decode(Int.self, forKey: .version)
        names = try c.decode(Int.self, forKey: .names)
        title = try c.decode(Title.self, forKey: .title)
        boxes = try c.decode([[Double]].self, forKey: .boxes).map { raw in
            guard raw.count == 4 else {
                throw DecodingError.dataCorruptedError(forKey: .boxes, in: c, debugDescription: "A box is [x, y, w, h].")
            }
            return NameLayout.Box(x: raw[0], y: raw[1], w: raw[2], h: raw[3])
        }
        lineWidth = try c.decode(Double.self, forKey: .lineWidth)
        maxEm = try c.decode(Double.self, forKey: .maxEm)
        minEm = try c.decode(Double.self, forKey: .minEm)
        linePitch = try c.decode(Double.self, forKey: .linePitch)
        trackingEm = try c.decode(Double.self, forKey: .trackingEm)
        style = try c.decodeIfPresent(Style.self, forKey: .style) ?? .plain
        arcRadius = try c.decodeIfPresent(Double.self, forKey: .arcRadius)
        if style == .arc, arcRadius == nil {
            throw DecodingError.dataCorruptedError(forKey: .arcRadius, in: c, debugDescription: "An arc template needs arc_radius.")
        }
    }

    public var layoutParams: NameLayout.Params {
        NameLayout.Params(lineWidth: lineWidth, maxEm: maxEm, minEm: minEm, linePitch: linePitch)
    }
}

/// A template with its decoration page, read from
/// `content/name-templates/<template_id>/`.
public struct NameTemplateBundle: Sendable {
    public let template: NameTemplate
    public let document: ProfileDocument
    public let manifest: IllustrationManifest

    public enum LoadError: Error, Equatable {
        case missingFile(String)
        case invalidSVG
        case mismatch
    }

    public init(template: NameTemplate, document: ProfileDocument, manifest: IllustrationManifest) {
        self.template = template
        self.document = document
        self.manifest = manifest
    }

    /// Reads and checks a template folder: the SVG must match the manifest's
    /// hash and pass the profile reader, and the ids must agree.
    public static func load(folder: URL) throws -> NameTemplateBundle {
        func read(_ name: String) throws -> Data {
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { throw LoadError.missingFile(name) }
            return data
        }
        let template = try JSONDecoder().decode(NameTemplate.self, from: read("name-template.json"))
        let manifest = try IllustrationManifest.decode(read("manifest.json"))
        let svg = try read(manifest.svgFile)
        guard manifest.matches(svg: svg) else { throw LoadError.mismatch }
        guard let document = try? ProfileReader.read(svg) else { throw LoadError.invalidSVG }
        guard manifest.matches(document), template.templateID == manifest.illustrationID,
              template.version == manifest.version, template.boxes.count == template.names
        else { throw LoadError.mismatch }
        return NameTemplateBundle(template: template, document: document, manifest: manifest)
    }
}

/// One entry of `content/names/free-names.json` (spec/name-pages-v1.md §6).
public struct FreeNamePage: Decodable, Equatable, Sendable {
    public let pageID: String
    public let template: String
    public let names: [String]

    enum CodingKeys: String, CodingKey {
        case template, names
        case pageID = "page_id"
    }

    public static func decodeList(_ data: Data) throws -> [FreeNamePage] {
        struct File: Decodable { let pages: [FreeNamePage] }
        return try JSONDecoder().decode(File.self, from: data).pages
    }
}
