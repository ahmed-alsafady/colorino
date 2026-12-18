import ColoringCore
import CoreGraphics
import CoreText
import Foundation
import SVGProfile

/// A generated name page: its profile SVG and manifest, ready to store.
public struct GeneratedNamePage: Sendable {
    public let pageID: String
    public let svg: Data
    public let manifest: Data
    /// Letter regions in paint order with the text each one stands for.
    public let letters: [(id: String, text: String)]
}

public enum NamePageError: Error, Equatable, Sendable {
    /// The name cannot be drawn (spec/name-pages-v1.md §2.2, §4, §5.5).
    case name(NameError)
    /// The number of names does not match the template.
    case wrongNameCount
    case fontUnreadable
    /// The written page failed the profile reader. Never expected; a bug.
    case invalidOutput([String])
}

/// Builds name pages on the device (spec/name-pages-v1.md §4–§5): CoreText
/// shapes the name with the bundled font, `NameLayout` places it in the
/// template's box, every glyph becomes a region and the stroked, merged
/// letter outlines become one line-art path.
public final class NamePageGenerator: @unchecked Sendable {
    /// Immutable after init; CoreText fonts are safe to share between threads.
    private let font: CTFont
    static let em = 1000.0
    static let lineColor = RGBColor(red: 0x3E, green: 0x36, blue: 0x54)

    public init(fontURL: URL) throws {
        guard let provider = CGDataProvider(url: fontURL as CFURL), let cgFont = CGFont(provider) else {
            throw NamePageError.fontUnreadable
        }
        font = CTFontCreateWithGraphicsFont(cgFont, Self.em, nil, nil)
    }

    // MARK: Shaping

    struct ShapedGlyph {
        /// Outline in line coordinates: font units at an em of 1000, baseline y = 0, y down.
        let path: CGPath
        let text: String
    }

    struct ShapedLine {
        let text: String
        let ink: NameLayout.InkBox
        let glyphs: [ShapedGlyph]
    }

    /// True when the font has a glyph for every character of `text`.
    func covers(_ text: String) -> Bool {
        let units = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        return CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count)
    }

    func shape(_ text: String, script: NameScript, trackingEm: Double) throws(NamePageError) -> ShapedLine {
        var attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        if script == .latin {
            attributes[NSAttributedString.Key(kCTKernAttributeName as String)] = NSNumber(value: trackingEm * Self.em)
        }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let utf16 = Array(text.utf16)
        let fontName = CTFontCopyPostScriptName(font) as String

        var raw: [(glyph: CGGlyph, position: CGPoint, index: Int, font: CTFont)] = []
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            let runAttributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = runAttributes[kCTFontAttributeName as String] else { throw .name(.invalidCharacter) }
            let runFont = value as! CTFont
            // A fallback font means a character our font cannot draw.
            guard CTFontCopyPostScriptName(runFont) as String == fontName else { throw .name(.invalidCharacter) }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            var indices = [CFIndex](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            CTRunGetStringIndices(run, CFRange(location: 0, length: 0), &indices)
            for i in 0 ..< count {
                raw.append((glyphs[i], positions[i], indices[i], runFont))
            }
        }

        let starts = Set(raw.map(\.index)).sorted()
        var shaped: [ShapedGlyph] = []
        var ink: CGRect = .null
        for g in raw {
            var flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: g.position.x, ty: -g.position.y)
            guard let path = CTFontCreatePathForGlyph(g.font, g.glyph, &flip), !path.isEmpty else { continue }
            let bounds = path.boundingBoxOfPath
            guard !bounds.isNull, bounds.width > 0, bounds.height > 0 else { continue }
            let end = starts.first { $0 > g.index } ?? utf16.count
            let label = String(utf16CodeUnits: Array(utf16[g.index ..< end]), count: end - g.index)
                .trimmingCharacters(in: .whitespaces)
            shaped.append(ShapedGlyph(path: path, text: label))
            ink = ink.union(bounds)
        }
        guard !shaped.isEmpty else { throw .name(.invalidCharacter) }
        return ShapedLine(
            text: text,
            ink: NameLayout.InkBox(minX: ink.minX, minY: ink.minY, maxX: ink.maxX, maxY: ink.maxY),
            glyphs: shaped
        )
    }

    // MARK: Page

    /// A region the page adds on top of the template, with its manifest labels.
    private struct AddedRegion {
        let path: ProfileWriter.RegionPath
        let en: String
        let ar: String
    }

    static let maxRegions = 300

    /// Builds the page. `names` must already have passed `NameRules.check`.
    public func generate(pageID: String, names: [CheckedName], template bundle: NameTemplateBundle) throws(NamePageError) -> GeneratedNamePage {
        let template = bundle.template
        guard names.count == template.names, names.count == template.boxes.count else { throw .wrongNameCount }
        if template.style == .letterBalloons || template.style == .patterns, names.count != 1 { throw .wrongNameCount }
        let viewBox = bundle.document.viewBox

        var added: [AddedRegion] = []
        var letters: [(id: String, text: String)] = []
        /// Shapes outlined with a band `line_width` wide (§5.2).
        var outlined: [CGPath] = []
        /// Bands that are already stroked (strings, pattern pieces).
        let extraBands = CGMutablePath()

        func letterRegion(_ id: String, _ text: String, _ subpaths: [Subpath]) -> AddedRegion {
            letters.append((id, text))
            return AddedRegion(path: .init(id: id, fillRule: .nonzero, subpaths: subpaths), en: "Letter \(text)", ar: "حرف \(text)")
        }

        if template.style == .letterBalloons {
            try buildBalloons(names[0], template: template, viewBox: viewBox, added: &added, outlined: &outlined, extraBands: extraBands, letterRegion: letterRegion)
        } else {
            var patternLetters: [(region: AddedRegion, glyph: CGPath, unit: Double, box: NameLayout.Box)] = []
            for (k, checked) in names.enumerated() {
                guard covers(checked.name.replacingOccurrences(of: " ", with: "")) else { throw .name(.invalidCharacter) }
                var cache: [String: ShapedLine] = [:]
                func shaped(_ text: String) throws(NamePageError) -> ShapedLine {
                    if let hit = cache[text] { return hit }
                    let line = try shape(text, script: checked.script, trackingEm: template.trackingEm)
                    cache[text] = line
                    return line
                }
                var candidates: [[ShapedLine]] = []
                for texts in NameRules.lineCandidates(checked.name) {
                    var lines: [ShapedLine] = []
                    for text in texts { lines.append(try shaped(text)) }
                    candidates.append(lines)
                }
                let layoutCandidates = candidates.map { $0.map { NameLayout.Line(text: $0.text, ink: $0.ink) } }
                let box = template.boxes[k]
                let placement: NameLayout.Placement
                switch NameLayout.layout(layoutCandidates, box: box, params: template.layoutParams) {
                case let .success(p): placement = p
                case let .failure(error): throw .name(error)
                }
                var number = 0
                for (i, line) in candidates[placement.candidate].enumerated() {
                    let origin = placement.origins[i]
                    var t = CGAffineTransform(a: placement.scale, b: 0, c: 0, d: placement.scale, tx: origin.x, ty: origin.y)
                    for glyph in line.glyphs {
                        guard var placed = glyph.path.copy(using: &t) else { continue }
                        if template.style == .arc, let radius = template.arcRadius {
                            placed = NameStyles.bent(placed, box: box, radius: radius)
                        }
                        let subpaths = ProfileWriter.subpaths(of: placed, viewBox: viewBox)
                        guard !subpaths.isEmpty else { continue }
                        number += 1
                        let region = letterRegion(String(format: "name%d_letter_%02d", k + 1, number), glyph.text, subpaths)
                        outlined.append(placed)
                        if template.style == .patterns {
                            patternLetters.append((region, placed, 0.11 * placement.scale * Self.em, box))
                        } else {
                            added.append(region)
                        }
                    }
                }
            }
            if template.style == .patterns {
                added += patternRegions(patternLetters, template: template, decorations: bundle.document.regions.count, viewBox: viewBox, extraBands: extraBands)
            }
        }

        // One merged outline for the whole page (§5.2).
        var outline: CGPath?
        for shape in outlined {
            let band = shape.copy(strokingWithWidth: template.lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 4)
            outline = outline.map { $0.union(band, using: .winding) } ?? band
        }
        if !extraBands.isEmpty {
            let extras = extraBands.normalized(using: .winding)
            outline = outline.map { $0.union(extras, using: .winding) } ?? extras
        }

        let regions = bundle.document.regions.map { ProfileWriter.RegionPath(id: $0.id, fillRule: $0.fillRule, subpaths: $0.subpaths) }
            + added.map(\.path)
        var lineArt = bundle.document.lineArt.map { ProfileWriter.LineArtPath(fill: $0.fill, fillRule: $0.fillRule, subpaths: $0.subpaths) }
        if let outline {
            // Merged contours never overlap, so even-odd fills exactly the bands.
            lineArt.append(.init(fill: Self.lineColor, fillRule: .evenodd, subpaths: ProfileWriter.subpaths(of: outline, viewBox: viewBox)))
        }

        let svgText = ProfileWriter.svg(id: pageID, viewBox: viewBox, regions: regions, lineArt: lineArt)
        let svg = Data(svgText.utf8)
        do {
            _ = try ProfileReader.read(svg)
        } catch {
            throw .invalidOutput(error.issues.map(\.code))
        }

        let manifest = NamePageManifest(
            pageID: pageID,
            viewBox: viewBox,
            svgSHA256: ProfileWriter.sha256(svg),
            title: .init(en: names.map(\.name).joined(separator: " & "), ar: names.map(\.name).joined(separator: " و ")),
            regions: bundle.manifest.regions.map { .init(id: $0.id, defaultColor: $0.defaultColor.hex, label: .init(en: $0.label.en, ar: $0.label.ar)) }
                + added.map { .init(id: $0.path.id, defaultColor: RGBColor.white.hex, label: .init(en: $0.en, ar: $0.ar)) },
            notes: "Name page generated on the device from template \(template.templateID) v\(template.version)."
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let manifestData = try? encoder.encode(manifest) else { throw .invalidOutput(["manifest.encode"]) }
        return GeneratedNamePage(pageID: pageID, svg: svg, manifest: manifestData, letters: letters)
    }

    // MARK: Styles

    /// Letter balloons (§4.2): every letter shaped alone, in its own balloon.
    private func buildBalloons(
        _ checked: CheckedName,
        template: NameTemplate,
        viewBox: Size,
        added: inout [AddedRegion],
        outlined: inout [CGPath],
        extraBands: CGMutablePath,
        letterRegion: (String, String, [Subpath]) -> AddedRegion
    ) throws(NamePageError) {
        let characters = checked.name.filter { !$0.isWhitespace && $0 != "-" && $0 != "'" }
        guard covers(String(characters)) else { throw .name(.invalidCharacter) }
        var shapes: [ShapedLine] = []
        for character in characters {
            shapes.append(try shape(String(character), script: checked.script, trackingEm: 0))
        }
        let layout: NameLayout.Balloons
        switch NameLayout.balloons(
            shapes.map(\.ink), box: template.boxes[0], lineWidth: template.lineWidth,
            maxEm: template.maxEm, minEm: template.minEm, rightToLeft: checked.script == .arabic
        ) {
        case let .success(l): layout = l
        case let .failure(error): throw .name(error)
        }
        var balloons: [AddedRegion] = []
        var letterRegions: [AddedRegion] = []
        for (j, (character, line)) in zip(characters, shapes).enumerated() {
            let b = layout.balloons[j]
            let text = String(character)
            let number = String(format: "%02d", j + 1)
            let body = NameStyles.balloon(b, rx: layout.rx, ry: layout.ry)
            balloons.append(AddedRegion(
                path: .init(id: "name1_balloon_\(number)", fillRule: .nonzero, subpaths: ProfileWriter.subpaths(of: body, viewBox: viewBox)),
                en: "Balloon \(text)", ar: "بالون \(text)"
            ))
            outlined.append(body.normalized(using: .winding))
            let string = NameStyles.string(b, rx: layout.rx, ry: layout.ry, cellWidth: layout.cellWidth)
            extraBands.addPath(string.copy(strokingWithWidth: 0.6 * template.lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 4))

            let t = CGAffineTransform(a: layout.scale, b: 0, c: 0, d: layout.scale, tx: b.originX, ty: b.originY)
            let letter = CGMutablePath()
            for glyph in line.glyphs { letter.addPath(glyph.path, transform: t) }
            let subpaths = ProfileWriter.subpaths(of: letter, viewBox: viewBox)
            guard !subpaths.isEmpty else { continue }
            letterRegions.append(letterRegion("name1_letter_\(number)", text, subpaths))
            outlined.append(letter)
        }
        added += balloons + letterRegions
    }

    /// Pattern pieces (§4.3), each letter followed by its pieces, within the
    /// profile's region limit.
    private func patternRegions(
        _ letters: [(region: AddedRegion, glyph: CGPath, unit: Double, box: NameLayout.Box)],
        template: NameTemplate,
        decorations: Int,
        viewBox: Size,
        extraBands: CGMutablePath
    ) -> [AddedRegion] {
        var budget = Self.maxRegions - decorations - letters.count
        var out: [AddedRegion] = []
        for (j, letter) in letters.enumerated() {
            out.append(letter.region)
            let u = letter.unit
            let kind = NameStyles.Pattern(rawValue: j % 3)!
            let shape = NameStyles.pattern(kind, covering: letter.glyph.boundingBoxOfPath, anchorX: letter.box.x, anchorY: letter.box.y, unit: u)
            let pieces = letter.glyph.intersection(shape, using: .winding).componentsSeparated(using: .winding)
            var number = 0
            let text = String(letter.region.en.dropFirst("Letter ".count))
            for piece in pieces where budget > 0 {
                guard NameStyles.area(piece, viewBox: viewBox) >= 0.35 * u * u else { continue }
                let subpaths = ProfileWriter.subpaths(of: piece, viewBox: viewBox)
                guard !subpaths.isEmpty else { continue }
                number += 1
                budget -= 1
                out.append(AddedRegion(
                    path: .init(id: "\(letter.region.path.id)_part_\(String(format: "%02d", number))", fillRule: .nonzero, subpaths: subpaths),
                    en: "Pattern on \(text)", ar: "نقش على \(text)"
                ))
                extraBands.addPath(piece.copy(strokingWithWidth: 0.5 * template.lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 4))
            }
        }
        return out
    }
}

/// The manifest written beside a generated page (schema
/// spec/schemas/illustration-manifest-v1.schema.json).
package struct NamePageManifest: Encodable {
    package struct Text: Encodable {
        let en: String
        let ar: String

        package init(en: String, ar: String) {
            self.en = en
            self.ar = ar
        }
    }

    package struct Region: Encodable {
        let id: String
        let defaultColor: String
        let label: Text

        package init(id: String, defaultColor: String, label: Text) {
            self.id = id
            self.defaultColor = defaultColor
            self.label = label
        }

        enum CodingKeys: String, CodingKey {
            case id, label
            case defaultColor = "default_color"
        }
    }

    struct License: Encodable {
        let owner: String
        let terms: String
        let notes: String
    }

    let illustrationID: String
    let version: Int
    let profileVersion = 1
    let viewBox: [Double]
    let svgFile: String
    let svgSHA256: String
    let title: Text
    let regions: [Region]
    let license: License

    enum CodingKeys: String, CodingKey {
        case version, title, regions, license
        case illustrationID = "illustration_id"
        case profileVersion = "profile_version"
        case viewBox = "view_box"
        case svgFile = "svg_file"
        case svgSHA256 = "svg_sha256"
    }

    package init(pageID: String, version: Int = 1, viewBox: Size, svgSHA256: String, title: Text, regions: [Region], notes: String,
                 terms: String = "Original work created for Colorino. All rights reserved.") {
        illustrationID = pageID
        self.version = version
        self.viewBox = [0, 0, viewBox.width, viewBox.height]
        svgFile = "\(pageID).svg"
        self.svgSHA256 = svgSHA256
        self.title = title
        self.regions = regions
        license = License(owner: "Colorino", terms: terms, notes: notes)
    }
}
