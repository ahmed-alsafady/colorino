import ColoringCore
import CryptoKit
import Foundation

/// The manifest that ships beside each illustration (spec/svg-profile-v1.md §13,
/// schema spec/schemas/illustration-manifest-v1.schema.json). Only the fields
/// the app uses are typed; the content pipeline validates the rest.
public struct IllustrationManifest: Decodable, Equatable, Sendable {
    public struct LocalizedText: Decodable, Equatable, Sendable {
        public let en: String
        public let ar: String

        public func text(for languageCode: String) -> String {
            languageCode == "ar" ? ar : en
        }
    }

    public struct Region: Decodable, Equatable, Sendable {
        public let id: String
        public let defaultColor: RGBColor
        public let label: LocalizedText

        enum CodingKeys: String, CodingKey {
            case id, label
            case defaultColor = "default_color"
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id)
            label = try c.decode(LocalizedText.self, forKey: .label)
            let hex = try c.decode(String.self, forKey: .defaultColor)
            guard let color = RGBColor(hex: hex) else {
                throw DecodingError.dataCorruptedError(forKey: .defaultColor, in: c, debugDescription: "Not a #RRGGBB color: \(hex)")
            }
            defaultColor = color
        }
    }

    public let illustrationID: String
    public let version: Int
    public let svgFile: String
    public let svgSHA256: String
    public let title: LocalizedText
    public let regions: [Region]
    public let retiredRegions: [String]
    public let geometryCompatibleWith: [Int]

    enum CodingKeys: String, CodingKey {
        case version, title, regions
        case illustrationID = "illustration_id"
        case svgFile = "svg_file"
        case svgSHA256 = "svg_sha256"
        case retiredRegions = "retired_regions"
        case geometryCompatibleWith = "geometry_compatible_with"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        illustrationID = try c.decode(String.self, forKey: .illustrationID)
        version = try c.decode(Int.self, forKey: .version)
        svgFile = try c.decode(String.self, forKey: .svgFile)
        svgSHA256 = try c.decode(String.self, forKey: .svgSHA256)
        title = try c.decode(LocalizedText.self, forKey: .title)
        regions = try c.decode([Region].self, forKey: .regions)
        retiredRegions = try c.decodeIfPresent([String].self, forKey: .retiredRegions) ?? []
        geometryCompatibleWith = try c.decodeIfPresent([Int].self, forKey: .geometryCompatibleWith) ?? []
    }

    public static func decode(_ data: Data) throws -> IllustrationManifest {
        try JSONDecoder().decode(IllustrationManifest.self, from: data)
    }

    /// Default fill color per region id.
    public var defaultColors: [String: RGBColor] {
        Dictionary(uniqueKeysWithValues: regions.map { ($0.id, $0.defaultColor) })
    }

    /// True when the SVG bytes are exactly the file this manifest describes.
    public func matches(svg data: Data) -> Bool {
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return digest == svgSHA256.lowercased()
    }

    /// True when the manifest and the parsed SVG agree (id, version, region set).
    public func matches(_ document: ProfileDocument) -> Bool {
        illustrationID == document.illustrationID
            && version == document.version
            && Set(regions.map(\.id)) == Set(document.regionIDs)
    }
}
