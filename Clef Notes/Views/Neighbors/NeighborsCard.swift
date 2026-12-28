import SwiftUI

/// Shows on the Sessions screen when a note is waiting, and opens the student's building.
struct NeighborsCard: View {
    @ObservedObject var student: StudentCD
    @ObservedObject private var neighbors = NeighborsManager.shared
    /// The student's container presents the building (`neighborsSheet`). A sheet attached here
    /// would start over when the iPhone Duo folds.
    @Binding var showingBuilding: Bool

    var body: some View {
        let building = neighbors.building(for: student) ?? .init()
        let waiting = building.waiting

        Button { showingBuilding = true } label: {
            HStack(spacing: 14) {
                NeighborPortrait(neighbor: waiting.last?.author ?? building.letters.first?.author ?? .okafor,
                                 isAnimated: !waiting.isEmpty && !showingBuilding)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(waiting)).font(.headline)
                    Text(subtitle(waiting)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if waiting.isEmpty {
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                } else {
                    Image(systemName: "envelope.fill").font(.title3).foregroundStyle(Tint(0xD63F7C).color)
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens The Neighbors")
        .onAppear { neighbors.follow(student) }
    }

    private func title(_ waiting: [NeighborLetter]) -> String {
        switch waiting.count {
        case 0: "The Neighbors"
        case 1: "A Note Under Your Door"
        default: "\(waiting.count) Notes Under Your Door"
        }
    }

    private func subtitle(_ waiting: [NeighborLetter]) -> String {
        guard let author = waiting.last?.author else { return "See who's home at Clef Court" }
        let name = author == .mice ? "the Mice" : author.name
        return waiting.count == 1 ? "From \(name)" : "The latest is from \(name)"
    }
}

extension View {
    /// Presents the student's building.
    func neighborsSheet(isPresented: Binding<Bool>, student: StudentCD) -> some View {
        sheet(isPresented: isPresented) {
            NavigationStack {
                NeighborsView(student: student)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { isPresented.wrappedValue = false } }
                    }
            }
        }
    }
}
