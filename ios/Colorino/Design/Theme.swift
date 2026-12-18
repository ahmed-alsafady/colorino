import SwiftUI

/// Brand design tokens (brand/tokens/colorino.tokens.json, docs/BRAND.md).
/// Views use these names, never raw values.
enum Brand {
    // MARK: Color

    static let cream = Color(hex: 0xFFF9F2)
    static let lavenderMist = Color(hex: 0xF1ECFA)
    static let white = Color.white
    static let plum = Color(hex: 0x3E3654)
    static let plumSoft = Color(hex: 0x6B6480)
    static let grape = Color(hex: 0x6A4FE0)
    static let grapeEdge = Color(hex: 0x4E36B8)
    static let neutralEdge = Color(hex: 0xE2DAF0)

    static let tangerine = Color(hex: 0xFF8A3D)
    static let sunny = Color(hex: 0xF2B705)
    static let berry = Color(hex: 0xE0457B)
    static let teal = Color(hex: 0x1F9D8A)
    static let ocean = Color(hex: 0x2C7FD6)

    /// Pastel surfaces (tool chips, tiles, panels) and their sticker edges.
    enum Pastel: String, CaseIterable {
        case lavender, mint, peach, butter, sky

        var surface: Color {
            switch self {
            case .lavender: Color(hex: 0xB9A7F5)
            case .mint: Color(hex: 0xA8E6CF)
            case .peach: Color(hex: 0xFFBFA8)
            case .butter: Color(hex: 0xFFE49A)
            case .sky: Color(hex: 0xA9DDF5)
            }
        }

        var edge: Color {
            switch self {
            case .lavender: Color(hex: 0x9884DB)
            case .mint: Color(hex: 0x7CC7AB)
            case .peach: Color(hex: 0xE59C82)
            case .butter: Color(hex: 0xE3C46E)
            case .sky: Color(hex: 0x7FB9D6)
            }
        }
    }

    // MARK: Shape and depth

    enum Radius {
        static let small: CGFloat = 12
        static let tile: CGFloat = 20
        static let card: CGFloat = 28
    }

    enum Depth {
        static let edge: CGFloat = 4
        static let edgeLarge: CGFloat = 6
        static let pressOffset: CGFloat = 3
        static let ring: CGFloat = 4
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    /// Minimum touch sizes (ADR 004).
    enum Touch {
        static let childTool: CGFloat = 56
        static let childPrimary: CGFloat = 64
        static let childGap: CGFloat = 12
        static let parent: CGFloat = 44
    }

    /// Sizes that grow on a large screen (ADR 015). Read them through
    /// `@LayoutMetrics`, never by asking which device this is.
    struct Metrics: Equatable {
        let layout: LayoutClass
        /// Square child tool buttons (top bar, keypad, shelves).
        let childTool: CGFloat
        /// Small grown-up badges on cards (print, shop).
        let parentBadge: CGFloat
        /// Page thumbnails on shelves (3:4).
        let shelfThumbnail: CGSize
        /// The large thumbnail on a single-page screen (3:4).
        let heroThumbnail: CGSize
        /// Narrowest card in an adaptive grid of pages.
        let gridMinimum: CGFloat
        /// Space between the screen edge and its content.
        let screenPadding: CGFloat
        /// Rino next to a message.
        let mascot: CGFloat
        /// Widest a single column of text and buttons gets.
        let readableWidth: CGFloat
        /// A book card on Home and Books; its fanned cover scales with it.
        let bookCard: CGFloat
        /// Widest a whole tab's content gets (Shop, name maker).
        let pageWidth: CGFloat

        var bookCoverScale: CGFloat { bookCard / 300 }

        static let compact = Metrics(
            layout: .compact,
            childTool: Touch.childTool,
            parentBadge: Touch.parent,
            shelfThumbnail: CGSize(width: 120, height: 160),
            heroThumbnail: CGSize(width: 210, height: 280),
            gridMinimum: 150,
            screenPadding: Spacing.l,
            mascot: 64,
            readableWidth: 520,
            bookCard: 300,
            pageWidth: 720
        )

        static let regular = Metrics(
            layout: .regular,
            childTool: 68,
            parentBadge: 52,
            shelfThumbnail: CGSize(width: 168, height: 224),
            heroThumbnail: CGSize(width: 300, height: 400),
            gridMinimum: 200,
            screenPadding: Spacing.xxl,
            mascot: 88,
            readableWidth: 680,
            bookCard: 380,
            pageWidth: 900
        )

        static func of(_ layout: LayoutClass) -> Metrics {
            layout == .regular ? .regular : .compact
        }
    }

    /// Springy and short (docs/BRAND.md §8).
    static var spring: Animation { .spring(response: 0.35, dampingFraction: 0.6) }
}

/// How much room a screen has (ADR 015). Regular only when the window is
/// regular in both directions: an iPad full screen or a wide Split View.
/// A phone in landscape, Slide Over and a narrow Split View stay compact.
enum LayoutClass: Equatable {
    case compact, regular

    init(horizontal: UserInterfaceSizeClass?, vertical: UserInterfaceSizeClass?) {
        self = horizontal == .regular && vertical == .regular ? .regular : .compact
    }
}

/// The brand sizes for the window this view is in. It follows the size
/// classes, so it changes live when the window is resized or rotated and is
/// compact inside a form sheet.
@propertyWrapper
struct LayoutMetrics: DynamicProperty {
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical

    init() {}

    var wrappedValue: Brand.Metrics {
        .of(LayoutClass(horizontal: horizontal, vertical: vertical))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Typography

/// Text roles from the typography tokens. English uses Nunito; Arabic uses
/// Baloo Bhaijaan 2 for display roles and Tajawal for reading roles, one step
/// larger. Every role scales with Dynamic Type.
enum TextRole {
    case display, title, headline, body, label, caption

    func font(arabic: Bool) -> Font {
        let (name, size, style) = spec(arabic: arabic)
        return .custom(name, size: size, relativeTo: style)
    }

    func spec(arabic: Bool) -> (String, CGFloat, Font.TextStyle) {
        switch (self, arabic) {
        case (.display, false): ("Nunito-ExtraBold", 40, .largeTitle)
        case (.display, true): ("BalooBhaijaan2-ExtraBold", 40, .largeTitle)
        case (.title, false): ("Nunito-ExtraBold", 28, .title)
        case (.title, true): ("BalooBhaijaan2-Bold", 28, .title)
        case (.headline, false): ("Nunito-Bold", 22, .title3)
        case (.headline, true): ("BalooBhaijaan2-Bold", 22, .title3)
        case (.body, false): ("Nunito-Regular", 17, .body)
        case (.body, true): ("Tajawal-Regular", 18, .body)
        case (.label, false): ("Nunito-Bold", 15, .callout)
        case (.label, true): ("Tajawal-Bold", 16, .callout)
        case (.caption, false): ("Nunito-Regular", 13, .caption)
        case (.caption, true): ("Tajawal-Medium", 14, .caption)
        }
    }
}

private struct BrandFont: ViewModifier {
    let role: TextRole
    @Environment(LanguageService.self) private var lang

    func body(content: Content) -> some View {
        content.font(role.font(arabic: lang.language == .ar))
    }
}

extension View {
    /// Sets the brand font for a text role in the app's current language.
    func brandFont(_ role: TextRole) -> some View {
        modifier(BrandFont(role: role))
    }
}

// MARK: - Sticker surfaces

/// A rounded surface with a solid darker bottom edge ("sticker" depth, no blur).
struct StickerBackground: View {
    var fill: Color
    var edge: Color
    var radius: CGFloat = Brand.Radius.tile
    var depth: CGFloat = Brand.Depth.edge
    var pressed = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(edge)
                .offset(y: depth)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
                .offset(y: pressed ? min(Brand.Depth.pressOffset, depth) : 0)
        }
    }
}

/// A child-sized square tool button: pastel sticker, plum icon, grape ring
/// and a check when selected (selection is never shown by color alone).
struct StickerButtonStyle: ButtonStyle {
    var pastel: Brand.Pastel
    /// Leave out for the child tool size of this window (larger on iPad).
    var fixedSize: CGFloat?
    var selected: Bool

    init(pastel: Brand.Pastel = .lavender, size: CGFloat? = nil, selected: Bool = false) {
        self.pastel = pastel
        self.fixedSize = size
        self.selected = selected
    }

    func makeBody(configuration: Configuration) -> some View {
        StickerButtonBody(
            label: configuration.label,
            pressed: configuration.isPressed,
            pastel: pastel,
            fixedSize: fixedSize,
            selected: selected
        )
    }
}

/// The look of a `StickerButtonStyle` button. A view of its own so it can
/// read the window's layout metrics.
private struct StickerButtonBody<Content: View>: View {
    let label: Content
    let pressed: Bool
    let pastel: Brand.Pastel
    let fixedSize: CGFloat?
    let selected: Bool
    @Environment(\.isEnabled) private var isEnabled
    @LayoutMetrics private var metrics

    var body: some View {
        let size = fixedSize ?? metrics.childTool
        label
            .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
            .foregroundStyle(Brand.plum)
            .frame(width: size, height: size)
            .offset(y: pressed ? Brand.Depth.pressOffset : 0)
            .background(
                StickerBackground(
                    fill: selected ? Brand.white : pastel.surface,
                    edge: pastel.edge,
                    radius: size * 0.32,
                    pressed: pressed
                )
            )
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: size * 0.32 + 3, style: .continuous)
                        .strokeBorder(Brand.grape, lineWidth: Brand.Depth.ring)
                        .padding(-3)
                }
            }
            .overlay(alignment: .topTrailing) {
                if selected { SelectionCheck().offset(x: 8, y: -8) }
            }
            .opacity(isEnabled ? 1 : 0.4)
            .padding(.bottom, Brand.Depth.edge)
            .animation(.easeOut(duration: 0.12), value: pressed)
            .contentShape(Rectangle())
    }
}

/// The small grape check badge that marks a selected control.
struct SelectionCheck: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(Circle().fill(Brand.grape))
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// The grape primary action used in the parent area.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Brand.grape
    var edge: Color = Brand.grapeEdge
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, Brand.Spacing.xl)
            .frame(minHeight: 52)
            .frame(maxWidth: .infinity)
            .offset(y: pressed ? Brand.Depth.pressOffset : 0)
            .background(StickerBackground(fill: fill, edge: edge, radius: 26, pressed: pressed))
            .padding(.bottom, Brand.Depth.edge)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}
