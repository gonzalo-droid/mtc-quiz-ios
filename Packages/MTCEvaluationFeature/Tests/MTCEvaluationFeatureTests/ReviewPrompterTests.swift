import Foundation
import Testing
import MTCDomain
@testable import MTCEvaluationFeature

/// A class, not a struct, so `deinit` can delete each test's UserDefaults suite: tests run in
/// parallel, so each needs its own, and without cleanup every run leaves a plist behind.
@Suite @MainActor final class ReviewPrompterTests {
    private final class Clock {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private let suiteName = "ReviewPrompterTests-\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let clock = Clock()

    init() {
        defaults = UserDefaults(suiteName: suiteName)!
    }

    deinit {
        defaults.removePersistentDomain(forName: suiteName)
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
        prompter.recordReviewRequested()

        clock.date.addTimeInterval(119 * 86_400)
        #expect(!prompter.shouldRequestReview(after: approved("c")))

        clock.date.addTimeInterval(2 * 86_400)
        #expect(prompter.shouldRequestReview(after: approved("d")))
    }

    /// The user left the summary before the 2 s delay, so the request was never made: the next
    /// approval asks again instead of waiting out a cooldown nobody saw.
    @Test func aRequestNeverMadeStartsNoCooldown() {
        let prompter = makePrompter()
        _ = prompter.shouldRequestReview(after: approved("a"))
        #expect(prompter.shouldRequestReview(after: approved("b")))
        #expect(prompter.shouldRequestReview(after: approved("c")))
    }

    @Test func stateSurvivesANewInstance() {
        _ = makePrompter().shouldRequestReview(after: approved("a"))
        #expect(makePrompter().shouldRequestReview(after: approved("b")))
        makePrompter().recordReviewRequested()
        #expect(!makePrompter().shouldRequestReview(after: approved("c")))
    }

    @Test func summaryLoadFlagsTheReviewWhenThePrompterSaysSo() async {
        let repository = FakeEvaluationRepository()
        for id in ["a", "b", "c"] { await repository.save(approved(id)) }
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

        // Making the request is what starts the cooldown.
        second.reviewRequested()
        let third = summary("c")
        await third.load()
        #expect(third.state.shouldRequestReview == false)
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
        viewModel.reviewRequested() // no prompter: a no-op, not a crash
    }
}
