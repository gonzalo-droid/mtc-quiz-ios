import MTCDomain
import Observation

@available(macOS 14, *)
@MainActor
@Observable
public final class HomeViewModel {
    public private(set) var state = HomeState()

    private let categoryRepository: CategoryRepository
    private let preferencesRepository: PreferencesRepository
    private let evaluationRepository: EvaluationRepository

    public init(
        categoryRepository: CategoryRepository,
        preferencesRepository: PreferencesRepository,
        evaluationRepository: EvaluationRepository
    ) {
        self.categoryRepository = categoryRepository
        self.preferencesRepository = preferencesRepository
        self.evaluationRepository = evaluationRepository
    }

    public func load() async {
        async let categories = categoryRepository.categories()
        async let streak = preferencesRepository.streak
        async let userName = preferencesRepository.userName
        // Newest first: the repository sorts by date.
        async let evaluations = evaluationRepository.allEvaluations()
        state = HomeState(
            categories: await categories,
            streak: await streak,
            userName: await userName,
            lastEvaluation: await evaluations.first
        )
    }
}
