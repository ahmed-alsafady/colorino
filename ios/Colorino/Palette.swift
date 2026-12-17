import ColoringCore
import SwiftUI

/// The Milestone 01 palette: twelve soft pastels. Names feed VoiceOver;
/// Arabic names are used once the language service lands (step 11).
struct PaletteColor: Identifiable, Hashable {
    let id: String
    let color: RGBColor
    let name: String
    let arabicName: String
}

enum Palette {
    static let colors: [PaletteColor] = [
        PaletteColor(id: "strawberry", color: RGBColor(hex: "#FFADAD")!, name: "Strawberry", arabicName: "فراولة"),
        PaletteColor(id: "peach", color: RGBColor(hex: "#FFD6A5")!, name: "Peach", arabicName: "خوخ"),
        PaletteColor(id: "lemon", color: RGBColor(hex: "#FDFFB6")!, name: "Lemon", arabicName: "ليمون"),
        PaletteColor(id: "mint", color: RGBColor(hex: "#CAFFBF")!, name: "Mint", arabicName: "نعناع"),
        PaletteColor(id: "sky", color: RGBColor(hex: "#9BF6FF")!, name: "Sky", arabicName: "سماء"),
        PaletteColor(id: "blueberry", color: RGBColor(hex: "#A0C4FF")!, name: "Blueberry", arabicName: "توت أزرق"),
        PaletteColor(id: "lavender", color: RGBColor(hex: "#BDB2FF")!, name: "Lavender", arabicName: "خزامى"),
        PaletteColor(id: "bubblegum", color: RGBColor(hex: "#FFC6FF")!, name: "Bubblegum", arabicName: "علكة"),
        PaletteColor(id: "sand", color: RGBColor(hex: "#E9D8A6")!, name: "Sand", arabicName: "رمل"),
        PaletteColor(id: "seafoam", color: RGBColor(hex: "#B5EAD7")!, name: "Seafoam", arabicName: "زبد البحر"),
        PaletteColor(id: "cocoa", color: RGBColor(hex: "#D7B49E")!, name: "Cocoa", arabicName: "كاكاو"),
        PaletteColor(id: "cloud", color: RGBColor(hex: "#E2E2E2")!, name: "Cloud", arabicName: "غيمة"),
    ]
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
