import MTCDomain

public struct SummaryState: Equatable, Sendable {
    public var category: MTCDomain.Category
    public var evaluation: MTCDomain.Evaluation?
    public var isLoading: Bool
    /// Set once by `load()` when `ReviewPrompter` says this result is the moment to ask for a
    /// rating; the view makes the system request and calls `SummaryViewModel.reviewRequested()`.
    public var shouldRequestReview: Bool

    public init(
        category: MTCDomain.Category = MTCDomain.Category(
            id: "", title: "", category: "", classType: "", description: "", pdf: "", pathJson: ""
        ),
        evaluation: MTCDomain.Evaluation? = nil,
        isLoading: Bool = true,
        shouldRequestReview: Bool = false
    ) {
        self.category = category
        self.evaluation = evaluation
        self.isLoading = isLoading
        self.shouldRequestReview = shouldRequestReview
    }
}
