import Testing
import MTCDomain
@testable import MTCHomeFeature

@Suite @MainActor struct HomeViewModelTests {
    @Test func stateStartsEmptyBeforeLoad() {
        let viewModel = HomeViewModel(
            categoryRepository: FakeCategoryRepository(),
            preferencesRepository: FakePreferencesRepository(),
            evaluationRepository: FakeEvaluationRepository()
        )
        #expect(viewModel.state.categories.isEmpty)
        #expect(viewModel.state.streak == 0)
        #expect(viewModel.state.userName == "")
    }

    @Test func loadPopulatesStateFromBothRepositories() async {
        let category = MTCDomain.Category(
            id: "1", title: "CLASE A - CATEGORIA I", category: "A-I",
            classType: "CLASE A", description: "d", pdf: "p.pdf",
            pathJson: "a1_questions.json"
        )
        let viewModel = HomeViewModel(
            categoryRepository: FakeCategoryRepository(categoriesToReturn: [category]),
            preferencesRepository: FakePreferencesRepository(streakToReturn: 5, userNameToReturn: "Gonzalo"),
            evaluationRepository: FakeEvaluationRepository()
        )

        await viewModel.load()

        #expect(viewModel.state.categories == [category])
        #expect(viewModel.state.streak == 5)
        #expect(viewModel.state.userName == "Gonzalo")
        #expect(viewModel.state.lastEvaluation == nil)
    }

    @Test func loadKeepsTheNewestEvaluationForTheContinueCard() async {
        let evaluations = FakeEvaluationRepository()
        evaluations.evaluationsToReturn = [
            MTCDomain.Evaluation(id: "newest", categoryId: "1", categoryTitle: "A-I",
                                 totalCorrect: 36, totalIncorrect: 4, totalQuestions: 40),
            MTCDomain.Evaluation(id: "older", categoryId: "2", categoryTitle: "A-IIa",
                                 totalCorrect: 20, totalIncorrect: 20, totalQuestions: 40),
        ]
        let viewModel = HomeViewModel(
            categoryRepository: FakeCategoryRepository(),
            preferencesRepository: FakePreferencesRepository(),
            evaluationRepository: evaluations
        )

        await viewModel.load()

        #expect(viewModel.state.lastEvaluation?.id == "newest")
    }
}
