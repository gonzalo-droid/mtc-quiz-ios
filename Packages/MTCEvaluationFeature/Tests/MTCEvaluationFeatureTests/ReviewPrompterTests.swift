import Foundation
import Testing
import MTCDomain
@testable import MTCEvaluationFeature

@Suite @MainActor struct ReviewPrompterTests {
    private final class Clock {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private let defaults: UserDefaults
    private let clock = Clock()

    init() {
        let suite = "ReviewPrompterTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func makePrompter() -> ReviewPrompter {
        let clock = clock
        return ReviewPrompter(defaults: defaults, now: { clock.date })
    }

    private func approved(_ id: String) -> MTCDomain.Evaluation {
        MTCDomain.Evaluation(id: id, outcome: .approved)
    }

    @Test func neverAsksAfterARejectedEvaluation() {
        let prompter = makePrompter()
        for i in 0..<5 {
            #expect(!prompter.shouldRequestReview(after: .init(id: "r\(i)", outcome: .rejected)))
        }
    }

    @Test func asksOnTheSecondApprovalNotTheFirst() {
        let prompter = makePrompter()
        #expect(!prompter.shouldRequestReview(after: approved("a")))
        #expect(prompter.shouldRequestReview(after: approved("b")))
    }

    @Test func theSameEvaluationCountsOnce() {
        let prompter = makePrompter()
        #expect(!prompter.shouldRequestReview(after: approved("a")))
        #expect(!prompter.shouldRequestReview(after: approved("a")))
    }

    @Test func waitsForTheCooldownBeforeAskingAgain() {
        let prompter = makePrompter()
        _ = prompter.shouldRequestReview(after: approved("a"))
        #expect(prompter.shouldRequestReview(after: approved("b")))

        clock.date.addTimeInterval(119 * 86_400)
        #expect(!prompter.shouldRequestReview(after: approved("c")))

        clock.date.addTimeInterval(2 * 86_400)
        #expect(prompter.shouldRequestReview(after: approved("d")))
    }

    @Test func stateSurvivesANewInstance() {
        _ = makePrompter().shouldRequestReview(after: approved("a"))
        #expect(makePrompter().shouldRequestReview(after: approved("b")))
    }

    @Test func summaryLoadFlagsTheReviewWhenThePrompterSaysSo() async {
        let repository = FakeEvaluationRepository()
        await repository.save(approved("a"))
        await repository.save(approved("b"))
        let prompter = makePrompter()

        func summary(_ id: String) -> SummaryViewModel {
            SummaryViewModel(
                categoryId: "1", evaluationId: id,
                categoryRepository: FakeCategoryRepository(categoriesToReturn: []),
                evaluationRepository: repository,
                reviewPrompter: prompter
            )
        }

        let first = summary("a")
        await first.load()
        #expect(first.state.shouldRequestReview == false)

        let second = summary("b")
        await second.load()
        #expect(second.state.shouldRequestReview == true)
    }

    @Test func summaryWithoutPrompterNeverFlags() async {
        let repository = FakeEvaluationRepository()
        await repository.save(approved("a"))
        let viewModel = SummaryViewModel(
            categoryId: "1", evaluationId: "a",
            categoryRepository: FakeCategoryRepository(categoriesToReturn: []),
            evaluationRepository: repository
        )
        await viewModel.load()
        #expect(viewModel.state.shouldRequestReview == false)
    }
}
