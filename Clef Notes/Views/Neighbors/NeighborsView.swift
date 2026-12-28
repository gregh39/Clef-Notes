import SwiftUI
import CoreData
import TelemetryDeck

/// A student's building at Clef Court, and everyone in it who can hear them practice.
struct NeighborsView: View {
    @ObservedObject var student: StudentCD

    @ObservedObject private var neighbors = NeighborsManager.shared
    @ObservedObject private var timer = SessionTimerManager.shared
    @ObservedObject private var recorder = PracticeSessionManager.shared.recorder
    @StateObject private var player = AudioPlayerManager(audioManager: AudioManager.shared)
    @FetchRequest private var recordings: FetchedResults<AudioRecordingCD>

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var music = Eased(0, duration: 0.6)
    @State private var charmed = Eased(0, duration: 1.4)
    /// Notes being handed over, the current one first.
    @State private var delivery: [NeighborLetter] = []
    @State private var hasDelivered = false
    @State private var visiting: Neighbor?
    @State private var emptyApartment: Neighbor?
    @State private var showingMailbox = false

    init(student: StudentCD) {
        self.student = student
        let request = AudioRecordingCD.fetchRequest()
        request.predicate = NSPredicate(format: "student == %@", student)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \AudioRecordingCD.dateRecorded, ascending: false)]
        request.fetchLimit = 12
        _recordings = FetchRequest(fetchRequest: request)
    }

    private var building: NeighborsManager.Building { neighbors.building(for: student) ?? .init() }

    /// The neighbors react to a running practice timer, or to a recording played for them.
    private var isPlaying: Bool {
        player.isPlaying || (timer.activeSession?.student == student && !timer.isPaused)
    }

    var body: some View {
        GeometryReader { geometry in
            let sceneSize = CGSize(width: geometry.size.width, height: max(1, geometry.size.height - 74))
            scene(sceneSize)
            tapAreas(sceneSize).accessibilityHidden(!delivery.isEmpty)
        }
        // The iPhone Duo keeps its status bar and buttons beside the scene; the sky carries on
        // behind them. The controls and notes below still stay clear.
        .ignoresSafeArea(edges: .horizontal)
        .overlay(alignment: .bottom) { controls.accessibilityHidden(!delivery.isEmpty) }
        .background {
            // The pavement carries on to the bottom of the screen.
            Tint(0xC9C3CF).blended(with: Tint(0x3A3556), Self.night(at: .now)).color.ignoresSafeArea(edges: [.horizontal, .bottom])
        }
        .overlay {
            if let letter = delivery.first {
                NeighborNoteDelivery(note: letter, closeTitle: delivery.count > 1 ? "Next Note" : "Tuck It Away",
                                     mood: mood(at:)) {
                    withAnimation(.easeOut(duration: 0.25)) { _ = delivery.removeFirst() }
                    openFirstDelivered()
                }
                .id(letter.id)
                .transition(.opacity)
            }
        }
        .navigationTitle("The Neighbors")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            neighbors.follow(student)
            TelemetryDeck.signal("neighbors_opened")
        }
        .onDisappear { if player.currentlyPlayingID != nil { player.stop() } }
        .task(id: neighbors.building(for: student) != nil) { await deliverWaitingNotes() }
        .onChange(of: isPlaying, initial: true) { music.move(to: isPlaying ? 1 : 0) }
        // Mr. Pruitt only holds out for so long, and less so the better he knows you.
        .task(id: isPlaying) {
            guard isPlaying else { return charmed.move(to: 0) }
            let days = building.practicedDays
            try? await Task.sleep(for: .seconds(days < 15 ? 6 : days < 50 ? 3 : 1))
            if !Task.isCancelled { charmed.move(to: 1) }
        }
        .sheet(isPresented: $showingMailbox) {
            NeighborsMailbox(student: student)
        }
        .sheet(item: $visiting) { neighbor in
            NeighborProfile(neighbor: neighbor, student: student)
        }
        .alert("Apartment \(emptyApartment?.apartment ?? "") Is Empty",
               isPresented: Binding(get: { emptyApartment != nil }, set: { if !$0 { emptyApartment = nil } }),
               presenting: emptyApartment) { _ in
            Button("OK", role: .cancel) {}
        } message: { neighbor in
            let days = max(1, neighbor.arrival - building.practicedDays)
            Text("Someone new arrives after ^[\(days) more day](inflect: true) of practice.")
        }
    }

    // MARK: The scene

    private func mood(at date: Date) -> NeighborsMood {
        let night = Self.night(at: date)
        if reduceMotion {
            return NeighborsMood(t: 0.5, music: music.target, charmed: charmed.target, night: night)
        }
        return NeighborsMood(t: date.timeIntervalSince(start), music: music.value(at: date),
                             charmed: charmed.value(at: date), night: night)
    }

    /// Follows the clock: day turns to sunset from 5 to 7, and to night by 9.
    static func night(at date: Date) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
        func ramp(_ from: Double, _ to: Double) -> Double { max(0, min(1, (hour - from) / (to - from))) }
        return hour < 12 ? 1 - ramp(5, 7.5) : ramp(17, 19) * 0.5 + ramp(19, 21) * 0.5
    }

    private func scene(_ size: CGSize) -> some View {
        let residents = building.residents
        let silhouette = PlayerSilhouette(student.instrumentType)
        // Still while a sheet covers it. With Reduce Motion it only follows changes of state.
        return TimelineView(.animation(paused: reduceMotion || showingMailbox || visiting != nil)) { timeline in
            let mood = mood(at: timeline.date)
            Canvas { context, _ in
                NeighborsBuilding(mood: mood, residents: residents, player: silhouette).draw(in: context, size: size)
            }
        }
        .frame(height: size.height)
        .clipped()
        .accessibilityHidden(true)
    }

    private func tapAreas(_ size: CGSize) -> some View {
        let placement = NeighborsBuilding.placement(in: size)
        return ForEach(Neighbor.allCases.filter { $0 != .lupe || building.residents.contains(.lupe) }) { neighbor in
            let area = NeighborsBuilding.area(of: neighbor)
            let isHome = building.residents.contains(neighbor)
            Button { knock(on: neighbor) } label: { Color.clear.contentShape(Rectangle()) }
                .frame(width: area.width * placement.scale, height: area.height * placement.scale)
                .position(x: placement.origin.x + area.midX * placement.scale,
                          y: placement.origin.y + area.midY * placement.scale)
                .accessibilityLabel(!isHome ? "Apartment \(neighbor.apartment), empty"
                                    : "\(neighbor.name), apartment \(neighbor.apartment)")
        }
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 10) {
            Button { showingMailbox = true } label: {
                Label(building.unopened.isEmpty ? "Mailbox" : "Mailbox (\(building.unopened.count))", systemImage: "envelope.fill")
                    .frame(maxWidth: .infinity)
            }
            .tint(Tint(0xD63F7C).color)

            if player.currentlyPlayingID != nil {
                Button { player.stop() } label: {
                    Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .tint(Tint(0x4A4580).color)
            } else if !recordings.isEmpty {
                Menu {
                    Section("Play a recording for the neighbors") {
                        ForEach(recordings) { recording in
                            Button {
                                if let data = recording.data { player.play(data: data, id: recording.objectID) }
                            } label: {
                                Text(recording.title ?? "Recording")
                                if let date = recording.dateRecorded { Text(date, format: .dateTime.month().day().year()) }
                            }
                        }
                    }
                } label: {
                    Label("Perform", systemImage: "music.note").frame(maxWidth: .infinity)
                }
                .tint(Tint(0x4A4580).color)
                .disabled(recorder.isRecording)     // playing would interrupt the recording
            }
        }
        .buttonStyle(.borderedProminent)
        .font(.subheadline.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .frame(maxWidth: 480)
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    // MARK: Notes

    /// Hands over what's waiting under the door. After a long absence, only the latest few;
    /// the rest are in the mailbox.
    private func deliverWaitingNotes() async {
        guard !hasDelivered, neighbors.building(for: student) != nil else { return }
        try? await Task.sleep(for: .seconds(0.9))
        guard !Task.isCancelled, delivery.isEmpty else { return }
        hasDelivered = true
        // The introduction always comes first, however long it has been waiting.
        let waiting = building.waiting
        let welcome = waiting.filter { $0.id == "welcome" }
        deliver(welcome + waiting.filter { $0.id != "welcome" }.suffix(3 - welcome.count))
    }

    private func deliver(_ letters: [NeighborLetter]) {
        delivery = letters
        openFirstDelivered()
    }

    /// Only the note on screen counts as opened, so leaving early keeps the others waiting.
    private func openFirstDelivered() {
        if let letter = delivery.first { neighbors.open(letter, for: student) }
    }

    private func knock(on neighbor: Neighbor) {
        guard building.residents.contains(neighbor) else {
            emptyApartment = neighbor
            return
        }
        if let letter = building.waiting.first(where: { $0.author == neighbor }) {
            deliver([letter])
        } else {
            visiting = neighbor
        }
    }
}

extension PlayerSilhouette {
    init(_ instrument: Instrument?) {
        self = switch instrument {
        case .violin, .viola: .violin
        case .cello, .doubleBass: .cello
        case .harp: .harp
        case .flute, .piccolo: .flute
        case .oboe, .englishHorn, .clarinet, .bassClarinet, .bassoon, .contrabassoon, .saxophone: .clarinet
        case .frenchHorn, .trumpet, .trombone, .bassTrombone, .tuba: .brass
        case .piano, .organ, .harpsichord: .piano
        case .acousticGuitar, .electricGuitar, .bassGuitar: .guitar
        case .timpani, .snareDrum, .bassDrum, .cymbals: .drums
        case .xylophone, .marimba, .vibraphone, .glockenspiel: .mallets
        case nil: .singing
        }
    }
}
