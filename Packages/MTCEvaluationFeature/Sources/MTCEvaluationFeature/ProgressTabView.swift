import SwiftUI

/// The Progreso tab: Estadísticas, Historial and Errores frecuentes, which used to sit behind the
/// settings menu, under one segmented control. Android's `ProgressScreen`.
public struct ProgressTabView: View {
    private enum Section: String, CaseIterable, Identifiable {
        case stats = "Estadísticas"
        case history = "Historial"
        case errors = "Errores frecuentes"
        var id: Self { self }
    }

    @State private var section: Section = .stats
    private let stats: StatsViewModel
    private let history: HistoryViewModel
    private let errors: ReviewErrorsViewModel

    public init(stats: StatsViewModel, history: HistoryViewModel, errors: ReviewErrorsViewModel) {
        self.stats = stats
        self.history = history
        self.errors = errors
    }

    public var body: some View {
        VStack(spacing: 8) {
            Picker("Sección", selection: $section) {
                ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            switch section {
            case .stats: StatsView(viewModel: stats)
            case .history: HistoryView(viewModel: history)
            case .errors: ReviewErrorsView(viewModel: errors)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationTitle("Progreso")
    }
}
