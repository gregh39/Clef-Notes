import SwiftUI

/// The games, opened from the menu. They're free.
struct GamesView: View {
    let student: StudentCD?
    @AppStorage(NeighborsManager.showsCardKey) private var showsNeighbors = true

    private var scores: GameScores {
        GameScores(studentKey: student.map { PracticeHabitsManager.key(for: $0) })
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    MouseChoirView(scores: scores)
                } label: {
                    row("Mouse Choir", "Remember the tune and sing it back.") {
                        NeighborPortrait(neighbor: .mice, isAnimated: true)
                    }
                }
                NavigationLink {
                    PitchGameView(scores: scores)
                } label: {
                    row("Pitch Game", "Train your ear, one level at a time.") {
                        host(.okafor, orSymbol: "ear")
                    }
                }
                NavigationLink {
                    NoteGameView(scores: scores, instrument: student?.instrumentType)
                } label: {
                    row("Name That Note", "Read the notes on the staff.") {
                        host(.pruitt, orSymbol: "music.note")
                    }
                }
            } footer: {
                if let name = student?.name { Text("Best scores are saved for \(name) on this \(UIDevice.current.model).") }
            }
        }
        .navigationTitle("Games")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The neighbor who runs the game, unless The Neighbors is turned off.
    @ViewBuilder
    private func host(_ neighbor: Neighbor, orSymbol symbol: String) -> some View {
        if showsNeighbors {
            NeighborPortrait(neighbor: neighbor, isAnimated: true)
        } else {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.tint.opacity(0.15))
        }
    }

    private func row(_ title: String, _ detail: String, @ViewBuilder picture: () -> some View) -> some View {
        HStack(spacing: 14) {
            picture()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
