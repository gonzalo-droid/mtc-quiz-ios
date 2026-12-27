import SwiftUI
import StoreKit
import MTCDomain
import MTCDesignSystem

/// Pinned to generic Spanish, not the device's language — every other string in this app is
/// hardcoded Spanish, so the one piece of text that used to follow `.formatted()`'s
/// locale-inference (the result date) was the one inconsistency. `es`, not `es_PE`: Peru's
/// own CLDR data spells the ninth month "setiembre", and the more familiar "septiembre" was
/// preferred instead — same call Android made for the same reason.
func spanishSummaryDate(_ date: Date) -> String {
    let formatted = date.formatted(
        .dateTime.weekday(.wide).day().month(.wide).year()
            .locale(Locale(identifier: "es"))
    )
    guard let first = formatted.first else { return formatted }
    return first.uppercased() + formatted.dropFirst()
}

public struct SummaryView: View {
    @State private var viewModel: SummaryViewModel
    private let onAnotherSimulacro: () -> Void
    private let onBackToHome: () -> Void

    @State private var animatedPercentage: Double = 0
    @State private var showAnswers = false
    @Environment(\.requestReview) private var requestReview

    public init(
        viewModel: SummaryViewModel,
        onAnotherSimulacro: @escaping () -> Void,
        onBackToHome: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onAnotherSimulacro = onAnotherSimulacro
        self.onBackToHome = onBackToHome
    }

    public var body: some View {
        Group {
            if let evaluation = viewModel.state.evaluation {
                content(for: evaluation)
            } else if viewModel.state.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("No se encontró el resultado de la evaluación.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .task {
            await viewModel.load()
            guard viewModel.state.shouldRequestReview else { return }
            // Let the 1 s score animation finish first, so the user sees "Aprobado" before the
            // rating sheet covers it. Leaving the screen cancels the task and the request, and
            // the cooldown only starts once the request is really made.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            viewModel.reviewRequested()
            requestReview()
        }
    }

    @ViewBuilder
    private func content(for evaluation: MTCDomain.Evaluation) -> some View {
        let isApproved = evaluation.outcome == .approved
        let percentage = evaluation.totalQuestions > 0
            ? Int((Double(evaluation.totalCorrect) / Double(evaluation.totalQuestions)) * 100)
            : 0

        ScrollView {
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .stroke(Color(.systemGray5), lineWidth: 16)
                    Circle()
                        .trim(from: 0, to: animatedPercentage / 100)
                        .stroke(
                            isApproved ? Color.green : Color.red,
                            style: StrokeStyle(lineWidth: 16, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 1.0), value: animatedPercentage)
                    Text("\(Int(animatedPercentage))%")
                        .font(MTCTypography.largeTitle)
                }
                .frame(width: 160, height: 160)
                .task { animatedPercentage = Double(percentage) }

                Label(
                    isApproved ? "Aprobado" : "Rechazado",
                    systemImage: isApproved ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(MTCTypography.headline)
                .foregroundStyle(isApproved ? .green : .red)

                Text(spanishSummaryDate(evaluation.date))
                    .font(MTCTypography.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    statCard(value: evaluation.totalCorrect, label: "Total correctas")
                    statCard(value: evaluation.totalIncorrect, label: "Total incorrectas")
                    statCard(value: evaluation.totalQuestions, label: "Total")
                }

                Text(
                    isApproved
                        ? "¡Felicidades! Estás listo para rendir el examen del MTC."
                        : "Sigue practicando. Repasa tus errores frecuentes para mejorar."
                )
                .font(MTCTypography.body)
                .multilineTextAlignment(.center)
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // A failed attempt leads with reviewing the mistakes; a pass, with another try.
                VStack(spacing: 12) {
                    if isApproved {
                        resultButton("Otro simulacro", primary: true, action: onAnotherSimulacro)
                        // One string: some apps drop `ShareLink`'s `message` and keep only the item.
                        ShareLink(
                            item: "Aprobé mi simulacro de brevete \(viewModel.state.category.category): "
                                + "\(evaluation.totalCorrect) de \(evaluation.totalQuestions) correctas. "
                                + "Practica tú también con Simulacro MTC: \(downloadLink)"
                        ) {
                            resultLabel("Compartir resultado", primary: false)
                        }
                        .buttonStyle(.plain)
                        resultButton("Revisar respuestas", primary: false) { showAnswers = true }
                    } else {
                        resultButton("Revisar respuestas", primary: true) { showAnswers = true }
                        resultButton("Otro simulacro", primary: false, action: onAnotherSimulacro)
                    }
                    Button("Volver al inicio", action: onBackToHome)
                        .font(MTCTypography.headline)
                        .foregroundStyle(MTCColor.primary)
                        .padding(.vertical, 8)
                }
                .sheet(isPresented: $showAnswers) {
                    AnswersSheet(results: evaluation.questionResults)
                }
            }
            .padding(16)
        }
    }

    private func resultButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            resultLabel(title, primary: primary)
        }
        .buttonStyle(.plain)
    }

    private func resultLabel(_ title: String, primary: Bool) -> some View {
        Text(title)
            .font(MTCTypography.headline)
            .foregroundStyle(primary ? MTCColor.onPrimary : MTCColor.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(primary ? MTCColor.primary : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(MTCColor.primary, lineWidth: primary ? 0 : 1.3))
            // A clear background takes no taps: without this, only the letters of the outlined ones do.
            .contentShape(Capsule())
    }

    private func statCard(value: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(MTCTypography.title)
            // "Total incorrectas" wraps on narrow phones. Reserving two lines for every label
            // keeps the three numbers on one row instead of the wrapped card's riding higher.
            Text(label)
                .font(MTCTypography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct PreviewCategoryRepository: CategoryRepository {
    func categories() async -> [MTCDomain.Category] { [] }
    func category(withId id: String) async -> MTCDomain.Category? { nil }
}

#Preview("Aprobado") {
    NavigationStack {
        SummaryView(
            viewModel: SummaryViewModel(
                categoryId: "1", evaluationId: "eval-1",
                categoryRepository: PreviewCategoryRepository(),
                evaluationRepository: PreviewEvaluationRepository(
                    evaluationToReturn: MTCDomain.Evaluation(
                        id: "eval-1", totalCorrect: 9, totalIncorrect: 1, totalQuestions: 10,
                        outcome: .approved
                    )
                )
            ),
            onAnotherSimulacro: {},
            onBackToHome: {}
        )
    }
}

#Preview("Rechazado") {
    NavigationStack {
        SummaryView(
            viewModel: SummaryViewModel(
                categoryId: "1", evaluationId: "eval-2",
                categoryRepository: PreviewCategoryRepository(),
                evaluationRepository: PreviewEvaluationRepository(
                    evaluationToReturn: MTCDomain.Evaluation(
                        id: "eval-2", totalCorrect: 3, totalIncorrect: 7, totalQuestions: 10,
                        outcome: .rejected
                    )
                )
            ),
            onAnotherSimulacro: {},
            onBackToHome: {}
        )
    }
}

/// Each question of this attempt with the user's answer and, when it was wrong, the right one.
private struct AnswersSheet: View {
    let results: [MTCDomain.QuestionResult]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(results.enumerated()), id: \.offset) { index, result in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: result.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(result.isCorrect ? MTCColor.correct : MTCColor.incorrect)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(index + 1). \(result.question)")
                            .font(MTCTypography.body)
                        Text("Tu respuesta: \(result.option.flatMap { $0.isEmpty ? nil : $0 } ?? "Sin responder")")
                            .font(MTCTypography.caption)
                            .foregroundStyle(result.isCorrect ? MTCColor.correct : MTCColor.incorrect)
                        if !result.isCorrect, !result.correctAnswer.isEmpty {
                            Text("Correcta: \(result.correctAnswer)")
                                .font(MTCTypography.caption)
                                .foregroundStyle(MTCColor.correct)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .listStyle(.plain)
            .navigationTitle("Revisar respuestas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }
}
