import SwiftUI

/// The parent area: app language, sound and haptics, and credits. Reached
/// from Home through the parental gate (ADR 005: the language is chosen
/// inside the app and saved).
struct SettingsScreen: View {
    @Environment(LanguageService.self) private var lang
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            List {
                Section {
                    ForEach(LanguageService.Language.allCases) { option in
                        Button {
                            lang.select(option)
                        } label: {
                            HStack {
                                Text(option.nativeName)
                                    .font(TextRole.body.font(arabic: option == .ar))
                                    .foregroundStyle(Brand.plum)
                                Spacer()
                                if option == lang.language {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Brand.grape)
                                        .font(.title3)
                                }
                            }
                            .frame(minHeight: Brand.Touch.parent)
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(option == lang.language ? .isSelected : [])
                        .accessibilityIdentifier("language.\(option.rawValue)")
                    }
                } header: {
                    sectionHeader("Language", systemImage: "globe")
                } footer: {
                    Text(lang.text("Changes the whole app straight away, including right-to-left layout for Arabic."))
                        .brandFont(.caption)
                }

                Section {
                    Toggle(isOn: $settings.soundEffects) {
                        Label(lang.text("Sound effects"), systemImage: "speaker.wave.2.fill").brandFont(.body)
                    }
                    .accessibilityIdentifier("settings.sound")
                    Toggle(isOn: $settings.haptics) {
                        Label(lang.text("Vibration"), systemImage: "iphone.radiowaves.left.and.right").brandFont(.body)
                    }
                    .accessibilityIdentifier("settings.haptics")
                    Toggle(isOn: $settings.openingAnimation) {
                        Label(lang.text("Opening animation"), systemImage: "sparkles").brandFont(.body)
                    }
                    .accessibilityIdentifier("settings.openingAnimation")
                } header: {
                    sectionHeader("Sound and feel", systemImage: "music.note")
                } footer: {
                    Text(lang.text("Short, gentle sounds after your child taps, and a few soft ones in the opening animation. The silent switch also mutes them."))
                        .brandFont(.caption)
                }

                Section {
                    Toggle(isOn: $settings.colorIdeas) {
                        Label(lang.text("Color ideas"), systemImage: "lightbulb.fill").brandFont(.body)
                    }
                    .accessibilityIdentifier("settings.colorIdeas")
                } header: {
                    sectionHeader("Coloring", systemImage: "paintpalette.fill")
                } footer: {
                    Text(lang.text("A colored example of the page and its colors in the palette. Turn off for children who like to choose every color themselves."))
                        .brandFont(.caption)
                }

                Section {
                    LabeledContent(lang.text("Version"), value: Self.version)
                        .brandFont(.body)
                    NavigationLink {
                        CreditsView()
                    } label: {
                        Text(lang.text("Credits and licences")).brandFont(.body)
                    }
                } header: {
                    sectionHeader("About Colorino", systemImage: "info.circle")
                }
            }
            .tint(Brand.grape)
            .foregroundStyle(Brand.plum)
            .scrollContentBackground(.hidden)
            .background(Brand.lavenderMist.ignoresSafeArea())
            .navigationTitle(lang.text("For grown-ups"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.text("Done")) { dismiss() }
                        .accessibilityIdentifier("settings.done")
                }
            }
        }
        .accessibilityIdentifier("settings.screen")
    }

    private func sectionHeader(_ key: String, systemImage: String) -> some View {
        Label(lang.text(key), systemImage: systemImage)
            .brandFont(.label)
            .foregroundStyle(Brand.plumSoft)
            .textCase(nil)
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

private struct CreditsView: View {
    @Environment(LanguageService.self) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.l) {
                Text(lang.text("Coloring pages, sounds, the logo and Rino are original work made for Colorino."))
                    .brandFont(.body)
                Text(lang.text("Fonts: Nunito, Baloo Bhaijaan 2, Tajawal, Lemonada, Marhey and Sniglet, used under the SIL Open Font License 1.1; Luckiest Guy, used under the Apache License 2.0."))
                    .brandFont(.body)
                ForEach(FontRegistry.licenceFiles, id: \.self) { name in
                    if let url = Bundle.main.url(forResource: name, withExtension: "txt"),
                       let text = try? String(contentsOf: url, encoding: .utf8) {
                        Text(text)
                            .font(.system(.caption2, design: .monospaced))
                            .environment(\.layoutDirection, .leftToRight)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .padding(Brand.Spacing.xl)
            .foregroundStyle(Brand.plum)
        }
        .background(Brand.lavenderMist.ignoresSafeArea())
        .navigationTitle(lang.text("Credits and licences"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
