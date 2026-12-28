import SwiftUI

/// Every note the neighbors have written, newest first.
struct NeighborsMailbox: View {
    @ObservedObject var student: StudentCD
    @ObservedObject private var neighbors = NeighborsManager.shared
    @Environment(\.dismiss) private var dismiss

    private var building: NeighborsManager.Building { neighbors.building(for: student) ?? .init() }

    var body: some View {
        NavigationStack {
            NeighborLetterList(letters: building.letters, student: student)
                .navigationTitle("Mailbox")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
        }
    }
}

/// Who a neighbor is, how they feel about the music, and what they've written.
struct NeighborProfile: View {
    let neighbor: Neighbor
    @ObservedObject var student: StudentCD
    @ObservedObject private var neighbors = NeighborsManager.shared
    @Environment(\.dismiss) private var dismiss

    private var building: NeighborsManager.Building { neighbors.building(for: student) ?? .init() }

    var body: some View {
        NavigationStack {
            NeighborLetterList(letters: building.letters.filter { $0.author == neighbor }, student: student) {
                Section {
                    VStack(spacing: 10) {
                        NeighborPortrait(neighbor: neighbor, isAnimated: true)
                            .frame(height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        Text(neighbor.mood(afterDays: building.practicedDays))
                            .font(.headline)
                        Text(neighbor.about)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("\(neighbor.name), \(neighbor.apartment)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// A list of notes. Tapping one opens it over the list.
private struct NeighborLetterList<Header: View>: View {
    let letters: [NeighborLetter]
    @ObservedObject var student: StudentCD
    @ViewBuilder let header: Header

    @ObservedObject private var neighbors = NeighborsManager.shared
    @State private var reading: NeighborLetter?
    @State private var start = Date.now

    private var unopened: Set<String> { neighbors.building(for: student)?.unopened ?? [] }

    var body: some View {
        List {
            header
            Section {
                ForEach(letters) { letter in
                    Button { read(letter) } label: { row(letter) }
                        .buttonStyle(.plain)
                }
            } footer: {
                if letters.isEmpty { Text("No notes yet.") }
            }
        }
        .accessibilityHidden(reading != nil)
        .overlay {
            if let reading {
                NeighborNoteDelivery(note: reading, arrives: false, closeTitle: "Put It Back",
                                     mood: { NeighborsMood(t: $0.timeIntervalSince(start)) }) {
                    withAnimation(.easeOut(duration: 0.2)) { self.reading = nil }
                }
                .id(reading.id)
                .transition(.opacity)
            }
        }
    }

    private func read(_ letter: NeighborLetter) {
        neighbors.open(letter, for: student)
        reading = letter
    }

    private func row(_ letter: NeighborLetter) -> some View {
        let isNew = unopened.contains(letter.id)
        return HStack(spacing: 12) {
            NeighborPortrait(neighbor: letter.author, isAnimated: false)
                .frame(width: 46, height: 46)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(letter.author.name).font(.headline)
                    Spacer()
                    Text(letter.date, format: .dateTime.month().day().year())
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                // Unopened notes stay a surprise.
                Text(isNew ? "Tap to open" : letter.text.replacingOccurrences(of: "\n", with: " "))
                    .font(.subheadline.weight(isNew ? .semibold : .regular))
                    .foregroundStyle(isNew ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .lineLimit(2)
            }
            if isNew {
                Circle().fill(.tint).frame(width: 9, height: 9).accessibilityLabel("Unopened")
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension NeighborLetterList where Header == EmptyView {
    init(letters: [NeighborLetter], student: StudentCD) {
        self.init(letters: letters, student: student) { EmptyView() }
    }
}

/// A neighbor in front of their own wallpaper.
struct NeighborPortrait: View {
    let neighbor: Neighbor
    let isAnimated: Bool
    /// 1 while there's something to dance to.
    var music = 0.0
    /// 1 brings out Mr. Pruitt's smile.
    var charmed = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isAnimated || reduceMotion)) { timeline in
            Canvas { context, size in
                let t = isAnimated && !reduceMotion ? timeline.date.timeIntervalSince(start) : 0.5
                let pen = NeighborsPen(context: context)
                pen.box(0, 0, size.width, size.height, wallpaper)
                // Portraits are drawn for a space 142 points tall.
                let scale = size.height / 150
                neighbor.drawPortrait(pen.at(0, size.height - 142 * scale, scale: scale),
                                      CGSize(width: size.width / scale, height: 142), NeighborsMood(t: t, music: music, charmed: charmed))
            }
        }
        .accessibilityHidden(true)
    }

    private var wallpaper: Tint {
        switch neighbor {
        case .okafor: Tint(0xF7C6B4)
        case .pruitt: Tint(0xA9BFA6)
        case .bea: Tint(0x9CCBEE)
        case .mice: Tint(0xFBE3A1)
        case .gus: Tint(0xCFE3C8)
        case .lupe: Tint(0x8FC0BF)
        }
    }
}
