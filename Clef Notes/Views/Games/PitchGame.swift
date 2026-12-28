import Foundation
import TelemetryDeck

/// Ear training: every question plays a first note to compare with, so it can be learned.
/// Naming a note with nothing to compare it to takes perfect pitch, which few people have.
@MainActor
@Observable
final class PitchGame {
    nonisolated enum Level: String, GameLevel {
        case higherLower, threeNotes, scale, allNotes

        var title: String {
            switch self {
            case .higherLower: "Higher or Lower"
            case .threeNotes: "Three Notes"
            case .scale: "The Whole Scale"
            case .allNotes: "Every Note"
            }
        }

        var detail: String {
            switch self {
            case .higherLower: "Which way does the second note go?"
            case .threeNotes: "A new set of three every time."
            case .scale: "All the notes from C to B."
            case .allNotes: "Sharps and flats too."
            }
        }

        var scoreName: String { "pitch.\(rawValue)" }
    }

    enum Choice: Hashable {
        case lower, higher
        case note(Int)

        private static let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
        private static let flats = [1: "D♭", 3: "E♭", 6: "G♭", 8: "A♭", 10: "B♭"]

        var title: String {
            switch self {
            case .lower: "Lower"
            case .higher: "Higher"
            case .note(let midi): Self.names[midi % 12]
            }
        }

        /// The other name of a black key.
        var otherName: String? {
            guard case .note(let midi) = self else { return nil }
            return Self.flats[midi % 12]
        }

        /// How VoiceOver says it.
        var spokenName: String {
            guard let otherName else { return title }
            return "\(title) or \(otherName)"
                .replacingOccurrences(of: "♯", with: " sharp").replacingOccurrences(of: "♭", with: " flat")
        }
    }

    struct Question: Equatable {
        var first: Int
        var second: Int
        var answer: Choice
        var choices: [Choice]
    }

    static let length = 10
    static let homeNote = 60

    let level: Level
    private(set) var number = 0
    private(set) var score = 0
    private(set) var question = Question(first: homeNote, second: homeNote, answer: .higher, choices: [])
    private(set) var picked: Choice?
    private(set) var isFinished = false
    private(set) var isNewBest = false

    private let scores: GameScores

    init(level: Level, scores: GameScores) {
        self.level = level
        self.scores = scores
        TelemetryDeck.signal("pitch_game_started", parameters: ["level": level.rawValue])
        next()
    }

    var wasRight: Bool { picked == question.answer }

    func pick(_ choice: Choice) {
        guard picked == nil, !isFinished else { return }
        picked = choice
        if wasRight { score += 1 }
    }

    func next() {
        guard number < Self.length else {
            isFinished = true
            isNewBest = scores.record(score, for: level.scoreName)
            TelemetryDeck.signal("pitch_game_ended", parameters: ["level": level.rawValue, "score": "\(score)"])
            return
        }
        number += 1
        picked = nil
        question = Self.makeQuestion(level, number: number, after: question)
    }

    static func makeQuestion(_ level: Level, number: Int, after previous: Question?) -> Question {
        switch level {
        case .higherLower: higherLowerQuestion(number: number)
        case .threeNotes: threeNotesQuestion(after: previous)
        case .scale: homeQuestion([60, 62, 64, 65, 67, 69, 71], after: previous)
        case .allNotes: homeQuestion(Array(60...71), after: previous)
        }
    }

    /// Starts with big jumps and ends with small steps.
    private static func higherLowerQuestion(number: Int) -> Question {
        let steps = switch number {
        case ...3: 7...12
        case ...7: 4...7
        default: 1...3
        }
        let first = Int.random(in: 62...70), isHigher = Bool.random()
        let second = first + Int.random(in: steps) * (isHigher ? 1 : -1)
        return Question(first: first, second: second, answer: isHigher ? .higher : .lower, choices: [.lower, .higher])
    }

    /// Three different notes each time, and the lowest plays first. They have no sharps or flats,
    /// which come in the last level, and are never only a half step apart.
    private static func threeNotesQuestion(after previous: Question?) -> Question {
        let naturals = [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81]
        var notes: [Int]
        repeat {
            let low = Int.random(in: 0..<7)
            let middle = low + Int.random(in: 1...3)
            notes = [low, middle, middle + Int.random(in: 1...3)].map { naturals[$0] }
        } while notes[1] - notes[0] < 2 || notes[2] - notes[1] < 2 || notes.map(Choice.note) == previous?.choices
        let second = notes.randomElement()!
        return Question(first: notes[0], second: second, answer: .note(second), choices: notes.map(Choice.note))
    }

    /// Always starts from C, and never has the same answer twice in a row.
    private static func homeQuestion(_ notes: [Int], after previous: Question?) -> Question {
        let second = notes.filter { previous?.answer != .note($0) }.randomElement()!
        return Question(first: homeNote, second: second, answer: .note(second), choices: notes.map(Choice.note))
    }
}
