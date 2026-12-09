import MTCDomain
import Observation

@MainActor
@Observable
public final class DetailViewModel {
    public private(set) var state = DetailState()

    private let categoryId: String
    private let categoryRepository: CategoryRepository
    private let preferencesRepository: PreferencesRepository

    public init(
        categoryId: String,
        categoryRepository: CategoryRepository,
        preferencesRepository: PreferencesRepository
    ) {
        self.categoryId = categoryId
        self.categoryRepository = categoryRepository
        self.preferencesRepository = preferencesRepository
    }

    public func load() async {
        async let category = categoryRepository.category(withId: categoryId)
        async let questions = preferencesRepository.numberOfQuestions
        async let minutes = preferencesRepository.evaluationTimeMinutes
        async let passPercentage = preferencesRepository.passPercentage
        state = DetailState(
            category: await category,
            isLoading: false,
            numberOfQuestions: await questions,
            minutes: await minutes,
            passPercentage: await passPercentage
        )
    }
}
