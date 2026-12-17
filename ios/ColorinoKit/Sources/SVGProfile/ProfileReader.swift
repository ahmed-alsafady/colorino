import ColoringCore
import Foundation

/// Reads and validates a Colorino SVG Profile v1 file (spec/svg-profile-v1.md).
/// The app refuses any file with errors; it never guesses.
public enum ProfileReader {
    public static let svgNamespace = "http://www.w3.org/2000/svg"
    public static let maxFileBytes = 1_048_576
    public static let maxRegions = 300
    public static let maxPathPoints = 50_000
    static let viewBoxEpsilon = 0.5
    static let minSubpathArea = 1.0

    public enum ReadError: Error, Equatable, Sendable {
        case invalid([ProfileIssue])

        public var issues: [ProfileIssue] {
            switch self { case let .invalid(issues): issues }
        }
    }

    public static func read(_ data: Data) throws(ReadError) -> ProfileDocument {
        var issues: [ProfileIssue] = []
        func error(_ code: String, _ message: String, _ location: String? = nil) {
            issues.append(ProfileIssue(code: code, message: message, where: location))
        }
        if data.count > maxFileBytes { error("file.too_large", "File is larger than \(maxFileBytes) bytes.") }

        let root: XMLElementNode
        do throws(XMLTreeError) {
            root = try XMLTreeBuilder.parse(data)
        } catch let failure {
            switch failure {
            case let .security(code, message): error(code, message)
            case let .malformed(message): error("xml.malformed", "Not well-formed XML: \(message)")
            }
            throw .invalid(issues)
        }

        guard root.name == "svg" else {
            error("svg.root", "The root element must be <svg>.")
            throw .invalid(issues)
        }
        if root.namespaceURI != svgNamespace { error("svg.namespace", "The root must declare xmlns=\"\(svgNamespace)\".") }
        checkElements(root, context: .root, &issues)

        // viewBox
        var viewBox: Size?
        if let raw = root.attributes["viewBox"] {
            let parts = raw.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\n" || $0 == "\t" }).map { Double($0) }
            if parts.count == 4, parts.allSatisfy({ $0 != nil }), parts[0] == 0, parts[1] == 0, parts[2]! > 0, parts[3]! > 0 {
                viewBox = Size(width: parts[2]!, height: parts[3]!)
            } else {
                error("svg.viewbox_invalid", "viewBox \"\(raw)\" must be \"0 0 W H\" with positive W and H.")
            }
        } else {
            error("svg.viewbox_missing", "The root <svg> must have a viewBox.")
        }

        // Identity
        let illustrationID = root.attributes["data-colorino-id"]
        let versionText = root.attributes["data-colorino-version"]
        var version: Int?
        if let illustrationID, let versionText {
            if !Identifier.isIllustrationID(illustrationID) { error("svg.metadata_invalid", "data-colorino-id \"\(illustrationID)\" is not valid.") }
            if let v = Int(versionText), v >= 1, versionText.first != "0", versionText.allSatisfy(\.isASCII) {
                version = v
            } else {
                error("svg.metadata_invalid", "data-colorino-version \"\(versionText)\" must be a positive integer.")
            }
        } else {
            error("svg.metadata_missing", "The root must carry data-colorino-id and data-colorino-version.")
        }

        // Structure
        let content = root.children.filter { !isDescriptive($0) }
        guard content.count == 2,
              content[0].name == "g", content[0].attributes["id"] == "regions",
              content[1].name == "g", content[1].attributes["id"] == "lineart"
        else {
            error("svg.structure", "The root must contain exactly <g id=\"regions\"> followed by <g id=\"lineart\">.")
            throw .invalid(issues)
        }
        let regionsGroup = content[0], lineartGroup = content[1]
        for group in [regionsGroup, lineartGroup] {
            for child in group.children where child.name != "path" && !isDescriptive(child) {
                error("svg.structure", "<g id=\"\(group.attributes["id"] ?? "")\"> may only contain <path> elements.", "line \(child.line)")
            }
        }

        var seenIDs: Set<String> = ["regions", "lineart"]
        var pointCount = 0
        var regions: [ProfileRegion] = []
        var lineArt: [ProfileLineArt] = []

        let regionPaths = regionsGroup.children.filter { $0.name == "path" }
        for (index, element) in regionPaths.enumerated() {
            let id = element.attributes["id"]
            let location = id ?? "regions[\(index)]"
            if let id {
                if !Identifier.isRegionID(id) {
                    error("region.id_invalid", "Region id \"\(id)\" is not valid.", location)
                } else if id == Identifier.background {
                    error("region.id_reserved", "Region id \"\(id)\" is reserved for the page background.", location)
                } else if seenIDs.contains(id) {
                    error("svg.duplicate_id", "id \"\(id)\" is used more than once.", location)
                }
                seenIDs.insert(id)
            } else {
                error("region.id_missing", "Every region path needs an id.", location)
            }
            var fillRule: FillRule?
            switch element.attributes["fill-rule"] {
            case nil: error("region.fill_rule_missing", "Regions must state fill-rule=\"nonzero\" or \"evenodd\".", location)
            case let raw?:
                if let rule = FillRule(rawValue: raw) { fillRule = rule } else { error("svg.fill_rule_invalid", "fill-rule \"\(raw)\" is not allowed.", location) }
            }
            let parsed = PathDataParser.parse(element.attributes["d"] ?? "", where: location)
            issues += parsed.issues
            pointCount += parsed.pointCount
            if let id, let fillRule, parsed.issues.isEmpty {
                regions.append(ProfileRegion(id: id, fillRule: fillRule, subpaths: parsed.subpaths))
            }
        }

        for (index, element) in lineartGroup.children.filter({ $0.name == "path" }).enumerated() {
            let location = element.attributes["id"] ?? "lineart[\(index)]"
            if let id = element.attributes["id"] {
                if seenIDs.contains(id) { error("svg.duplicate_id", "id \"\(id)\" is used more than once.", location) }
                seenIDs.insert(id)
            }
            var fill: RGBColor?
            if let raw = element.attributes["fill"] {
                if let color = RGBColor(hex: raw) { fill = color } else { error("lineart.fill_invalid", "Line art fill \"\(raw)\" must be #RRGGBB.", location) }
            } else {
                error("lineart.fill_missing", "Line art paths need a solid fill=\"#RRGGBB\".", location)
            }
            var fillRule: FillRule? = .nonzero
            if let raw = element.attributes["fill-rule"] {
                fillRule = FillRule(rawValue: raw)
                if fillRule == nil { error("svg.fill_rule_invalid", "fill-rule \"\(raw)\" is not allowed.", location) }
            }
            let parsed = PathDataParser.parse(element.attributes["d"] ?? "", where: location)
            issues += parsed.issues
            pointCount += parsed.pointCount
            if let fill, let fillRule, parsed.issues.isEmpty {
                lineArt.append(ProfileLineArt(fill: fill, fillRule: fillRule, subpaths: parsed.subpaths))
            }
        }

        if regionPaths.isEmpty { error("svg.no_regions", "The regions group has no fillable regions.") }
        if regionPaths.count > maxRegions { error("svg.too_many_regions", "More than \(maxRegions) regions.") }
        if pointCount > maxPathPoints { error("svg.too_many_points", "More than \(maxPathPoints) path points.") }

        if let viewBox {
            let shapes = regions.map { ($0.id, $0.subpaths) } + lineArt.enumerated().map { ("lineart[\($0.offset)]", $0.element.subpaths) }
            for (location, subpaths) in shapes {
                let polygons = subpaths.map { Flattener.polygon($0) }
                let b = Polygons.bounds(polygons)
                if b.minX < -viewBoxEpsilon || b.minY < -viewBoxEpsilon || b.maxX > viewBox.width + viewBoxEpsilon || b.maxY > viewBox.height + viewBoxEpsilon {
                    error("geometry.outside_viewbox", "Geometry extends outside the viewBox.", location)
                }
                if polygons.contains(where: { abs(signedArea($0)) < minSubpathArea }) {
                    error("geometry.zero_area", "A subpath encloses no area.", location)
                }
            }
        }

        guard issues.isEmpty, let viewBox, let illustrationID, let version else { throw .invalid(issues) }
        return ProfileDocument(illustrationID: illustrationID, version: version, viewBox: viewBox, regions: regions, lineArt: lineArt)
    }

    // MARK: - Element and attribute rules (§2.4)

    enum Context { case root, regions, lineart, other }

    static let allowedElements: Set<String> = ["svg", "g", "path", "title", "desc"]
    static let allowedAttributes: [String: Set<String>] = [
        "svg": ["viewBox", "width", "height", "version", "data-colorino-id", "data-colorino-version"],
        "g": ["id"],
        "regionPath": ["id", "d", "fill-rule"],
        "lineartPath": ["id", "d", "fill", "fill-rule"],
        "title": [],
        "desc": [],
    ]

    static func isDescriptive(_ e: XMLElementNode) -> Bool { e.name == "title" || e.name == "desc" }

    static func checkElements(_ element: XMLElementNode, context: Context, _ issues: inout [ProfileIssue]) {
        let location = element.attributes["id"] ?? "line \(element.line)"
        guard allowedElements.contains(element.name) else {
            issues.append(ProfileIssue(code: "svg.element_not_allowed", message: "Element <\(element.name)> is not allowed by the profile.", where: "line \(element.line)"))
            return
        }
        let key = element.name == "path" ? (context == .lineart ? "lineartPath" : "regionPath") : element.name
        let allowed = allowedAttributes[key] ?? []
        for name in element.attributes.keys.sorted() where !allowed.contains(name) && name != "xmlns" && !name.hasPrefix("xmlns:") {
            let (code, message): (String, String) = switch name {
            case "transform": ("svg.transform_not_allowed", "transform attributes are not allowed.")
            case "style", "class": ("svg.style_not_allowed", "\"\(name)\" is not allowed.")
            case _ where name.hasPrefix("stroke"): ("svg.stroke_not_allowed", "\"\(name)\" is not allowed; expand strokes.")
            case _ where name == "href" || name.hasSuffix(":href"): ("svg.external_reference", "References to other resources are not allowed.")
            default: ("svg.attribute_not_allowed", "Attribute \"\(name)\" is not allowed on <\(element.name)>.")
            }
            issues.append(ProfileIssue(code: code, message: message, where: location))
        }
        if !element.text.isEmpty, !isDescriptive(element) {
            issues.append(ProfileIssue(code: "svg.structure", message: "Text content is not allowed inside <\(element.name)>.", where: location))
        }
        for child in element.children {
            let childContext: Context = element.name == "g" && element.attributes["id"] == "regions" ? .regions
                : element.name == "g" && element.attributes["id"] == "lineart" ? .lineart : .other
            checkElements(child, context: childContext, &issues)
        }
    }

    static func signedArea(_ polygon: [Point]) -> Double {
        var a = 0.0
        for i in 0 ..< polygon.count {
            let p = polygon[i], q = polygon[(i + 1) % polygon.count]
            a += p.x * q.y - q.x * p.y
        }
        return a / 2
    }
}
