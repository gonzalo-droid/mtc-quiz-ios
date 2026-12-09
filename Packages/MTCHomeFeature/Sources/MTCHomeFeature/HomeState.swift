import MTCDomain

public struct HomeState: Equatable, Sendable {
    public var categories: [MTCDomain.Category]
    public var streak: Int
    public var userName: String
    /// The most recent simulacro, for the "Continuar" card; nil before the first one.
    public var lastEvaluation: MTCDomain.Evaluation?

    public init(
        categories: [MTCDomain.Category] = [],
        streak: Int = 0,
        userName: String = "",
        lastEvaluation: MTCDomain.Evaluation? = nil
    ) {
        self.categories = categories
        self.streak = streak
        self.userName = userName
        self.lastEvaluation = lastEvaluation
    }
}
