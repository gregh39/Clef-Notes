import Foundation
import TelemetryDeck

/// Reading practice: name the note on the staff, in the clef the student reads.
@MainActor
@Observable
final class NoteGame {
    nonisolated enum Level: String, GameLevel {
        case lines, spaces, staff, ledgers

        var title: String {
            switch self {
            case .lines: "On the Lines"
            case .spaces: "In the Spaces"
            case .staff: "The Whole Staff"
            case .ledgers: "Above and Below"
            }
        }

        var detail: String {
            switch self {
            case .lines: "The five notes on a line."
            case .spaces: "The four notes in between."
            case .staff: "Lines and spaces together."
            case .ledgers: "Notes that climb off the staff."
            }
        }

        func positions(in clef: Clef) -> [Int] {
            switch self {
            case .lines: [0, 2, 4, 6, 8]
            case .spaces: [1, 3, 5, 7]
            case .staff: Array(0...8)
            case .ledgers: Array(clef.lowest ... -1) + Array(9...12)
            }
        }

        func scoreName(in clef: Clef) -> String { "notes.\(clef.rawValue).\(rawValue)" }
    }

    static let length = 10

    let level: Level
    let clef: Clef
    private(set) var number = 0
    private(set) var score = 0
    private(set) var note: StaffNote
    private(set) var picked: NoteLetter?
    private(set) var isFinished = false
    private(set) var isNewBest = false

    private let scores: GameScores

    init(level: Level, clef: Clef, scores: GameScores) {
        self.level = level
        self.clef = clef
        self.scores = scores
        note = StaffNote(clef: clef, position: 0)
        TelemetryDeck.signal("note_game_started", parameters: ["level": level.rawValue, "clef": clef.rawValue])
        next()
    }

    var wasRight: Bool { picked == note.letter }

    /// The nearest note with the name that was picked, to show beside the right one after a miss.
    var pickedNote: StaffNote? {
        guard let picked, !wasRight else { return nil }
        // Within what the staff has room to show.
        return (-5...12).sorted { abs($0 - note.position) < abs($1 - note.position) }
            .map { StaffNote(clef: clef, position: $0) }.first { $0.letter == picked }
    }

    func pick(_ letter: NoteLetter) {
        guard picked == nil, !isFinished else { return }
        picked = letter
        if wasRight { score += 1 }
    }

    func next() {
        guard number < Self.length else {
            isFinished = true
            isNewBest = scores.record(score, for: level.scoreName(in: clef))
            TelemetryDeck.signal("note_game_ended", parameters: [
                "level": level.rawValue, "clef": clef.rawValue, "score": "\(score)"
            ])
            return
        }
        let positions = level.positions(in: clef).filter { number == 0 || $0 != note.position }
        number += 1
        picked = nil
        note = StaffNote(clef: clef, position: positions.randomElement()!)
    }
}

nonisolated enum NoteLetter: Int, CaseIterable, Identifiable {
    case c, d, e, f, g, a, b

    var id: Int { rawValue }
    var title: String { ["C", "D", "E", "F", "G", "A", "B"][rawValue] }
    var semitones: Int { [0, 2, 4, 5, 7, 9, 11][rawValue] }

    /// The order they're learned in.
    static let alphabetical: [NoteLetter] = [.a, .b, .c, .d, .e, .f, .g]
}

nonisolated enum Clef: String, CaseIterable, Identifiable {
    case treble, alto, bass

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// The clef a player of this instrument usually reads.
    static func usual(for instrument: Instrument?) -> Clef {
        switch instrument {
        case .viola: .alto
        case .cello, .doubleBass, .bassoon, .contrabassoon, .trombone, .bassTrombone, .tuba, .bassGuitar, .timpani: .bass
        default: .treble
        }
    }

    /// Steps from the C below the lowest octave to the bottom line: E4, F3 or G2.
    fileprivate var bottomLine: Int {
        switch self {
        case .treble: 4 * 7 + 2
        case .alto: 3 * 7 + 3
        case .bass: 2 * 7 + 4
        }
    }

    /// Down to the violin's low G, and the viola's and cello's low C.
    var lowest: Int {
        switch self {
        case .treble: -5
        case .alto: -3
        case .bass: -4
        }
    }
}

nonisolated struct StaffNote: Equatable {
    let clef: Clef
    /// 0 is the bottom line, 1 the space above it, and 8 the top line.
    let position: Int

    private var steps: Int { clef.bottomLine + position }
    var letter: NoteLetter { NoteLetter(rawValue: steps % 7)! }
    /// 60 is middle C.
    var midi: Int { (steps / 7 + 1) * 12 + letter.semitones }

    /// Where it sits, counting up from the bottom.
    var place: String {
        let names = ["first", "second", "third", "fourth", "fifth"]
        switch position {
        case 0...8: return position.isMultiple(of: 2) ? "on the \(names[position / 2]) line" : "in the \(names[position / 2]) space"
        case 9...: return "above the staff"
        default: return "below the staff"
        }
    }

    /// Enough for someone using VoiceOver to work out the note.
    var spokenPlace: String {
        switch position {
        case 0...8: "\(place), counting from the bottom"
        case 9...: "\(position - 8) \(position == 9 ? "step" : "steps") above the top line"
        default: "\(-position) \(position == -1 ? "step" : "steps") below the bottom line"
        }
    }
}
