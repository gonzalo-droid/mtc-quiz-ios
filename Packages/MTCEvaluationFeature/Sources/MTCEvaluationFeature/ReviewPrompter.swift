import Foundation
import MTCDomain

/// Decides when to ask for an App Store rating: only after an **approved** simulacro — the
/// user's best moment in the app — never after a rejected one, and at most once every
/// `cooldownDays`. iOS caps the system prompt at three a year on top of this, and may show
/// nothing at all: the request is a hint, not a guarantee.
///
/// State lives in `UserDefaults`, under keys of its own: they belong to no setting, so they
/// are not in the parity profile's table of preference keys.
@MainActor
public final class ReviewPrompter {
    static let lastPromptDateKey = "review_prompt_last_date"
    static let countedEvaluationKey = "review_prompt_last_evaluation_id"

    private let defaults: UserDefaults
    private let now: () -> Date
    private let cooldownDays: Int

    public init(
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init,
        cooldownDays: Int = 120
    ) {
        self.defaults = defaults
        self.now = now
        self.cooldownDays = cooldownDays
    }

    /// Records a finished evaluation and answers whether to ask for a rating now. It does not
    /// start the cooldown: call `recordReviewRequested()` when the request is actually made, so
    /// leaving the screen before it doesn't cost the next 120 days.
    /// Calling it twice for the same evaluation (the summary loads again) counts it once.
    public func shouldRequestReview(after evaluation: MTCDomain.Evaluation) -> Bool {
        guard evaluation.outcome == .approved else { return false }
        guard defaults.string(forKey: Self.countedEvaluationKey) != evaluation.id else { return false }
        defaults.set(evaluation.id, forKey: Self.countedEvaluationKey)

        if let last = defaults.object(forKey: Self.lastPromptDateKey) as? Date,
           now().timeIntervalSince(last) < TimeInterval(cooldownDays) * 86_400 {
            return false
        }
        return true
    }

    /// Starts the cooldown. Call it right when the system request is made.
    public func recordReviewRequested() {
        defaults.set(now(), forKey: Self.lastPromptDateKey)
    }
}
