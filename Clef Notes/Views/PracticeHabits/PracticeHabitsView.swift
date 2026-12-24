import SwiftUI

/// Practice goal and reminder settings for one student. Changes apply immediately.
struct PracticeHabitsView: View {
    @ObservedObject var student: StudentCD
    @ObservedObject private var habits = PracticeHabitsManager.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            goalSection
            reminderSection
            streakSection
            if hasReminder { deviceSection }
        }
        .navigationTitle("Goal & Reminders")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Goal

    private var goalSection: some View {
        Section {
            Picker("Goal", selection: goalPeriod) {
                Text("None").tag(PracticeGoal.Period?.none)
                Text("Daily").tag(PracticeGoal.Period?.some(.daily))
                Text("Weekly").tag(PracticeGoal.Period?.some(.weekly))
            }
            .pickerStyle(.segmented)
            .disabled(!student.canEdit)

            if let goal = habits.goal(for: student) {
                let isDaily = goal.period == .daily
                Stepper(value: goalMinutes, in: isDaily ? 5...240 : 15...1200, step: 5) {
                    Text("\(goal.minutes) minutes \(isDaily ? "a day" : "a week")")
                        .monospacedDigit()
                }
                .disabled(!student.canEdit)
            }
        } header: {
            Text("Practice Goal for \(student.name ?? "Student")")
        } footer: {
            if student.canEdit {
                Text("Counts the time logged in practice sessions. Everyone \(student.name ?? "this student") is shared with has the same goal.")
            } else {
                Text("Counts the time logged in practice sessions. You can view this student but not change the goal.")
            }
        }
    }

    private var goalPeriod: Binding<PracticeGoal.Period?> {
        Binding {
            habits.goal(for: student)?.period
        } set: { period in
            guard period != habits.goal(for: student)?.period else { return }
            habits.setGoal(period.map { PracticeGoal(period: $0, minutes: $0 == .daily ? 20 : 120) }, for: student)
        }
    }

    private var goalMinutes: Binding<Int> {
        Binding {
            habits.goal(for: student)?.minutes ?? 0
        } set: { minutes in
            guard var goal = habits.goal(for: student) else { return }
            goal.minutes = minutes
            habits.setGoal(goal, for: student)
        }
    }

    // MARK: - Reminders

    private var hasReminder: Bool {
        settings.wrappedValue.isEnabled || settings.wrappedValue.warnsAboutStreak
    }

    private var settings: Binding<ReminderSettings> {
        Binding {
            habits.reminderSettings(for: student)
        } set: {
            habits.setReminderSettings($0, for: student)
        }
    }

    private var reminderSection: some View {
        Section {
            Toggle("Practice Reminders", isOn: settings.isEnabled)

            if settings.wrappedValue.isEnabled {
                WeekdayPicker(selection: settings.weekdays)
                DatePicker("Time", selection: time(\.hour, \.minute), displayedComponents: .hourAndMinute)
                Toggle("Skip If Already Practiced", isOn: settings.skipsPracticedDays)
            }
        } header: {
            Text("Your Reminders")
        } footer: {
            Text("Only you get these. Other people choose their own.")
        }
    }

    private var deviceSection: some View {
        Section {
            Toggle("Remind Me on This \(UIDevice.current.model)", isOn: Binding {
                habits.remindsOnThisDevice
            } set: {
                habits.setRemindsOnThisDevice($0)
            })
            if habits.remindsOnThisDevice, habits.notificationsDenied {
                Button("Turn On Notifications in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
        } footer: {
            if habits.remindsOnThisDevice, habits.notificationsDenied {
                Text("Notifications are turned off for ClefNotes, so reminders can't be shown.")
            } else {
                Text("Applies to all students. Your reminder times sync to your other devices, and each one has its own switch.")
            }
        }
    }

    private var streakSection: some View {
        Section {
            Toggle("Streak Warnings", isOn: settings.warnsAboutStreak)
            if settings.wrappedValue.warnsAboutStreak {
                DatePicker("Time", selection: time(\.streakHour, \.streakMinute), displayedComponents: .hourAndMinute)
            }
        } footer: {
            Text("Sent when a streak of \(ReminderPlanner.minimumStreak) or more days is about to end.")
        }
    }

    private func time(_ hour: WritableKeyPath<ReminderSettings, Int>, _ minute: WritableKeyPath<ReminderSettings, Int>) -> Binding<Date> {
        Binding {
            let current = settings.wrappedValue
            return Calendar.current.date(bySettingHour: current[keyPath: hour], minute: current[keyPath: minute], second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            var updated = settings.wrappedValue
            updated[keyPath: hour] = parts.hour ?? 0
            updated[keyPath: minute] = parts.minute ?? 0
            settings.wrappedValue = updated
        }
    }
}

/// Row of day buttons in the user's week order. At least one day always stays selected.
private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    private var weekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(weekdays, id: \.self) { weekday in
                let isSelected = selection.contains(weekday)
                Button {
                    if !isSelected {
                        selection.insert(weekday)
                    } else if selection.count > 1 {
                        selection.remove(weekday)
                    }
                } label: {
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                        .background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.standaloneWeekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
