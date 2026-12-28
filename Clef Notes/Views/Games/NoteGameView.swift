import SwiftUI

struct NoteGameView: View {
    let scores: GameScores
    @State private var clef: Clef
    @State private var game: NoteGame?
    @AppStorage(NeighborsManager.showsCardKey) private var showsNeighbors = true

    init(scores: GameScores, instrument: Instrument?) {
        self.scores = scores
        _clef = State(initialValue: scores.clef ?? .usual(for: instrument))
    }

    var body: some View {
        Group {
            if let game {
                if game.isFinished {
                    GameResults(level: game.level, score: game.score, length: NoteGame.length, isNewBest: game.isNewBest,
                                titles: ["Good Practice!", "Nicely Done!", "Beautiful Reading!", "What a Reader!"],
                                play: play) { self.game = nil }
                } else {
                    NoteGameRound(game: game)
                        .id(ObjectIdentifier(game))
                        .toolbar {
                            ToolbarItem(placement: .primaryAction) {
                                Button("Levels") { self.game = nil }
                            }
                        }
                }
            } else {
                levels
            }
        }
        .navigationTitle("Name That Note")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func play(_ level: NoteGame.Level) {
        game = NoteGame(level: level, clef: clef, scores: scores)
    }

    private var levels: some View {
        List {
            Section("Clef") {
                Picker("Clef", selection: $clef) {
                    ForEach(Clef.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: clef) { scores.clef = clef }
            }
            Section {
                ForEach(NoteGame.Level.allCases) { level in
                    GameLevelRow(level: level, best: scores.best(level.scoreName(in: clef))) { play(level) }
                }
            } header: {
                Text("Choose a Level")
            } footer: {
                Text(showsNeighbors
                     ? "Mr. Pruitt's sheet music is all mixed up. Help him by naming the notes."
                     : "Name each note on the staff. There's no hurry.")
            }
        }
    }
}

private struct NoteGameRound: View {
    let game: NoteGame
    @State private var sound = GameSound()
    @AppStorage(NeighborsManager.showsCardKey) private var showsNeighbors = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { geometry in
            let pictureHeight = min(220, max(170, geometry.size.height - 350))
            ScrollView {
                VStack(spacing: 16) {
                    Text("Question \(game.number) of \(NoteGame.length)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 0) {
                        if showsNeighbors && !dynamicTypeSize.isAccessibilitySize {
                            // He can't help smiling when an answer is right, and never looks cross about a miss.
                            NeighborPortrait(neighbor: .pruitt, isAnimated: true, charmed: game.wasRight ? 1 : 0.45)
                                .frame(width: pictureHeight * 0.68)
                        }
                        StaffView(note: game.note, isAnswered: game.picked != nil, mistake: game.pickedNote)
                    }
                    .frame(height: pictureHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    Text(message)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 52)
                    answers
                    GameListenButton(title: "Hear \(game.note.letter.title)") { hearNote() }
                        .opacity(game.picked == nil ? 0 : 1)
                        .disabled(game.picked == nil)
                        .accessibilityHidden(game.picked == nil)
                }
                .padding()
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameNextButton(isLast: game.number == NoteGame.length, isShown: game.picked != nil) { game.next() }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sensoryFeedback(trigger: game.picked) { _, picked in
            picked == nil ? nil : game.wasRight ? .success : .impact(weight: .light)
        }
        .onDisappear { sound.stop() }
    }

    private var message: String {
        guard game.picked != nil else { return "What's this note called?" }
        if game.wasRight {
            return ["Yes, that's it!", "Lovely reading!", "You've got it!", "Exactly right!"][game.number % 4]
        }
        return "Good try! That's \(game.note.letter.title), \(game.note.place)."
    }

    private func hearNote() {
        sound.play([.init(midi: game.note.midi, length: 2)], voice: .mallet)
    }

    private var answers: some View {
        VStack(spacing: 10) {
            ForEach([NoteLetter.alphabetical.prefix(4), NoteLetter.alphabetical.suffix(3)], id: \.first) { row in
                HStack(spacing: 10) {
                    ForEach(row) { letter in
                        GameAnswerButton(title: letter.title, spokenName: letter.title, result: result(for: letter)) {
                            game.pick(letter)
                            hearNote()
                        }
                    }
                }
            }
        }
    }

    private func result(for letter: NoteLetter) -> GameAnswerButton.Result? {
        guard let picked = game.picked else { return nil }
        return letter == game.note.letter ? .right : letter == picked ? .wrong : .other
    }
}
