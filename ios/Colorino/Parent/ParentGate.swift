import SwiftUI

/// The parental gate in front of the parent area, printing and sharing
/// (Kids-category rules; docs/BRAND.md §12). A grown-up answers a
/// multiplication question on a keypad. Once passed, it stays open for a few
/// minutes so a parent is not asked twice in a row.
@MainActor
@Observable
final class ParentGate {
    static let openFor: TimeInterval = 5 * 60

    var isPresented = false
    @ObservationIgnored private var passedAt: Date?
    @ObservationIgnored private var pending: (@MainActor () -> Void)?
    private let alwaysOpen: Bool

    init(alwaysOpen: Bool = false) {
        self.alwaysOpen = alwaysOpen
    }

    var isOpen: Bool {
        alwaysOpen || passedAt.map { Date().timeIntervalSince($0) < Self.openFor } ?? false
    }

    /// Runs `action` now if the gate is open, otherwise after a grown-up passes it.
    func request(_ action: @escaping @MainActor () -> Void) {
        if isOpen {
            action()
        } else {
            pending = action
            isPresented = true
        }
    }

    func passed() {
        passedAt = Date()
        isPresented = false
    }

    /// Called when the gate sheet has gone: runs the waiting action if the
    /// gate was passed (after the sheet is gone, so the action may present).
    func sheetDismissed() {
        let action = pending
        pending = nil
        if isOpen { action?() }
    }
}

struct ParentGateView: View {
    let gate: ParentGate
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics
    @State private var question = Question.random()
    @State private var entry = ""
    @State private var wrong = 0

    struct Question {
        let a: Int
        let b: Int
        var answer: Int { a * b }

        static func random() -> Question {
            Question(a: Int.random(in: 3 ... 9), b: Int.random(in: 4 ... 9))
        }
    }

    var body: some View {
        VStack(spacing: Brand.Spacing.l) {
            HStack {
                Spacer()
                Button(lang.text("Cancel")) { gate.isPresented = false }
                    .brandFont(.label)
                    .foregroundStyle(Brand.grape)
                    .frame(minHeight: Brand.Touch.parent)
                    .accessibilityIdentifier("gate.cancel")
            }
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 44))
                .foregroundStyle(Brand.grape)
                .accessibilityHidden(true)
            Text(lang.text("For grown-ups"))
                .brandFont(.title)
                .foregroundStyle(Brand.plum)
            Text(lang.text("Please answer to continue."))
                .brandFont(.body)
                .foregroundStyle(Brand.plumSoft)
            HStack(spacing: 8) {
                Text(question.a, format: .number)
                Text("×")
                Text(question.b, format: .number)
                Text("=")
                Text(entry.isEmpty ? "?" : (Int(entry) ?? 0).formatted(.number.locale(lang.locale)))
                    .foregroundStyle(entry.isEmpty ? Brand.plumSoft : Brand.grape)
                    .frame(minWidth: 60)
            }
            .font(.system(size: 40, weight: .heavy, design: .rounded))
            .foregroundStyle(Brand.plum)
            .environment(\.layoutDirection, .leftToRight)
            .modifier(Shake(amount: CGFloat(wrong)))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("gate.question")

            Keypad(locale: lang.locale) { key in press(key) }
                .environment(\.layoutDirection, .leftToRight)
            Spacer(minLength: 0)
        }
        .padding(Brand.Spacing.xl)
        .frame(maxWidth: metrics.layout == .regular ? 560 : 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.lavenderMist.ignoresSafeArea())
    }

    private func press(_ key: Keypad.Key) {
        switch key {
        case let .digit(d):
            guard entry.count < 2 else { return }
            entry.append(String(d))
            let target = String(question.answer)
            if entry.count == target.count {
                if entry == target {
                    gate.passed()
                } else {
                    withAnimation(.linear(duration: 0.3)) { wrong += 1 }
                    entry = ""
                    question = .random()
                }
            }
        case .delete:
            if !entry.isEmpty { entry.removeLast() }
        }
    }
}

private struct Keypad: View {
    enum Key: Hashable {
        case digit(Int), delete
    }

    let locale: Locale
    let action: (Key) -> Void
    @LayoutMetrics private var metrics
    private var keySize: CGFloat { metrics.layout == .regular ? 84 : 64 }
    private let rows: [[Key?]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [nil, .digit(0), .delete],
    ]

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(0 ..< rows.count, id: \.self) { r in
                GridRow {
                    ForEach(0 ..< 3, id: \.self) { c in
                        if let key = rows[r][c] {
                            Button { action(key) } label: { label(key) }
                                .buttonStyle(StickerButtonStyle(pastel: .lavender, size: keySize))
                                .accessibilityIdentifier(identifier(key))
                        } else {
                            Color.clear.frame(width: keySize, height: keySize)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func label(_ key: Key) -> some View {
        switch key {
        case let .digit(d):
            Text(d.formatted(.number.locale(locale)))
                .font(.system(size: keySize * 0.44, weight: .bold, design: .rounded))
        case .delete:
            Image(systemName: "delete.left.fill")
        }
    }

    private func identifier(_ key: Key) -> String {
        switch key {
        case let .digit(d): "gate.key.\(d)"
        case .delete: "gate.key.delete"
        }
    }
}

/// A short side-to-side shake for a wrong answer.
private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(amount * .pi * 4), y: 0))
    }
}
