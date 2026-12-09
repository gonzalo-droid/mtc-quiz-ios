import MTCDomain

public struct DetailState: Equatable, Sendable {
    public var category: MTCDomain.Category?
    public var isLoading: Bool
    /// The simulacro the user will get, from their Personalización settings.
    public var numberOfQuestions: Int
    public var minutes: Int
    public var passPercentage: Int

    public init(
        category: MTCDomain.Category? = nil,
        isLoading: Bool = true,
        numberOfQuestions: Int = 0,
        minutes: Int = 0,
        passPercentage: Int = 0
    ) {
        self.category = category
        self.isLoading = isLoading
        self.numberOfQuestions = numberOfQuestions
        self.minutes = minutes
        self.passPercentage = passPercentage
    }
}
