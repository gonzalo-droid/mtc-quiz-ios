// Packages/MTCDetailFeature/Sources/MTCDetailFeature/DetailView.swift
import SwiftUI
import MTCDomain
import MTCDesignSystem

public struct DetailView: View {
    @State private var viewModel: DetailViewModel
    private let onStartEvaluation: () -> Void
    private let onStudy: () -> Void
    private let onDownloadPDF: () -> Void
    private let onCustomize: () -> Void

    public init(
        viewModel: DetailViewModel,
        onStartEvaluation: @escaping () -> Void,
        onStudy: @escaping () -> Void,
        onDownloadPDF: @escaping () -> Void,
        onCustomize: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onStartEvaluation = onStartEvaluation
        self.onStudy = onStudy
        self.onDownloadPDF = onDownloadPDF
        self.onCustomize = onCustomize
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let category = viewModel.state.category {
                    content(for: category)
                } else if viewModel.state.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else {
                    Text("No se encontró la categoría.")
                        .font(MTCTypography.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .padding(16)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // The exam facts below come from Personalización, so change them from here.
                Button(action: onCustomize) {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Personalizar simulacro")
            }
        }
        // onAppear, not task: coming back from Personalización must refresh the exam facts, and
        // a pushed screen doesn't end this view's task.
        .onAppear {
            Task { await viewModel.load() }
        }
    }

    @ViewBuilder
    private func content(for category: MTCDomain.Category) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.classType)
                        .font(MTCTypography.caption)
                        .foregroundStyle(MTCColor.primary)
                    Text(category.category)
                        .font(MTCTypography.largeTitle)
                        .foregroundStyle(MTCColor.primary)
                }
                Spacer()
                VehicleIllustration(examId: category.examId)
                    .frame(width: 160, height: 120)
            }

            Text(category.description)
                .font(MTCTypography.body)
                .padding(.top, 16)

            Text("* Licencia de conducir para conductores no profesionales")
                .font(MTCTypography.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))

        // What the simulacro will be like, so the screen says more than its buttons.
        HStack(spacing: 12) {
            examFact("\(viewModel.state.numberOfQuestions)", label: "preguntas")
            examFact("\(viewModel.state.minutes)", label: "min de duración")
            examFact("\(viewModel.state.passPercentage) %", label: "para aprobar")
        }
        .fixedSize(horizontal: false, vertical: true)

        VStack(spacing: 12) {
            Button(action: onStartEvaluation) {
                Text("Iniciar simulacro")
                    .font(MTCTypography.headline)
                    .foregroundStyle(MTCColor.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .background(MTCColor.primary)
            .clipShape(Capsule())

            Button(action: onStudy) {
                Label("Estudiar", systemImage: "car.fill")
                    .font(MTCTypography.headline)
                    .foregroundStyle(MTCColor.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .overlay(Capsule().stroke(MTCColor.primary, lineWidth: 1.3))

            Button(action: onDownloadPDF) {
                Label("Descargar PDF", systemImage: "book.fill")
                    .font(MTCTypography.body)
                    .foregroundStyle(MTCColor.primary)
            }
        }
        .padding(.top, 8)
    }

    private func examFact(_ value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(MTCTypography.headline)
                .foregroundStyle(MTCColor.primary)
            Text(label)
                .font(MTCTypography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private let previewCategory = MTCDomain.Category(
    id: "1", title: "CLASE A - CATEGORIA I", category: "A-I", classType: "CLASE A",
    description: "Es el más común y te permite manejar carros como sedanes, coupé, hatchback, convertibles, station wagon, SUV, Areneros, Pickup y furgones. Es necesaria para obtener las demás licencias de Clase A.",
    pdf: "CLASE_A_I.pdf", pathJson: "a1_questions.json"
)

private struct PreviewCategoryRepository: CategoryRepository {
    func categories() async -> [MTCDomain.Category] { [previewCategory] }
    func category(withId id: String) async -> MTCDomain.Category? {
        id == previewCategory.id ? previewCategory : nil
    }
}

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

#Preview("Con categoría") {
    DetailView(
        viewModel: DetailViewModel(categoryId: "1", categoryRepository: PreviewCategoryRepository(), preferencesRepository: PreviewPreferencesRepository()),
        onStartEvaluation: {},
        onStudy: {},
        onDownloadPDF: {},
        onCustomize: {}
    )
}

#Preview("Categoría no encontrada") {
    DetailView(
        viewModel: DetailViewModel(categoryId: "no-such-id", categoryRepository: PreviewCategoryRepository(), preferencesRepository: PreviewPreferencesRepository()),
        onStartEvaluation: {},
        onStudy: {},
        onDownloadPDF: {},
        onCustomize: {}
    )
}
