import SwiftUI

struct MouseChoirView: View {
    private let scores: GameScores
    @State private var choir: MouseChoir

    init(scores: GameScores) {
        self.scores = scores
        _choir = State(initialValue: MouseChoir(scores: scores))
    }

    var body: some View {
        GeometryReader { geometry in
            let isWide = geometry.size.width > geometry.size.height
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text(title)
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text(message)
                            .foregroundStyle(.secondary)
                            .frame(minHeight: 44, alignment: .top)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: isWide ? 4 : 2), spacing: 12) {
                        ForEach(ChoirMouse.allCases) { mouse in
                            ChoirMouseButton(mouse: mouse, isSinging: choir.singer == mouse) { choir.tap(mouse) }
                                .frame(height: mouseHeight(geometry.size, isWide: isWide))
                        }
                    }

                    status
                        .frame(minHeight: 80, alignment: .top)
                }
                .padding()
                .frame(maxWidth: isWide ? 760 : 520)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Mouse Choir")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(trigger: choir.phase) { _, phase in
            switch phase {
            case .cheering: .success
            case .tryAgain, .finished: .impact(weight: .light)
            default: nil
            }
        }
        .onChange(of: choir.phase) {
            if [.yourTurn, .tryAgain, .finished].contains(choir.phase) {
                AccessibilityNotification.Announcement("\(title). \(message)").post()
            }
        }
        .onDisappear { choir.stop() }
    }

    private func mouseHeight(_ size: CGSize, isWide: Bool) -> Double {
        isWide ? min(260, max(130, size.height * 0.45)) : min(230, max(120, size.height * 0.28))
    }

    private var title: String {
        switch choir.phase {
        case .ready: "Sing With the Mice"
        case .singing: "Listen…"
        case .yourTurn: "Your Turn!"
        case .cheering: "Bravo!"
        case .tryAgain: "Almost!"
        case .finished: "What a Concert!"
        }
    }

    private var message: String {
        switch choir.phase {
        case .ready:
            "They'll sing a tune. Tap them in the same order to sing it back. It gets one note longer each time."
        case .singing: "\(notes(choir.tune.count)) this time."
        case .yourTurn: "\(choir.position) of \(choir.tune.count)"
        case .cheering: "Here comes one more note."
        case .tryAgain: "They'll sing it again for you."
        case .finished:
            choir.remembered == 0 ? "The mice would love to sing with you again."
                : "You sang back \(notes(choir.remembered))." + (choir.isNewBest ? " That's your best yet!" : "")
        }
    }

    private func notes(_ count: Int) -> String { count == 1 ? "1 note" : "\(count) notes" }

    @ViewBuilder
    private var status: some View {
        if choir.isPlaying {
            HStack(spacing: 6) {
                Text("Second Chances")
                ForEach(0..<MouseChoir.secondChances, id: \.self) { index in
                    Image(systemName: index < choir.chancesLeft ? "heart.fill" : "heart")
                        .foregroundStyle(index < choir.chancesLeft ? AnyShapeStyle(Color.pink) : AnyShapeStyle(.tertiary))
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityElement()
            .accessibilityLabel("\(choir.chancesLeft) second chances left")
        } else {
            VStack(spacing: 8) {
                Button { choir.start() } label: {
                    Text(choir.phase == .finished ? "Sing Again" : "Start Singing").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                let best = scores.best(MouseChoir.scoreName)
                if best > 0 {
                    Text("Your best: \(notes(best))").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct ChoirMouseButton: View {
    let mouse: ChoirMouse
    let isSinging: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var voice = Eased(0, duration: 0.1)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
                    Canvas { context, size in
                        let voice = reduceMotion ? (isSinging ? 1 : 0) : voice.value(at: timeline.date)
                        let mood = NeighborsMood(t: reduceMotion ? 0.5 : timeline.date.timeIntervalSince(start))
                        draw(NeighborsPen(context: context), size, mood, voice)
                    }
                }
                Text(mouse.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(Tint.ink.color)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(Tint(0xFFF6E3).color)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(mouse.outfit.color, lineWidth: isSinging ? 6 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onChange(of: isSinging) { voice.move(to: isSinging ? 1 : 0) }
        .accessibilityLabel(mouse.name)
        .accessibilityHint("Sings the \(mouse.spokenNote)")
    }

    private func draw(_ pen: NeighborsPen, _ size: CGSize, _ mood: NeighborsMood, _ voice: Double) {
        let middle = size.width / 2, scale = size.height / 62
        pen.box(0, 0, size.width, size.height, Tint(0xFBE3A1))
        pen.glow(middle, size.height * 0.45, size.height * 0.8, .white, 0.25 + voice * 0.5)
        // The stage is the same book they use at home.
        pen.box(0, size.height - 9 * scale, size.width, size.height, Tint(0x3AA6A2))
        let stage = pen.at(middle, size.height - 5 * scale, scale: scale)
        Neighbor.drawSinger(stage, mood, mouse, voice: voice, moves: !reduceMotion)
        guard voice > 0 else { return }
        for side in [-1.0, 1.0] {
            let note = stage.at(side * 24, -34 - (reduceMotion ? 0 : voice * 6), degrees: side * 10).faded(voice)
            note.oval(-1.6, 0, 2.6, 2, mouse.outfit)
            note.line([p(0.6, -0.4), p(0.6, -9)], mouse.outfit, width: 1.1)
            note.line([p(0.6, -9), p(4.4, -7)], mouse.outfit, width: 1.6)
        }
    }
}
