// Clef Notes/Resources/ReminderPlanner.swift

import Foundation

/// One person's reminder choices for one student. Synced between that person's devices, which
/// may run different app versions: make any new property optional so older data still decodes.
nonisolated struct ReminderSettings: Codable, Hashable, Sendable {
    var isEnabled = false
    var hour = 19
    var minute = 0
    /// Calendar weekdays (1 = Sunday … 7 = Saturday).
    var weekdays: Set<Int> = Set(1...7)
    var skipsPracticedDays = true

    var warnsAboutStreak = false
    var streakHour = 20
    var streakMinute = 0
}

/// Decides which local notifications should be pending. Pure, so it can be checked without
/// the notification center.
///
/// Notifications can't check anything when they fire, so "skip if already practiced" works by
/// re-planning whenever practice data changes. Normal days use weekly repeating triggers, so
/// reminders keep coming even if the app isn't opened for a long time. Only today's weekday
/// switches to one-off dates, while someone has already practiced.
nonisolated enum ReminderPlanner {
    struct Student: Sendable {
        var name: String
        var settings: ReminderSettings
        var practicedDays: Set<String>
    }

    struct Reminder: Hashable, Sendable {
        var id: String
        var title: String
        var body: String
        var date: DateComponents
        var repeats: Bool
    }

    static let idPrefix = "practiceReminder."
    /// iOS keeps at most 64 pending notifications per app; leave room for others.
    static let maximumCount = 60
    static let minimumStreak = 2

    static func plan(for students: [Student], now: Date, calendar: Calendar = .current) -> [Reminder] {
        // Streak warnings go first so they survive the limit: they can't be sent later.
        let all = streakWarnings(for: students, now: now, calendar: calendar)
            + practiceReminders(for: students, now: now, calendar: calendar)
        return Array(all.prefix(maximumCount))
    }

    // MARK: Practice reminders

    private struct Slot: Hashable {
        var weekday: Int
        var hour: Int
        var minute: Int
    }

    private static func practiceReminders(for students: [Student], now: Date, calendar: Calendar) -> [Reminder] {
        // Students due at the same time share one notification.
        var slots: [Slot: [Student]] = [:]
        for student in students where student.settings.isEnabled {
            for weekday in student.settings.weekdays {
                slots[Slot(weekday: weekday, hour: student.settings.hour, minute: student.settings.minute), default: []]
                    .append(student)
            }
        }

        let todayWeekday = calendar.component(.weekday, from: now)
        let todayKey = PracticeDay.key(for: now, calendar: calendar)
        let ordered = slots.keys.sorted {
            let a = ($0.weekday - todayWeekday + 7) % 7, b = ($1.weekday - todayWeekday + 7) % 7
            return (a, $0.hour, $0.minute) < (b, $1.hour, $1.minute)
        }

        return ordered.flatMap { slot -> [Reminder] in
            let everyone = slots[slot] ?? []
            let id = "\(idPrefix)\(slot.weekday)-\(slot.hour)-\(slot.minute)"

            let due = everyone.filter { !($0.settings.skipsPracticedDays && $0.practicedDays.contains(todayKey)) }
            if slot.weekday != todayWeekday || due.count == everyone.count {
                let date = DateComponents(hour: slot.hour, minute: slot.minute, weekday: slot.weekday)
                return [reminder(id: id, students: everyone, date: date, repeats: true)]
            }

            var reminders: [Reminder] = []
            for week in 0...3 {
                let recipients = week == 0 ? due : everyone
                guard !recipients.isEmpty,
                      let day = calendar.date(byAdding: .day, value: week * 7, to: now),
                      let date = calendar.date(bySettingHour: slot.hour, minute: slot.minute, second: 0, of: day),
                      date > now else { continue }
                reminders.append(reminder(id: "\(id)-w\(week)", students: recipients,
                                          date: oneOff(date, calendar: calendar), repeats: false))
            }
            return reminders
        }
    }

    private static func reminder(id: String, students: [Student], date: DateComponents, repeats: Bool) -> Reminder {
        let names = students.map(\.name).filter { !$0.isEmpty }.sorted()
        let body = names.isEmpty
            ? "Time for today's practice."
            : "Time for \(names.formatted(.list(type: .and))) to practice."
        return Reminder(id: id, title: "Practice Reminder", body: body, date: date, repeats: repeats)
    }

    // MARK: Streak warnings

    /// A streak can only be at risk on the first day without practice, so at most one warning
    /// per student is ever pending: tonight's, or tomorrow's if today is already done.
    private static func streakWarnings(for students: [Student], now: Date, calendar: Calendar) -> [Reminder] {
        let todayKey = PracticeDay.key(for: now, calendar: calendar)
        return students.enumerated().compactMap { index, student -> Reminder? in
            guard student.settings.warnsAboutStreak else { return nil }
            let streak = PracticeDay.currentStreak(practicedDays: student.practicedDays, asOf: now, calendar: calendar)
            guard streak >= minimumStreak,
                  let day = calendar.date(byAdding: .day, value: student.practicedDays.contains(todayKey) ? 1 : 0, to: now),
                  let date = calendar.date(bySettingHour: student.settings.streakHour,
                                           minute: student.settings.streakMinute, second: 0, of: day),
                  date > now else { return nil }
            let owner = student.name.isEmpty ? "The" : "\(student.name)'s"
            return Reminder(
                id: "\(idPrefix)streak-\(index)",
                title: "Streak at Risk",
                body: "\(owner) \(streak)-day streak ends tonight. A short practice keeps it going.",
                date: oneOff(date, calendar: calendar),
                repeats: false
            )
        }
    }

    private static func oneOff(_ date: Date, calendar: Calendar) -> DateComponents {
        calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }
}
