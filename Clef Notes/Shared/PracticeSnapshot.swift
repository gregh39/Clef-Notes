// Clef Notes/Shared/PracticeSnapshot.swift
//
// Compiled into BOTH the app and the ClefNotesWidgetsExtension target (via a membership
// exception in the project). The app writes a small summary of each student's practice into
// the App Group; the widgets read it. The widgets never open the Core Data store.

import Foundation

nonisolated enum PracticeAppGroup {
    static let identifier = "group.com.clefnotesapp.Clef-Notes"
    static let progressWidgetKind = "PracticeProgressWidget"
    static let allStudentsWidgetKind = "AllStudentsWidget"
}

// MARK: - Goal

/// A practice-time target for one student.
nonisolated struct PracticeGoal: Codable, Hashable, Sendable {
    nonisolated enum Period: String, Codable, Sendable {
        case daily, weekly

        /// What a new goal starts at.
        var defaultMinutes: Int { self == .daily ? 20 : 120 }
        var minutesRange: ClosedRange<Int> { self == .daily ? 5...240 : 15...1200 }
    }

    var period: Period
    var minutes: Int

    var seconds: Int { minutes * 60 }
}

// MARK: - Calendar days

nonisolated enum PracticeDay {
    /// A stable "yyyy-MM-dd" key for the calendar day containing `date`.
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Consecutive practiced days ending today, or yesterday if today has no practice yet.
    static func currentStreak(practicedDays: Set<String>, asOf date: Date, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: date)
        if !practicedDays.contains(key(for: day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while practicedDays.contains(key(for: day, calendar: calendar)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}

// MARK: - Snapshot

nonisolated struct StudentPractice: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var goal: PracticeGoal?
    /// Saved practice time for recent days (enough to cover any week), keyed by `PracticeDay.key`.
    var secondsByDay: [String: Int]
    /// Every day with at least one session, sorted.
    var practicedDays: [String]
}

/// A running session timer. Its unsaved time is "now minus `anchor`".
nonisolated struct LivePractice: Codable, Hashable, Sendable {
    var studentID: String
    var dayKey: String
    var anchor: Date
}

nonisolated struct PracticeProgress: Hashable, Sendable {
    var goal: PracticeGoal?
    /// Time in the goal's period (today when there is no goal).
    var seconds: Int
    var streak: Int
    var practicedToday: Bool
    var isRunning: Bool

    var minutes: Int { seconds / 60 }

    /// A running timer counts, even if its session is dated another day.
    var hasPracticedToday: Bool { practicedToday || isRunning }

    var fraction: Double {
        guard let goal, goal.seconds > 0 else { return 0 }
        return min(1, Double(seconds) / Double(goal.seconds))
    }

    var isGoalMet: Bool {
        guard let goal else { return false }
        return seconds >= goal.seconds
    }

    var periodName: String { goal?.period == .weekly ? "this week" : "today" }
}

nonisolated struct PracticeSnapshot: Codable, Hashable, Sendable {
    var students: [StudentPractice] = []
    /// The student selected in the app; used by widgets that haven't been configured.
    var selectedStudentID: String?
    var live: LivePractice?

    func student(id: String?) -> StudentPractice? {
        if let id { return students.first { $0.id == id } }
        return students.first { $0.id == selectedStudentID } ?? students.first
    }

    func progress(for student: StudentPractice, at date: Date, calendar: Calendar = .current) -> PracticeProgress {
        var secondsByDay = student.secondsByDay
        let isRunning = live?.studentID == student.id
        if isRunning, let live {
            secondsByDay[live.dayKey, default: 0] += max(0, Int(date.timeIntervalSince(live.anchor)))
        }

        let todayKey = PracticeDay.key(for: date, calendar: calendar)
        let seconds: Int
        if student.goal?.period == .weekly, let week = calendar.dateInterval(of: .weekOfYear, for: date) {
            seconds = (0..<7).reduce(0) { total, offset in
                guard let day = calendar.date(byAdding: .day, value: offset, to: week.start) else { return total }
                return total + (secondsByDay[PracticeDay.key(for: day, calendar: calendar)] ?? 0)
            }
        } else {
            seconds = secondsByDay[todayKey] ?? 0
        }

        let days = Set(student.practicedDays)
        return PracticeProgress(
            goal: student.goal,
            seconds: seconds,
            streak: PracticeDay.currentStreak(practicedDays: days, asOf: date, calendar: calendar),
            practicedToday: days.contains(todayKey),
            isRunning: isRunning
        )
    }

    // MARK: All students

    nonisolated struct Row: Hashable, Identifiable, Sendable {
        var student: StudentPractice
        var progress: PracticeProgress

        var id: String { student.id }
    }

    /// Every student, with those who haven't practiced today first, then anyone
    /// practicing now, then those who are done. Each group is by name.
    func rows(at date: Date, calendar: Calendar = .current) -> [Row] {
        let rows = students.map { Row(student: $0, progress: progress(for: $0, at: date, calendar: calendar)) }
        return rows.filter { !$0.progress.hasPracticedToday }
            + rows.filter(\.progress.isRunning)
            + rows.filter { $0.progress.practicedToday && !$0.progress.isRunning }
    }

    // MARK: App Group storage

    private static let storageKey = "practiceSnapshot"

    static func load() -> PracticeSnapshot {
        guard let data = UserDefaults(suiteName: PracticeAppGroup.identifier)?.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(PracticeSnapshot.self, from: data) else {
            return PracticeSnapshot()
        }
        return snapshot
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: PracticeAppGroup.identifier)?.set(data, forKey: Self.storageKey)
    }
}

// MARK: - Links from widgets into the app

nonisolated enum PracticeLink: Equatable {
    /// Show the student.
    case open(studentID: String)
    /// Start a timed session for the student, or show the one already running.
    case start(studentID: String)

    static let scheme = "clefnotes"

    var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .open(let id):
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "student", value: id)]
        case .start(let id):
            components.host = "start"
            components.queryItems = [URLQueryItem(name: "student", value: id)]
        }
        return components.url!
    }

    init?(url: URL) {
        guard url.scheme == Self.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let id = components.queryItems?.first(where: { $0.name == "student" })?.value else { return nil }
        switch components.host {
        case "open": self = .open(studentID: id)
        case "start": self = .start(studentID: id)
        default: return nil
        }
    }
}
