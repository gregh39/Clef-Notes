import SwiftUI

struct PitchGameView: View {
    let scores: GameScores
    @State private var game: PitchGame?

    var body: some View {
        Group {
            if let game {
                if game.isFinished {
                    GameResults(level: game.level, score: game.score, length: PitchGame.length, isNewBest: game.isNewBest,
                                titles: ["Good Practice!", "Nicely Done!", "Beautiful Listening!", "What an Ear!"],
                                play: play) { self.game = nil }
                } else {
                    PitchGameRound(game: game)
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
        .navigationTitle("Pitch Game")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func play(_ level: PitchGame.Level) {
        game = PitchGame(level: level, scores: scores)
    }

    private var levels: some View {
        List {
            Section {
                ForEach(PitchGame.Level.allCases) { level in
                    GameLevelRow(level: level, best: scores.best(level.scoreName)) { play(level) }
                }
            } header: {
                Text("Choose a Level")
            } footer: {
                Text("You'll hear two notes. The first is there to compare with, so nobody needs perfect pitch. Listen as often as you like.")
            }
        }
    }
}

// MARK: - Playing

private struct PitchGameRound: View {
    let game: PitchGame
    @State private var sound = GameSound()
    @AppStorage(NeighborsManager.showsCardKey) private var showsNeighbors = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    Text("Question \(game.number) of \(PitchGame.length)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if showsNeighbors && !dynamicTypeSize.isAccessibilitySize {
                        // Mrs. Okafor loves music, and dances when an answer is right.
                        NeighborPortrait(neighbor: .okafor, isAnimated: true, music: game.wasRight ? 1 : 0)
                            .frame(maxWidth: 420)
                            .frame(height: pictureHeight(in: geometry.size.height))
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    }
                    Text(message)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 52)
                    listening
                    choices
                }
                .padding()
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameNextButton(isLast: game.number == PitchGame.length, isShown: game.picked != nil) { game.next() }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sensoryFeedback(trigger: game.picked) { _, picked in
            picked == nil ? nil : game.wasRight ? .success : .impact(weight: .light)
        }
        .task(id: game.number) {
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { playQuestion() }
        }
        .onDisappear { sound.stop() }
    }

    /// Whatever the question and answers leave.
    private func pictureHeight(in height: Double) -> Double {
        let rows = (game.question.choices.count + columnCount - 1) / columnCount
        return min(220, max(90, height - 230 - Double(rows) * 64))
    }

    private var columnCount: Int {
        guard dynamicTypeSize.isAccessibilitySize else { return min(game.question.choices.count, 4) }
        return game.level == .higherLower ? 1 : 2
    }

    private var message: String {
        guard game.picked != nil else {
            return game.level == .higherLower
                ? "Is the second note higher or lower?"
                : "The first note is \(PitchGame.Choice.note(game.question.first).title). What's the second?"
        }
        let answer = game.question.answer
        if game.wasRight {
            let praise = ["Yes, that's it!", "Lovely listening!", "You've got it!", "Right again!"]
            // "Right again" only makes sense after another right answer.
            let count = game.score > 1 ? praise.count : praise.count - 1
            return praise[game.number % count]
        }
        return game.level == .higherLower
            ? "Good try! The second note was \(answer.title.lowercased())."
            : "Good try! That was \(answer.title). Hear the difference?"
    }

    // MARK: Listening

    @ViewBuilder
    private var listening: some View {
        if let picked = game.picked, !game.wasRight, case .note(let midi) = picked {
            HStack(spacing: 12) {
                GameListenButton(title: "Hear \(picked.title)") { playPair(game.question.first, midi) }
                    .accessibilityLabel("Hear \(picked.spokenName), your answer")
                GameListenButton(title: "Hear \(game.question.answer.title)", action: playQuestion)
                    .accessibilityLabel("Hear \(game.question.answer.spokenName), the right answer")
            }
        } else {
            GameListenButton(title: "Listen Again", action: playQuestion)
        }
    }

    private func playQuestion() { playPair(game.question.first, game.question.second) }

    private func playPair(_ first: Int, _ second: Int) {
        sound.play([.init(midi: first, length: 1.5), .init(midi: second, length: 2.2, delay: 1.5)], voice: .mallet)
    }

    // MARK: Answers

    private var choices: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columnCount), spacing: 10) {
            ForEach(game.question.choices, id: \.self) { choice in
                GameAnswerButton(
                    title: choice.title, otherName: choice.otherName,
                    arrow: choice == .higher ? "arrow.up" : choice == .lower ? "arrow.down" : nil,
                    spokenName: choice.spokenName, result: result(for: choice)
                ) { game.pick(choice) }
            }
        }
    }

    private func result(for choice: PitchGame.Choice) -> GameAnswerButton.Result? {
        guard let picked = game.picked else { return nil }
        return choice == game.question.answer ? .right : choice == picked ? .wrong : .other
    }
}
