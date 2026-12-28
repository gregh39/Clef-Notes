import Foundation
import CoreData
import Combine

/// Turns a student's practice into the life of their building.
///
/// Notes are worked out from the practice history by `NeighborsStory`, never saved in Core Data.
/// What belongs to the person reading is kept apart from the student, like reminders are: when
/// they met the neighbors and which notes they've opened sync between their own devices through
/// the iCloud key-value store. An opened note is also kept on this device word for word, so it
/// doesn't change if that day's practice is edited later.
@MainActor
final class NeighborsManager: ObservableObject {
    static let shared = NeighborsManager()

    /// Shows or hides The Neighbors (the Sessions screen card and the menu link) on this device.
    static let showsCardKey = "neighbors.showsCard"

    struct Building: Equatable {
        /// Days with practice, which decides who has moved in.
        var practicedDays = 0
        var residents = Neighbor.residents(afterDays: 0)
        /// Newest first.
        var letters: [NeighborLetter] = []
        var unopened = Set<String>()

        /// Notes waiting to be opened, oldest first.
        var waiting: [NeighborLetter] { letters.reversed().filter { unopened.contains($0.id) } }
    }

    @Published private var buildings: [String: Building] = [:]

    private let viewContext = PersistenceController.shared.persistentContainer.viewContext
    private let cloud = NSUbiquitousKeyValueStore.default
    private var cancellables = Set<AnyCancellable>()
    private var tasks: [String: Task<Void, Never>] = [:]
    /// Students whose building has been shown, so it's kept up to date.
    private var followed = Set<NSManagedObjectID>()
    private var openedLetters: [String: [NeighborLetter]] = [:]

    /// Anything older counts as opened, which keeps the list synced through iCloud short.
    private static let expiry: TimeInterval = 60 * 24 * 60 * 60

    private init() {
        let center = NotificationCenter.default
        center.publisher(for: .NSManagedObjectContextDidSave, object: viewContext).map { _ in () }
            .merge(with: center.publisher(for: .NSPersistentStoreRemoteChange).map { _ in () },
                   center.publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification).map { _ in () },
                   center.publisher(for: .NSCalendarDayChanged).map { _ in () },
                   SessionTimerManager.shared.$activeSession.dropFirst().map { _ in () })
            .debounce(for: .seconds(0.5), scheduler: RunLoop.main)
            .sink { [weak self] in self?.refreshFollowed() }
            .store(in: &cancellables)
    }

    func building(for student: StudentCD) -> Building? {
        buildings[Self.key(for: student)]
    }

    /// Call when the student's building, or anything about it, appears on screen.
    func follow(_ student: StudentCD) {
        followed.insert(student.objectID)
        refresh(student)
    }

    /// Marks a note as opened and keeps it as it is now.
    func open(_ letter: NeighborLetter, for student: StudentCD) {
        let key = Self.key(for: student)
        guard buildings[key]?.unopened.remove(letter.id) != nil else { return }

        var opened = loadOpened(key)
        opened.removeAll { $0.id == letter.id }
        opened.append(letter)
        openedLetters[key] = opened
        do {
            try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(opened).write(to: Self.file(key), options: .atomic)
        } catch {
            print("Failed to keep a neighbor's note: \(error)")
        }

        // Merged with what other devices have opened, and without what has expired.
        let recent = Set((buildings[key]?.letters ?? []).filter { !Self.isExpired($0) }.map(\.id))
        cloud.set(Array(openedIDs(key).intersection(recent).union([letter.id])), forKey: Keys.opened + key)
    }

    #if DEBUG
    /// Forgets everything this person has seen, as if they'd never met the neighbors. Every note
    /// is written again with the current wording.
    func startOver() {
        for key in cloud.dictionaryRepresentation.keys where key.hasPrefix(Keys.metOn) || key.hasPrefix(Keys.opened) {
            cloud.removeObject(forKey: key)
        }
        try? FileManager.default.removeItem(at: Self.folder)
        openedLetters = [:]
        refreshFollowed()
    }
    #endif

    // MARK: - Working out the building

    private func refreshFollowed() {
        for id in followed {
            guard let student = try? viewContext.existingObject(with: id) as? StudentCD, !student.isDeleted else {
                followed.remove(id)
                continue
            }
            refresh(student)
        }
    }

    private func refresh(_ student: StudentCD) {
        let key = Self.key(for: student)
        let now = Date()
        let story = NeighborsStory(
            days: diary(for: student, today: now),
            seed: key,
            name: String((student.name ?? "").split(separator: " ").first ?? ""),
            instrument: student.instrument.map(Self.inSentence)
        )
        // Today's note waits until the timer stops.
        let isPracticing = SessionTimerManager.shared.activeSession?.student == student
        let metOn = dateTheyMet(key, now)

        // The newest request wins.
        tasks[key]?.cancel()
        tasks[key] = Task {
            let written = await Task.detached(priority: .userInitiated) {
                story.letters(today: now) + [story.welcome(on: metOn)]
            }.value
            guard !Task.isCancelled else { return }
            finish(key, written, days: story.days.count, isPracticing: isPracticing, metOn: metOn, now: now)
        }
    }

    private func finish(_ key: String, _ written: [NeighborLetter], days: Int, isPracticing: Bool, metOn: Date, now: Date) {
        let kept = loadOpened(key)
        let keptIDs = Set(kept.map(\.id))
        let openedIDs = openedIDs(key).union(keptIDs)
        let today = Calendar.current.startOfDay(for: now)
        let fresh = written.filter { letter in
            !keptIDs.contains(letter.id) && !(isPracticing && letter.date == today && letter.id != "welcome")
        }

        var building = Building()
        building.practicedDays = days
        building.residents = Neighbor.residents(afterDays: days)
        // On the same day, the welcome comes first and new arrivals come last.
        building.letters = (kept + fresh).enumerated().sorted { first, second in
            let a = first.element, b = second.element
            if a.date != b.date { return a.date > b.date }
            let ranks = (Self.rank(a), Self.rank(b))
            return ranks.0 != ranks.1 ? ranks.0 > ranks.1 : first.offset > second.offset
        }.map(\.element)
        building.unopened = Set(fresh.filter { letter in
            letter.date >= metOn && !openedIDs.contains(letter.id) && !Self.isExpired(letter)
        }.map(\.id))
        if buildings[key] != building { buildings[key] = building }
    }

    private static func rank(_ letter: NeighborLetter) -> Int {
        letter.id == "welcome" ? 0 : letter.id.hasPrefix("moved-in") ? 2 : 1
    }

    private static func isExpired(_ letter: NeighborLetter) -> Bool {
        letter.date.timeIntervalSinceNow < -expiry
    }

    /// Everything the neighbors could have heard, by day.
    private func diary(for student: StudentCD, today: Date) -> [PracticeDiaryDay] {
        let request = PracticeSessionCD.fetchRequest()
        request.predicate = NSPredicate(format: "student == %@", student)
        request.returnsObjectsAsFaults = false
        request.relationshipKeyPathsForPrefetching = ["plays", "plays.song"]
        let sessions = (try? viewContext.fetch(request)) ?? []

        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: today)
        var days: [Date: PracticeDiaryDay] = [:]
        for session in sessions {
            guard !session.isDeleted, let date = session.day else { continue }
            let start = calendar.startOfDay(for: date)
            let plays = session.playsArray
            let hasRecording = (session.recordings?.count ?? 0) > 0
            // A session made a moment ago isn't practice yet. On earlier days, people who only
            // log that they practiced still count.
            let hasContent = session.totalSeconds > 0 || !plays.isEmpty || hasRecording || (session.notes?.count ?? 0) > 0
            guard start < todayStart || (start == todayStart && hasContent) else { continue }

            var day = days[start] ?? PracticeDiaryDay(date: start)
            day.minutes += Int(session.totalSeconds / 60)
            day.hours.append(calendar.component(.hour, from: date))
            day.hasRecording = day.hasRecording || hasRecording
            for play in plays {
                guard let song = play.song, play.count > 0 else { continue }
                let id = song.objectID.uriRepresentation().absoluteString
                let title = (song.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if let index = day.songs.firstIndex(where: { $0.id == id }) {
                    let earlier = day.songs[index]
                    day.songs[index] = .init(id: id, title: title, count: earlier.count + Int(play.count))
                } else {
                    day.songs.append(.init(id: id, title: title, count: Int(play.count)))
                }
            }
            days[start] = day
        }
        return days.values.sorted { $0.date < $1.date }
    }

    /// "Violin" becomes "violin", but "French Horn" keeps its first capital.
    private static func inSentence(_ instrument: String) -> String {
        instrument.split(separator: " ").map { ["French", "English"].contains($0) ? String($0) : $0.lowercased() }.joined(separator: " ")
    }

    // MARK: - What the reader has seen

    private enum Keys {
        // Followed by the student's key. iCloud allows 64 bytes in all.
        static let metOn = "neighbors.metOn."
        static let opened = "neighbors.opened."
    }

    /// The same on every device. Students without an ID fall back to one that's only stable here.
    private static func key(for student: StudentCD) -> String {
        student.id?.uuidString ?? String(NeighborsStory.hash(student.objectID.uriRepresentation().absoluteString), radix: 16)
    }

    /// The first day this person saw the building. Notes from before then arrive already opened,
    /// so a long history doesn't turn into a hundred unread notes.
    private func dateTheyMet(_ key: String, _ now: Date) -> Date {
        if let date = cloud.object(forKey: Keys.metOn + key) as? Date { return Calendar.current.startOfDay(for: date) }
        cloud.set(now, forKey: Keys.metOn + key)
        return Calendar.current.startOfDay(for: now)
    }

    private func openedIDs(_ key: String) -> Set<String> {
        Set(cloud.array(forKey: Keys.opened + key) as? [String] ?? [])
    }

    private static let folder = URL.applicationSupportDirectory.appending(path: "Neighbors", directoryHint: .isDirectory)

    private static func file(_ key: String) -> URL { folder.appending(path: "\(key).json") }

    private func loadOpened(_ key: String) -> [NeighborLetter] {
        if let letters = openedLetters[key] { return letters }
        let letters = (try? Data(contentsOf: Self.file(key))).flatMap { try? JSONDecoder().decode([NeighborLetter].self, from: $0) } ?? []
        openedLetters[key] = letters
        return letters
    }
}
