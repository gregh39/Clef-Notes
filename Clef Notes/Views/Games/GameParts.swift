import SwiftUI

// Shared by the games that ask ten questions, the Pitch Game and Name That Note.

nonisolated protocol GameLevel: CaseIterable, Identifiable, Equatable where AllCases == [Self] {
    var title: String { get }
    var detail: String { get }
}

nonisolated extension GameLevel {
    var id: String { title }

    var next: Self? {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self), index + 1 < all.count else { return nil }
        return all[index + 1]
    }
}

struct GameLevelRow<Level: GameLevel>: View {
    let level: Level
    let best: Int
    let play: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: play) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(level.title).font(.headline)
                    Text(level.detail).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                GameStars(count: GameStars.earned(by: best))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }
}

struct GameAnswerButton: View {
    enum Result { case right, wrong, other }

    let title: String
    var otherName: String?
    var arrow: String?
    let spokenName: String
    /// nil until the question is answered.
    let result: Result?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    if let arrow { Image(systemName: arrow) }
                    if result == .right { Image(systemName: "checkmark").imageScale(.small) }
                    if result == .wrong { Image(systemName: "xmark").imageScale(.small) }
                    Text(title)
                }
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                if let otherName { Text(otherName).font(.caption.weight(.semibold)) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Not disabled after answering: that would fade the right answer.
        .allowsHitTesting(result == nil)
        .accessibilityLabel(spokenName)
        .accessibilityValue(result == .right ? "Right answer" : result == .wrong ? "Your answer" : "")
    }

    private var color: AnyShapeStyle {
        switch result {
        case nil: AnyShapeStyle(.tint)
        case .right: AnyShapeStyle(Color.green)
        case .wrong: AnyShapeStyle(Color.orange)
        case .other: AnyShapeStyle(Color.gray.opacity(0.45))
        }
    }
}

/// Goes in a bottom safe area inset, so it's on screen however many answers there are.
struct GameNextButton: View {
    let isLast: Bool
    let isShown: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(isLast ? "See How You Did" : "Next").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .frame(maxWidth: 488)
        .padding(.horizontal)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        // Keeps its space, so nothing moves when it appears.
        .opacity(isShown ? 1 : 0)
        .disabled(!isShown)
        .accessibilityHidden(!isShown)
        .background(Color(.systemGroupedBackground))
    }
}

struct GameListenButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "speaker.wave.2.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

/// The end of a game.
struct GameResults<Level: GameLevel>: View {
    let level: Level
    let score: Int
    let length: Int
    let isNewBest: Bool
    /// For no stars up to three.
    let titles: [String]
    let play: (Level) -> Void
    let showLevels: () -> Void

    var body: some View {
        let stars = GameStars.earned(by: score)
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    GameStars(count: stars).font(.system(size: 44))
                    Text(titles[stars]).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("\(score) of \(length)").font(.title.bold()).foregroundStyle(.tint)
                    Text(isNewBest ? "That's your best yet!" : level.title).foregroundStyle(.secondary)
                    VStack(spacing: 12) {
                        if stars >= 2, let next = level.next {
                            Button { play(next) } label: { Text("Try \(next.title)").frame(maxWidth: .infinity) }
                                .buttonStyle(.borderedProminent)
                            Button { play(level) } label: { Text("Play Again").frame(maxWidth: .infinity) }
                                .buttonStyle(.bordered)
                        } else {
                            Button { play(level) } label: { Text("Play Again").frame(maxWidth: .infinity) }
                                .buttonStyle(.borderedProminent)
                        }
                        Button("Choose a Level", action: showLevels)
                    }
                    .controlSize(.large)
                    .padding(.top, 16)
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}

struct GameStars: View {
    let count: Int

    /// For a score out of ten.
    static func earned(by score: Int) -> Int {
        switch score {
        case 9...: 3
        case 7...: 2
        case 5...: 1
        default: 0
        }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: index < count ? "star.fill" : "star")
                    .foregroundStyle(index < count ? AnyShapeStyle(Color.yellow) : AnyShapeStyle(.tertiary))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) of 3 stars")
    }
}
