import Foundation

/// Best scores, kept on this device for each student.
struct GameScores {
    /// `PracticeHabitsManager.key(for:)`, or nil when there's no student yet.
    let studentKey: String?

    func best(_ game: String) -> Int {
        UserDefaults.standard.integer(forKey: key(game))
    }

    /// Saves the score if it's the best, and returns whether it beat an earlier one. A first
    /// score is always the best, so there's nothing to celebrate yet.
    @discardableResult
    func record(_ score: Int, for game: String) -> Bool {
        let previous = best(game)
        guard score > previous else { return false }
        UserDefaults.standard.set(score, forKey: key(game))
        return previous > 0
    }

    /// The clef chosen in Name That Note, or nil until someone chooses.
    var clef: Clef? {
        get { UserDefaults.standard.string(forKey: clefKey).flatMap(Clef.init) }
        nonmutating set { UserDefaults.standard.set(newValue?.rawValue, forKey: clefKey) }
    }

    private var clefKey: String { "games.clef.\(studentKey ?? "none")" }
    private func key(_ game: String) -> String { "games.best.\(game).\(studentKey ?? "none")" }
}
