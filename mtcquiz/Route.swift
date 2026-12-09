enum Route: Hashable {
    case detail(categoryId: String)
    case pdf(categoryId: String)
    case evaluation(categoryId: String)
    case summary(categoryId: String, evaluationId: String)
    case customize
    case premium
    case questionReview(categoryId: String)
    case terms
    case privacy
    case tramites
}
