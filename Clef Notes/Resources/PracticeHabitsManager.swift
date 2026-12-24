// Clef Notes/Resources/PracticeHabitsManager.swift

import Foundation
import CoreData
import Combine
import UIKit
import UserNotifications
import WidgetKit
import TelemetryDeck

/// Per-student practice goals and reminders, and the summary the widgets show.
///
/// Goals are saved on the student, so everyone the student is shared with has the same one.
/// Reminder choices belong to the person: they sync between their own devices through the iCloud
/// key-value store and must never go in Core Data, where they'd be shared with the student.
/// Whether this device shows reminders at all is stored only on the device. `refresh()` rebuilds everything derived from practice data: the widget
/// snapshot and the pending notifications. It runs whenever sessions or the timer change.
@MainActor
final class PracticeHabitsManager: ObservableObject {
    static let shared = PracticeHabitsManager()

    @Published private(set) var snapshot = PracticeSnapshot()
    @Published private var reminders: [String: ReminderSettings] = [:]
    /// Nil until the user turns on a reminder here or uses the switch, so a new device stays
    /// quiet instead of repeating the reminders of their other devices.
    @Published private var deviceChoice: Bool?
    /// True when the user has turned notifications off for the app in iOS Settings.
    @Published private(set) var notificationsDenied = false

    private let viewContext = PersistenceController.shared.persistentContainer.viewContext
    private let defaults = UserDefaults.standard
    private let cloud = NSUbiquitousKeyValueStore.default
    private var cancellables = Set<AnyCancellable>()
    private var schedulingTask: Task<Void, Never>?
    private var hasSavedSnapshot = false

    private enum Keys {
        /// In the iCloud key-value store, followed by the student's key. One entry per student,
        /// so changes to different students on two devices don't overwrite each other.
        static let cloudReminderPrefix = "reminder."
        static let remindsOnThisDevice = "practiceHabits.remindsOnThisDevice"
        // Where goals and reminders were kept before they synced.
        static let localGoals = "practiceHabits.goals"
        static let localReminders = "practiceHabits.reminders"
        // The single daily reminder used by earlier versions.
        static let legacyEnabled = "practiceRemindersEnabled"
        static let legacyTime = "practiceReminderTime"
        static let legacyNotificationID = "practiceReminder"
        static let didMigrateLegacy = "practiceHabits.didMigrateLegacyReminder"
    }

    private init() {
        deviceChoice = defaults.object(forKey: Keys.remindsOnThisDevice) as? Bool
        loadReminders()
    }

    /// Call once at launch.
    func start() {
        guard cancellables.isEmpty else { return }
        let center = NotificationCenter.default

        // Reminder choices changed on another of the user's devices.
        center.publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.loadReminders()
                self?.refresh()
            }
            .store(in: &cancellables)
        cloud.synchronize()
        loadReminders()
        migrateLocalReminders()

        // Local saves, and changes arriving from iCloud.
        center.publisher(for: .NSManagedObjectContextDidSave, object: viewContext).map { _ in () }
            .merge(with: center.publisher(for: .NSPersistentStoreRemoteChange).map { _ in () })
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] in self?.refresh() }
            .store(in: &cancellables)

        // Not debounced: iOS may suspend the app right after these.
        center.publisher(for: UIApplication.didBecomeActiveNotification)
            .merge(with: center.publisher(for: UIApplication.didEnterBackgroundNotification))
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        let timer = SessionTimerManager.shared
        timer.$activeSession.map { _ in () }
            .merge(with: timer.$isPaused.map { _ in () })
            .dropFirst(2)
            .receive(on: RunLoop.main) // @Published fires before the value is stored
            .sink { [weak self] in self?.refresh() }
            .store(in: &cancellables)
    }

    // MARK: - Settings

    static func key(for student: StudentCD) -> String {
        student.id?.uuidString ?? student.objectID.uriRepresentation().absoluteString
    }

    func goal(for student: StudentCD) -> PracticeGoal? {
        student.practiceGoal
    }

    func setGoal(_ goal: PracticeGoal?, for student: StudentCD) {
        student.practiceGoal = goal
        do { try viewContext.save() } catch { print("Failed to save practice goal: \(error)") }
        refresh()
    }

    func reminderSettings(for student: StudentCD) -> ReminderSettings {
        reminders[Self.key(for: student)] ?? ReminderSettings()
    }

    func setReminderSettings(_ settings: ReminderSettings, for student: StudentCD) {
        let previous = reminderSettings(for: student)
        saveReminder(settings, key: Self.key(for: student))

        let turnedOn = (settings.isEnabled && !previous.isEnabled)
            || (settings.warnsAboutStreak && !previous.warnsAboutStreak)
        if turnedOn {
            TelemetryDeck.signal("practice_reminder_enabled")
            // Turning on a reminder here means they want it here, unless they've said otherwise.
            if deviceChoice == nil { remindsOnThisDevice = true }
            if remindsOnThisDevice { requestPermission() }
        }
        refresh()
    }

    /// Whether this device shows reminders, for all students.
    var remindsOnThisDevice: Bool {
        get { deviceChoice ?? false }
        set {
            deviceChoice = newValue
            defaults.set(newValue, forKey: Keys.remindsOnThisDevice)
        }
    }

    func setRemindsOnThisDevice(_ isOn: Bool) {
        remindsOnThisDevice = isOn
        if isOn { requestPermission() }
        refresh()
    }

    /// Only called when reminders are turned on, so nobody is asked before they want them.
    private func requestPermission() {
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            refresh()
        }
    }

    // MARK: - Progress

    func progress(for student: StudentCD, at date: Date = .now) -> PracticeProgress? {
        snapshot.student(id: Self.key(for: student)).map { snapshot.progress(for: $0, at: date) }
    }

    // MARK: - Refresh

    func refresh() {
        guard PersistenceController.shared.loadError == nil else { return }
        let students = (try? viewContext.fetch(StudentCD.fetchRequest())) ?? []
        migrateLegacyReminder(students: students)
        migrateLocalGoals(students: students)

        let newSnapshot = makeSnapshot(students: students)
        if newSnapshot != snapshot || !hasSavedSnapshot {
            snapshot = newSnapshot
            hasSavedSnapshot = true
            newSnapshot.save()
            WidgetCenter.shared.reloadTimelines(ofKind: PracticeAppGroup.progressWidgetKind)
            WidgetCenter.shared.reloadTimelines(ofKind: PracticeAppGroup.allStudentsWidgetKind)
        }
        scheduleReminders()
    }

    private func makeSnapshot(students: [StudentCD]) -> PracticeSnapshot {
        let request = PracticeSessionCD.fetchRequest()
        request.returnsObjectsAsFaults = false
        let sessions = (try? viewContext.fetch(request)) ?? []
        let sessionsByStudent = Dictionary(grouping: sessions.filter { $0.student != nil }) { $0.student!.objectID }

        let now = Date()
        let oldestKey = PracticeDay.key(for: now.addingTimeInterval(-14 * 24 * 60 * 60))

        let summaries = students.map { student -> StudentPractice in
            var secondsByDay: [String: Int] = [:]
            var practicedDays = Set<String>()
            for session in sessionsByStudent[student.objectID] ?? [] {
                guard let day = session.day else { continue }
                let key = PracticeDay.key(for: day)
                practicedDays.insert(key)
                if key >= oldestKey, session.totalSeconds > 0 {
                    secondsByDay[key, default: 0] += Int(session.totalSeconds)
                }
            }
            return StudentPractice(
                id: Self.key(for: student),
                name: student.name ?? "",
                goal: goal(for: student),
                secondsByDay: secondsByDay,
                practicedDays: practicedDays.sorted()
            )
        }

        return PracticeSnapshot(
            students: summaries.sorted { ($0.name, $0.id) < ($1.name, $1.id) },
            selectedStudentID: defaults.string(forKey: "selectedStudentID"),
            live: livePractice()
        )
    }

    private func livePractice() -> LivePractice? {
        let timer = SessionTimerManager.shared
        guard !timer.isPaused, let session = timer.activeSession, !session.isDeleted,
              let student = session.student, let day = session.day else { return nil }
        // Part of the elapsed time may already be saved on the session. The anchor covers the
        // rest; whole seconds keep it identical between refreshes.
        let unsaved = timer.elapsed() - TimeInterval(session.totalSeconds)
        let anchor = Date().timeIntervalSinceReferenceDate - unsaved
        return LivePractice(
            studentID: Self.key(for: student),
            dayKey: PracticeDay.key(for: day),
            anchor: Date(timeIntervalSinceReferenceDate: anchor.rounded())
        )
    }

    // MARK: - Notifications

    private func scheduleReminders() {
        let students = !remindsOnThisDevice ? [] : snapshot.students.compactMap { student -> ReminderPlanner.Student? in
            guard let settings = reminders[student.id] else { return nil }
            return .init(name: student.name, settings: settings, practicedDays: Set(student.practicedDays))
        }
        let plan = ReminderPlanner.plan(for: students, now: .now)

        // One at a time, so an older plan can't overwrite a newer one.
        let previous = schedulingTask
        schedulingTask = Task {
            await previous?.value
            await apply(plan)
        }
    }

    private func apply(_ plan: [ReminderPlanner.Reminder]) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        notificationsDenied = status == .denied

        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        for reminder in plan {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.date, repeats: reminder.repeats)
            do {
                try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            } catch {
                print("Failed to schedule practice reminder: \(error)")
            }
        }
    }

    /// Moves the old app-wide daily reminder to the selected student. Waits until a student
    /// exists (iCloud may still be downloading); the old reminder keeps working until then.
    private func migrateLegacyReminder(students: [StudentCD]) {
        guard !defaults.bool(forKey: Keys.didMigrateLegacy) else { return }
        if defaults.bool(forKey: Keys.legacyEnabled) {
            let selectedID = defaults.string(forKey: "selectedStudentID")
            guard let student = students.first(where: { $0.id?.uuidString == selectedID }) ?? students.first else { return }

            var settings = reminderSettings(for: student)
            settings.isEnabled = true
            if let time = defaults.object(forKey: Keys.legacyTime) as? TimeInterval {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: Date(timeIntervalSinceReferenceDate: time))
                settings.hour = parts.hour ?? settings.hour
                settings.minute = parts.minute ?? settings.minute
            }
            saveReminder(settings, key: Self.key(for: student))
            if deviceChoice == nil { remindsOnThisDevice = true }
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Keys.legacyNotificationID])
        defaults.removeObject(forKey: Keys.legacyEnabled)
        defaults.removeObject(forKey: Keys.legacyTime)
        defaults.set(true, forKey: Keys.didMigrateLegacy)
    }

    /// Moves goals saved only on this device onto their students. A goal already chosen by
    /// someone the student is shared with wins.
    private func migrateLocalGoals(students: [StudentCD]) {
        guard defaults.data(forKey: Keys.localGoals) != nil,
              // This saves the context, so wait if a sheet has something unfinished in it.
              !viewContext.hasChanges else { return }
        var goals = decode([String: PracticeGoal].self, key: Keys.localGoals) ?? [:]
        for student in students {
            guard let goal = goals[Self.key(for: student)] else { continue }
            if !student.hasChosenPracticeGoal {
                guard student.canEdit else { continue }
                student.practiceGoal = goal
            }
            goals[Self.key(for: student)] = nil
        }
        do {
            if viewContext.hasChanges { try viewContext.save() }
        } catch {
            print("Failed to move practice goals: \(error)")
            return
        }
        // Students that aren't here may still be downloading from iCloud.
        defaults.set(goals.isEmpty ? nil : try? JSONEncoder().encode(goals), forKey: Keys.localGoals)
    }

    /// Moves reminders saved only on this device to the user's iCloud. They were set here, so
    /// this device keeps showing them.
    private func migrateLocalReminders() {
        guard let local = decode([String: ReminderSettings].self, key: Keys.localReminders) else { return }
        for (key, settings) in local where reminders[key] == nil {
            saveReminder(settings, key: key)
        }
        if deviceChoice == nil, local.values.contains(where: { $0.isEnabled || $0.warnsAboutStreak }) {
            remindsOnThisDevice = true
        }
        defaults.removeObject(forKey: Keys.localReminders)
    }

    // MARK: - Storage

    private func loadReminders() {
        var loaded: [String: ReminderSettings] = [:]
        for (key, value) in cloud.dictionaryRepresentation where key.hasPrefix(Keys.cloudReminderPrefix) {
            guard let data = value as? Data,
                  let settings = try? JSONDecoder().decode(ReminderSettings.self, from: data) else { continue }
            loaded[String(key.dropFirst(Keys.cloudReminderPrefix.count))] = settings
        }
        if loaded != reminders { reminders = loaded }
    }

    private func saveReminder(_ settings: ReminderSettings, key: String) {
        reminders[key] = settings
        guard let data = try? JSONEncoder().encode(settings) else { return }
        cloud.set(data, forKey: Keys.cloudReminderPrefix + key)
    }

    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
