import SwiftUI
import MTCDesignSystem

/// Real, live App Store Connect app record — apps.apple.com won't resolve publicly until the
/// first version is released, but the ID itself is permanent, so these links are correct now.
private let appStoreID = "6800840447"
private let appStoreURL = URL(string: "https://apps.apple.com/app/id\(appStoreID)")!
private let writeReviewURL = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!

public struct SettingsView: View {
    @State private var viewModel: SettingsViewModel
    private let isPremium: Bool
    private let onCustomize: () -> Void
    /// `nil` hides the premium row: the app passes `nil` while it has nothing to sell.
    private let onPremium: (() -> Void)?
    private let onStats: () -> Void
    private let onHistory: () -> Void
    private let onTerms: () -> Void
    private let onPrivacy: () -> Void
    private let onTramites: () -> Void

    @Environment(\.openURL) private var openURL

    public init(
        viewModel: SettingsViewModel,
        isPremium: Bool,
        onCustomize: @escaping () -> Void,
        onPremium: (() -> Void)?,
        onStats: @escaping () -> Void,
        onHistory: @escaping () -> Void,
        onTerms: @escaping () -> Void,
        onPrivacy: @escaping () -> Void,
        onTramites: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.isPremium = isPremium
        self.onCustomize = onCustomize
        self.onPremium = onPremium
        self.onStats = onStats
        self.onHistory = onHistory
        self.onTerms = onTerms
        self.onPrivacy = onPrivacy
        self.onTramites = onTramites
    }

    public var body: some View {
        // Same sections, order and wording as Android's ConfigurationScreen.
        List {
            Section("Mi progreso") {
                row("Estadísticas", systemImage: "chart.bar.fill", action: onStats)
                row("Historial de evaluaciones", systemImage: "clock.arrow.circlepath", action: onHistory)
            }

            Section("Configuración") {
                Picker(selection: themeModeBinding) {
                    Text("Sistema").tag("system")
                    Text("Claro").tag("light")
                    Text("Oscuro").tag("dark")
                } label: {
                    rowLabel("Apariencia", systemImage: "circle.lefthalf.filled")
                }
                .pickerStyle(.menu)
                row("Personalización", systemImage: "slider.horizontal.3", action: onCustomize)
                premiumRow
            }

            Section("Información") {
                row("Términos y condiciones", systemImage: "building.columns", action: onTerms)
                row("Política de privacidad", systemImage: "hand.raised", action: onPrivacy)
                row("Trámites asociados", systemImage: "doc.text", action: onTramites)
                row("Calificar app", systemImage: "star", showsChevron: false) {
                    openURL(writeReviewURL)
                }
                ShareLink(item: appStoreURL, message: Text("Prepárate para tu examen de manejo con MTCQuiz")) {
                    rowLabel("Compartir app", systemImage: "square.and.arrow.up")
                }
            }

            Section {
                HStack {
                    Spacer()
                    Text("v\(appVersion)")
                        .font(MTCTypography.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .listRowBackground(Color.clear)
        }
        .navigationTitle("Configuraciones")
        .task {
            await viewModel.load()
        }
    }

    /// A settings row like Android's: tinted icon, plain text, and a chevron when it opens a
    /// screen. Plain `Button`s rendered as blue links with no icon.
    private func row(
        _ title: String,
        systemImage: String,
        showsChevron: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                rowLabel(title, systemImage: systemImage)
                Spacer()
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
    }

    private func rowLabel(_ title: String, systemImage: String) -> some View {
        Label {
            Text(title).foregroundStyle(Color.primary)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(MTCColor.primary)
        }
    }

    /// Mirrors Android's ConfigurationScreen: a "Hazte Premium" banner while the user isn't
    /// premium, a plain confirmation row once they are. Both open the Premium screen.
    @ViewBuilder
    private var premiumRow: some View {
        if let onPremium {
            premiumButton(onPremium: onPremium)
        }
    }

    @ViewBuilder
    private func premiumButton(onPremium: @escaping () -> Void) -> some View {
        if isPremium {
            Button(action: onPremium) {
                HStack {
                    Label("Premium", systemImage: "crown.fill")
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(MTCColor.premiumGold)
                }
            }
            .accessibilityLabel("Premium activo")
        } else {
            Button(action: onPremium) {
                HStack(spacing: 12) {
                    Image(systemName: "crown.fill")
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hazte Premium")
                            .font(MTCTypography.headline)
                        Text("Estudia sin anuncios")
                            .font(MTCTypography.caption)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(MTCColor.onPremiumGold)
                .padding(.vertical, 6)
            }
            .listRowBackground(
                LinearGradient(
                    colors: [MTCColor.premiumGold, MTCColor.premiumAmber],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .accessibilityElement(children: .combine)
        }
    }

    private var themeModeBinding: Binding<String> {
        Binding(
            get: { viewModel.state.themeMode },
            set: { newValue in
                Task { await viewModel.setThemeMode(newValue) }
            }
        )
    }

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
    }
}

import MTCDomain

private struct PreviewPreferencesRepository: PreferencesRepository {
    var streak: Int { get async { 0 } }
    var userName: String { get async { "" } }
    var numberOfQuestions: Int { get async { 40 } }
    var evaluationTimeMinutes: Int { get async { 40 } }
    var passPercentage: Int { get async { 80 } }
    var themeMode: String { get async { "system" } }
    func setThemeMode(_ mode: String) async {}
    func setNumberOfQuestions(_ value: Int) async {}
    func setEvaluationTimeMinutes(_ value: Int) async {}
    func setPassPercentage(_ value: Int) async {}
    func recordStudySession() async {}
}

#Preview("Configuraciones") {
    NavigationStack {
        SettingsView(
            viewModel: SettingsViewModel(preferencesRepository: PreviewPreferencesRepository()),
            isPremium: false,
            onCustomize: {},
            onPremium: {},
            onStats: {},
            onHistory: {},
            onTerms: {},
            onPrivacy: {},
            onTramites: {}
        )
    }
}

#Preview("Configuraciones — premium") {
    NavigationStack {
        SettingsView(
            viewModel: SettingsViewModel(preferencesRepository: PreviewPreferencesRepository()),
            isPremium: true,
            onCustomize: {},
            onPremium: {},
            onStats: {},
            onHistory: {},
            onTerms: {},
            onPrivacy: {},
            onTramites: {}
        )
    }
}
