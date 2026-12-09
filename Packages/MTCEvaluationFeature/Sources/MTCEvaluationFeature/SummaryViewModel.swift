import MTCDomain
import Observation

@MainActor
@Observable
public final class SummaryViewModel {
    public private(set) var state = SummaryState()

    private let categoryId: String
    private let evaluationId: String
    private let categoryRepository: CategoryRepository
    private let evaluationRepository: EvaluationRepository
    private let reviewPrompter: ReviewPrompter?

    public init(
        categoryId: String,
        evaluationId: String,
        categoryRepository: CategoryRepository,
        evaluationRepository: EvaluationRepository,
        reviewPrompter: ReviewPrompter? = nil
    ) {
        self.categoryId = categoryId
        self.evaluationId = evaluationId
        self.categoryRepository = categoryRepository
        self.evaluationRepository = evaluationRepository
        self.reviewPrompter = reviewPrompter
    }

    public func load() async {
        async let category = categoryRepository.category(withId: categoryId)
        async let evaluation = evaluationRepository.evaluation(withId: evaluationId)

        let loaded = await evaluation
        state = SummaryState(
            category: await category ?? state.category,
            evaluation: loaded,
            isLoading: false,
            shouldRequestReview: loaded.map { reviewPrompter?.shouldRequestReview(after: $0) ?? false } ?? false
        )
    }

    /// The view is making the rating request now: start the prompter's cooldown.
    public func reviewRequested() {
        reviewPrompter?.recordReviewRequested()
    }
}
