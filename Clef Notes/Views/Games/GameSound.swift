import AVFoundation

/// Plays the notes in the games. Notes are made in code, so there are no sound files.
@MainActor
final class GameSound {
    enum Voice {
        /// Like a marimba, but it rings for longer.
        case mallet
        /// A small singing voice.
        case mouse
    }

    struct Note: Hashable {
        /// 60 is middle C.
        var midi: Int
        var length = 0.8
        /// Seconds after the start of the phrase.
        var delay = 0.0
    }

    private struct BufferKey: Hashable {
        let midi: Int
        let length: Double
        let voice: Voice
        let a4: Double
    }

    private let engine = AVAudioEngine()
    /// Several, so a note can ring while the next one starts.
    private let players = (0..<4).map { _ in AVAudioPlayerNode() }
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var buffers: [BufferKey: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var hasSession = false

    init() {
        for player in players {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
        }
    }

    /// Plays notes, replacing whatever is still playing unless `overlapping`.
    func play(_ notes: [Note], voice: Voice, overlapping: Bool = false) {
        guard startIfNeeded() else { return }
        if !overlapping { players.forEach { $0.stop() } }
        players.forEach { if !$0.isPlaying { $0.play() } }

        let now = mach_absolute_time()
        for note in notes {
            guard let buffer = buffer(for: note, voice: voice) else { continue }
            let player = players[nextPlayer]
            nextPlayer = (nextPlayer + 1) % players.count
            let time = note.delay == 0 ? nil
                : AVAudioTime(hostTime: now + AVAudioTime.hostTime(forSeconds: note.delay))
            player.scheduleBuffer(buffer, at: time, options: time == nil ? .interrupts : [])
        }
    }

    /// Call when the game leaves the screen.
    func stop() {
        players.forEach { $0.stop() }
        engine.stop()
        guard hasSession else { return }
        hasSession = false
        AudioManager.shared.releaseSession(for: .game)
    }

    /// The engine stops by itself after an interruption or a change of headphones, so this
    /// runs before every sound.
    private func startIfNeeded() -> Bool {
        if !hasSession {
            hasSession = AudioManager.shared.requestSession(for: .game, category: .playback, options: .mixWithOthers)
        }
        guard hasSession else { return false }
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                print("GameSound: failed to start: \(error)")
                return false
            }
        }
        return engine.isRunning
    }

    // MARK: - Making notes

    private func buffer(for note: Note, voice: Voice) -> AVAudioPCMBuffer? {
        let a4 = SettingsManager.shared.a4Frequency
        let key = BufferKey(midi: note.midi, length: note.length, voice: voice, a4: a4)
        if let ready = buffers[key] { return ready }

        let rate = format.sampleRate
        let count = Int(note.length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)

        let frequency = a4 * pow(2, Double(note.midi - 69) / 12)
        var phase = 0.0
        for index in 0..<count {
            let t = Double(index) / rate
            // Never starts or ends suddenly, which would click.
            let edge = min(1, t / (voice == .mouse ? 0.03 : 0.004)) * min(1, (note.length - t) / (voice == .mouse ? 0.06 : 0.3))
            let value: Double
            switch voice {
            case .mallet:
                phase += frequency / rate
                let angle = 2 * Double.pi * phase
                value = exp(-1.1 * t) * (sin(angle) + 0.3 * sin(2 * angle) * exp(-2 * t))
                    + 0.18 * exp(-14 * t) * sin(4 * angle)
            case .mouse:
                let vibrato = 1 + 0.007 * sin(2 * .pi * 6 * t) * min(1, t / 0.2)
                phase += frequency * vibrato / rate
                let angle = 2 * Double.pi * phase
                value = 0.6 * (sin(angle) + 0.35 * sin(2 * angle) + 0.1 * sin(3 * angle))
            }
            samples[index] = Float(value * edge * 0.45)
        }
        buffers[key] = buffer
        return buffer
    }
}
