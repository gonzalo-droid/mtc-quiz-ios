import SwiftUI
import MTCDomain
import MTCDesignSystem

public struct HomeView: View {
    @State private var viewModel: HomeViewModel
    private let onSelectCategory: (MTCDomain.Category) -> Void
    /// `nil` hides the crown: the app passes `nil` while it has nothing to sell.
    private let onOpenPremium: (() -> Void)?
    private let isPremium: Bool

    public init(
        viewModel: HomeViewModel,
        isPremium: Bool,
        onSelectCategory: @escaping (MTCDomain.Category) -> Void,
        onOpenPremium: (() -> Void)?
    ) {
        _viewModel = State(initialValue: viewModel)
        self.isPremium = isPremium
        self.onSelectCategory = onSelectCategory
        self.onOpenPremium = onOpenPremium
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if viewModel.state.streak > 0 {
                    streakChip(viewModel.state.streak)
                }

                if let evaluation = viewModel.state.lastEvaluation,
                   let category = viewModel.state.categories.first(where: { $0.id == evaluation.categoryId }) {
                    ContinueCard(category: category, evaluation: evaluation) {
                        onSelectCategory(category)
                    }
                }

                ForEach(groupedCategories, id: \.classType) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.classType)
                            .font(MTCTypography.caption.weight(.semibold))
                            .foregroundStyle(MTCColor.primary)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 8)
                        VStack(spacing: 12) {
                            ForEach(group.categories) { category in
                                CategoryCard(category: category) {
                                    onSelectCategory(category)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        // Short, so the large title fits: the old "Simulacro de evaluación - Perú 🇵🇪" was cut off.
        .navigationTitle("Examen Brevete")
        .navigationBarTitleDisplayMode(.large)
        .task {
            await viewModel.load()
        }
        .toolbar {
            // The crown is an invitation to go premium, so a premium user doesn't see it — as on
            // Android's Home.
            if !isPremium, let onOpenPremium {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: onOpenPremium) {
                        Image(systemName: "crown.fill")
                            .foregroundStyle(MTCColor.premiumGold)
                    }
                    .accessibilityLabel("Premium")
                }
            }
        }
    }
}

private extension HomeView {
    /// Categories in their JSON order, grouped by licence class.
    var groupedCategories: [(classType: String, categories: [MTCDomain.Category])] {
        var groups: [(classType: String, categories: [MTCDomain.Category])] = []
        for category in viewModel.state.categories {
            if let index = groups.firstIndex(where: { $0.classType == category.classType }) {
                groups[index].categories.append(category)
            } else {
                groups.append((category.classType, [category]))
            }
        }
        return groups
    }

    func streakChip(_ streak: Int) -> some View {
        Label("\(streak) \(streak == 1 ? "día" : "días") de racha", systemImage: "flame.fill")
            .font(MTCTypography.caption.weight(.semibold))
            .foregroundStyle(MTCColor.amber)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(MTCColor.amber.opacity(0.15), in: Capsule())
    }
}

/// Takes the user back to the category of their last simulacro, with how it went.
private struct ContinueCard: View {
    let category: MTCDomain.Category
    let evaluation: MTCDomain.Evaluation
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Continuar")
                        .font(MTCTypography.caption)
                    Text("\(category.classType) · \(category.category)")
                        .font(MTCTypography.headline)
                    Text("Último simulacro: \(evaluation.totalCorrect)/\(evaluation.totalQuestions) · \(evaluation.outcome == .approved ? "Aprobado" : "Reprobado")")
                        .font(MTCTypography.caption)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(MTCColor.primary)
            .padding(16)
            .background(MTCColor.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Repositorio de preview: no toca UserDefaults ni el JSON real bundleado, así el canvas de Xcode
/// no depende de nada externo. Vive solo acá, no se comparte con los fakes de test (esos están en
/// el target de tests, que este target no puede importar).
private struct PreviewCategoryRepository: CategoryRepository {
    let categoriesToReturn: [MTCDomain.Category]

    func categories() async -> [MTCDomain.Category] {
        categoriesToReturn
    }

    func category(withId id: String) async -> MTCDomain.Category? {
        categoriesToReturn.first { $0.id == id }
    }
}

private struct PreviewPreferencesRepository: PreferencesRepository {
    let streakToReturn: Int
    var streak: Int {
        get async { streakToReturn }
    }
    var userName: String {
        get async { "Gonzalo" }
    }
    var numberOfQuestions: Int {
        get async { 40 }
    }
    var evaluationTimeMinutes: Int {
        get async { 40 }
    }
    var passPercentage: Int {
        get async { 80 }
    }
    var themeMode: String {
        get async { "system" }
    }

    func setThemeMode(_ mode: String) async {}
    func setNumberOfQuestions(_ value: Int) async {}
    func setEvaluationTimeMinutes(_ value: Int) async {}
    func setPassPercentage(_ value: Int) async {}
    func recordStudySession() async {}
}

private struct PreviewEvaluationRepository: EvaluationRepository {
    func save(_ evaluation: MTCDomain.Evaluation) async {}
    func evaluation(withId id: String) async -> MTCDomain.Evaluation? { nil }
    func allEvaluations() async -> [MTCDomain.Evaluation] { [] }
}

private let previewCategories: [MTCDomain.Category] = [
    MTCDomain.Category(
        id: "1", title: "CLASE A - CATEGORIA I", category: "A-I", classType: "CLASE A",
        description: "Es el más común y te permite manejar carros como sedanes, coupé, hatchback, convertibles, station wagon, SUV, Areneros, Pickup y furgones.",
        pdf: "CLASE_A_I.pdf", pathJson: "a1_questions.json"
    ),
    MTCDomain.Category(
        id: "2", title: "CLASE A - CATEGORIA II-A", category: "A-IIa", classType: "CLASE A",
        description: "Los mismos que A-1 y también carros oficiales de transporte de pasajeros como Taxis, Buses, Ambulancias y Transporte Interprovincial.",
        pdf: "CLASE_A_IIA.pdf", pathJson: "a2a_questions.json"
    ),
    MTCDomain.Category(
        id: "8", title: "CLASE B - CATEGORIA II-A", category: "B-IIa", classType: "CLASE B",
        description: "Bicimotos para transportar pasajeros o mercancías.",
        pdf: "CLASE_B_IIA.pdf", pathJson: "b2a_questions.json"
    ),
]

#Preview("Con racha") {
    HomeView(
        viewModel: HomeViewModel(
            categoryRepository: PreviewCategoryRepository(categoriesToReturn: previewCategories),
            preferencesRepository: PreviewPreferencesRepository(streakToReturn: 5),
            evaluationRepository: PreviewEvaluationRepository()
        ),
        isPremium: false,
        onSelectCategory: { _ in },
        onOpenPremium: {}
    )
}

#Preview("Sin racha") {
    HomeView(
        viewModel: HomeViewModel(
            categoryRepository: PreviewCategoryRepository(categoriesToReturn: previewCategories),
            preferencesRepository: PreviewPreferencesRepository(streakToReturn: 0),
            evaluationRepository: PreviewEvaluationRepository()
        ),
        isPremium: false,
        onSelectCategory: { _ in },
        onOpenPremium: {}
    )
}

#Preview("Premium (sin corona)") {
    NavigationStack {
        HomeView(
            viewModel: HomeViewModel(
                categoryRepository: PreviewCategoryRepository(categoriesToReturn: previewCategories),
                preferencesRepository: PreviewPreferencesRepository(streakToReturn: 5),
                evaluationRepository: PreviewEvaluationRepository()
            ),
            isPremium: true,
            onSelectCategory: { _ in },
                onOpenPremium: {}
        )
    }
}
