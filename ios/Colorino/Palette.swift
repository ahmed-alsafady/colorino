import ColoringCore
import SwiftUI

/// One crayon in the child's palette. Names are spoken by VoiceOver in the
/// app language. Arabic names need a native-speaker review before release.
struct PaletteColor: Identifiable, Hashable {
    let id: String
    let color: RGBColor
    let name: String
    let arabicName: String
}

/// The coloring palette is content, not brand (docs/BRAND.md §5): bright
/// crayons, a full range of skin tones, brown, black, grey and white.
enum Palette {
    static let colors: [PaletteColor] = [
        crayon("red", "#E63946", "Red", "أحمر"),
        crayon("pink", "#FF8FB1", "Pink", "زهري"),
        crayon("orange", "#FF8A3D", "Orange", "برتقالي"),
        crayon("peach", "#FFBFA8", "Peach", "خوخي"),
        crayon("yellow", "#FFD93D", "Yellow", "أصفر"),
        crayon("light_yellow", "#FFF1A8", "Light yellow", "أصفر فاتح"),
        crayon("light_green", "#9BD770", "Light green", "أخضر فاتح"),
        crayon("green", "#3FA34D", "Green", "أخضر"),
        crayon("mint", "#A8E6CF", "Mint", "نعناعي"),
        crayon("teal", "#1F9D8A", "Teal", "فيروزي"),
        crayon("sky", "#A9DDF5", "Sky blue", "أزرق سماوي"),
        crayon("blue", "#2C7FD6", "Blue", "أزرق"),
        crayon("dark_blue", "#27408B", "Dark blue", "أزرق داكن"),
        crayon("lavender", "#B9A7F5", "Lavender", "خزامي"),
        crayon("purple", "#6A4FE0", "Purple", "بنفسجي"),
        crayon("magenta", "#C04BC0", "Magenta", "أرجواني"),
        crayon("skin_1", "#FDE7D6", "Very light skin", "بشرة فاتحة جدًا"),
        crayon("skin_2", "#F5CBA7", "Light skin", "بشرة فاتحة"),
        crayon("skin_3", "#E0A57A", "Medium skin", "بشرة متوسطة"),
        crayon("skin_4", "#C68642", "Tan skin", "بشرة حنطية"),
        crayon("skin_5", "#8D5524", "Brown skin", "بشرة سمراء"),
        crayon("skin_6", "#5A3A22", "Dark skin", "بشرة داكنة"),
        crayon("brown", "#8B5A2B", "Brown", "بني"),
        crayon("grey", "#9E9E9E", "Grey", "رمادي"),
        crayon("black", "#2B2B2B", "Black", "أسود"),
        crayon("white", "#FFFFFF", "White", "أبيض"),
    ]

    private static func crayon(_ id: String, _ hex: String, _ name: String, _ arabic: String) -> PaletteColor {
        PaletteColor(id: id, color: RGBColor(hex: hex)!, name: name, arabicName: arabic)
    }
}

extension RGBColor {
    var swiftUIColor: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }

    /// The nearest 8-bit sRGB color to a SwiftUI color (custom color picker).
    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt8 { UInt8(max(0, min(255, (v * 255).rounded()))) }
        self.init(red: byte(r), green: byte(g), blue: byte(b))
    }
}
