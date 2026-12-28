import CoreData
import StoreKit
import UIKit

/// Decides when to show Apple's rating prompt: rarely, and only after a good practice by
/// someone who has used the app for a while.
@MainActor
enum ReviewRequester {
    /// When there has been enough use to ask, and long enough since the last time.
    nonisolated struct Policy {
        var minimumDaysOwned = 14
        var minimumPracticeDays = 5
        var daysBetweenRequests = 180

        /// `practicedDays` are `PracticeDay` keys. Only days since `firstOpened` count, because a
        /// student shared with a new user brings along practice from before they had the app.
        func allowsRequest(firstOpened: Date, lastAsked: Date?, practicedDays: Set<String>,
                           now: Date, calendar: Calendar = .current) -> Bool {
            func days(since date: Date) -> Int {
                calendar.dateComponents([.day], from: date, to: now).day ?? 0
            }
            guard days(since: firstOpened) >= minimumDaysOwned else { return false }
            if let lastAsked, days(since: lastAsked) < daysBetweenRequests { return false }
            let firstDay = PracticeDay.key(for: firstOpened, calendar: calendar)
            return practicedDays.count { $0 >= firstDay } >= minimumPracticeDays
        }
    }

    private static let firstOpenedKey = "review.firstOpened"
    /// In the iCloud key-value store, so someone with an iPhone and an iPad isn't asked on both,
    /// and on this device, in case iCloud isn't available.
    private static let lastAskedKey = "review.lastAsked"
    private static var lastAsked: Date? {
        get {
            [UserDefaults.standard.object(forKey: lastAskedKey),
             NSUbiquitousKeyValueStore.default.object(forKey: lastAskedKey)]
                .compactMap { $0 as? Date }.max()
        }
        set {
            UserDefaults.standard.set(newValue, forKey: lastAskedKey)
            NSUbiquitousKeyValueStore.default.set(newValue, forKey: lastAskedKey)
        }
    }

    /// A session shorter than this isn't a moment to celebrate.
    private static let minimumSessionSeconds: Int64 = 5 * 60

    private static var pending: Task<Void, Never>?

    /// Call at launch. People updating from a version without this start counting now.
    static func start() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: firstOpenedKey) == nil {
            defaults.set(Date.now, forKey: firstOpenedKey)
        }
    }

    /// Call when someone leaves a session's screen or closes the practice bar.
    static func practiceMayHaveEnded(_ session: PracticeSessionCD) {
        pending?.cancel()
        pending = Task {
            // Lets the screen settle, and shows whether they went on to something else.
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            requestIfAppropriate(after: session)
        }
    }

    private static func requestIfAppropriate(after session: PracticeSessionCD) {
        guard !session.isDeleted, session.managedObjectContext != nil,
              let student = session.student,
              let day = session.day, Calendar.current.isDateInToday(day),
              session.totalSeconds >= minimumSessionSeconds,
              PracticeSessionManager.shared.isIdle,
              let firstOpened = UserDefaults.standard.object(forKey: firstOpenedKey) as? Date else { return }

        let habits = PracticeHabitsManager.shared
        habits.refresh()
        // With a goal, wait until it's met.
        if let progress = habits.progress(for: student), progress.goal != nil, !progress.isGoalMet { return }

        guard Policy().allowsRequest(
            firstOpened: firstOpened,
            lastAsked: lastAsked,
            practicedDays: Set(habits.snapshot.students.flatMap(\.practicedDays)),
            now: .now
        ) else { return }

        // Never over a sheet, such as a neighbor's note.
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let root = scene.keyWindow?.rootViewController,
              root.presentedViewController == nil else { return }

        lastAsked = .now
        AppStore.requestReview(in: scene)
    }
}
