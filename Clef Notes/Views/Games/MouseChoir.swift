import Foundation
import TelemetryDeck

/// A memory game. The mice sing a tune one note longer each time, and you sing it back.
@MainActor
@Observable
final class MouseChoir {
    enum Phase { case ready, singing, yourTurn, cheering, tryAgain, finished }

    static let scoreName = "mouseChoir"
    static let secondChances = 2

    private(set) var phase = Phase.ready
    /// The mouse singing now.
    private(set) var singer: ChoirMouse?
    private(set) var tune: [ChoirMouse] = []
    /// How much of the tune has been sung back.
    private(set) var position = 0
    private(set) var chancesLeft = secondChances
    /// The longest tune sung back in this game.
    private(set) var remembered = 0
    private(set) var isNewBest = false

    private let scores: GameScores
    private let sound = GameSound()
    private var turn: Task<Void, Never>?
    private var singing: Task<Void, Never>?

    init(scores: GameScores) { self.scores = scores }

    var isPlaying: Bool { phase != .ready && phase != .finished }

    func start() {
        TelemetryDeck.signal("mouse_choir_started")
        tune = []
        remembered = 0
        chancesLeft = Self.secondChances
        isNewBest = false
        addNote()
        performTune(after: 0.5)
    }

    /// Before and after a game, the mice sing whenever they're tapped, just for fun.
    func tap(_ mouse: ChoirMouse) {
        switch phase {
        case .ready, .finished: sing(mouse, for: 0.5)
        case .yourTurn: answer(mouse)
        case .singing, .cheering, .tryAgain: break
        }
    }

    /// Call when the game leaves the screen.
    func stop() {
        turn?.cancel()
        singing?.cancel()
        singer = nil
        phase = .ready
        sound.stop()
    }

    private func answer(_ mouse: ChoirMouse) {
        sing(mouse, for: 0.4)
        guard mouse == tune[position] else { return miss() }
        position += 1
        guard position == tune.count else { return }
        remembered = tune.count
        phase = .cheering
        addNote()
        performTune(after: 1.4)
    }

    private func miss() {
        guard chancesLeft > 0 else {
            phase = .finished
            isNewBest = scores.record(remembered, for: Self.scoreName)
            TelemetryDeck.signal("mouse_choir_ended", parameters: ["remembered": "\(remembered)"])
            return
        }
        chancesLeft -= 1
        phase = .tryAgain
        performTune(after: 1.8)
    }

    private func addNote() {
        // Never the same mouse three times running.
        let tired = tune.suffix(2).count == 2 && tune.suffix(2).first == tune.last ? tune.last : nil
        tune.append(ChoirMouse.allCases.filter { $0 != tired }.randomElement()!)
    }

    private func performTune(after delay: Double) {
        turn?.cancel()
        turn = Task {
            try? await Task.sleep(for: .seconds(delay))
            // A little faster as the tune grows.
            let beat = max(0.42, 0.72 - Double(tune.count) * 0.03)
            for mouse in tune {
                guard !Task.isCancelled else { return }
                phase = .singing
                sing(mouse, for: beat * 0.8)
                try? await Task.sleep(for: .seconds(beat))
            }
            guard !Task.isCancelled else { return }
            position = 0
            phase = .yourTurn
        }
    }

    private func sing(_ mouse: ChoirMouse, for length: Double) {
        sound.play([.init(midi: mouse.midi, length: length)], voice: .mouse, overlapping: true)
        singing?.cancel()
        singer = mouse
        singing = Task {
            try? await Task.sleep(for: .seconds(length))
            if !Task.isCancelled { singer = nil }
        }
    }
}

/// The mice from low to high. Together they sing a C major chord, so any tune sounds nice.
enum ChoirMouse: String, CaseIterable, Identifiable {
    case tiny, pip, dot, crumb

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    var midi: Int {
        switch self {
        case .tiny: 72
        case .pip: 76
        case .dot: 79
        case .crumb: 84
        }
    }

    var spokenNote: String {
        switch self {
        case .tiny: "lowest note"
        case .pip: "second lowest note"
        case .dot: "second highest note"
        case .crumb: "highest note"
        }
    }
}
