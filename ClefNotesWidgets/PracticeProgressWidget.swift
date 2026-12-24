//
//  PracticeProgressWidget.swift
//  ClefNotesWidgets
//
//  Home Screen and Lock Screen widget showing one student's practice goal and streak.
//  Reads the summary the app writes to the App Group (Shared/PracticeSnapshot.swift).
//

import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Configuration

struct StudentEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Student"
    static let defaultQuery = StudentQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct StudentQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [StudentEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [StudentEntity] {
        all()
    }

    private func all() -> [StudentEntity] {
        PracticeSnapshot.load().students.map { StudentEntity(id: $0.id, name: $0.name) }
    }
}

struct SelectStudentIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Practice Progress"
    static let description = IntentDescription("Choose which student to show.")

    /// Empty means the student currently selected in the app.
    @Parameter(title: "Student")
    var student: StudentEntity?
}

// MARK: - Timeline

enum PracticeTimeline {
    /// When the widgets need redrawing: every minute for an hour while a timer runs. Otherwise
    /// nothing changes until midnight, when the day (or week) starts over.
    static func dates(isRunning: Bool, from now: Date = .now) -> [Date] {
        if isRunning {
            return (0...60).map { now.addingTimeInterval(Double($0) * 60) }
        }
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        return [now, midnight]
    }
}

struct PracticeProgressEntry: TimelineEntry {
    let date: Date
    /// Nil when there are no students yet, or the chosen one was deleted.
    let student: StudentPractice?
    let progress: PracticeProgress
}

struct PracticeProgressProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PracticeProgressEntry { .sample }

    func snapshot(for configuration: SelectStudentIntent, in context: Context) async -> PracticeProgressEntry {
        let current = entry(for: configuration, snapshot: .load(), at: .now)
        return context.isPreview && current.student == nil ? .sample : current
    }

    func timeline(for configuration: SelectStudentIntent, in context: Context) async -> Timeline<PracticeProgressEntry> {
        let snapshot = PracticeSnapshot.load()
        let isRunning = entry(for: configuration, snapshot: snapshot, at: .now).progress.isRunning
        let entries = PracticeTimeline.dates(isRunning: isRunning).map {
            entry(for: configuration, snapshot: snapshot, at: $0)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for configuration: SelectStudentIntent, snapshot: PracticeSnapshot, at date: Date) -> PracticeProgressEntry {
        guard let student = snapshot.student(id: configuration.student?.id) else {
            return PracticeProgressEntry(date: date, student: nil, progress: .empty)
        }
        return PracticeProgressEntry(date: date, student: student, progress: snapshot.progress(for: student, at: date))
    }
}

private extension PracticeProgress {
    static let empty = PracticeProgress(goal: nil, seconds: 0, streak: 0, practicedToday: false, isRunning: false)
}

private extension PracticeProgressEntry {
    static let sample = PracticeProgressEntry(
        date: .now,
        student: StudentPractice(id: "sample", name: "Emma", goal: nil, secondsByDay: [:], practicedDays: []),
        progress: PracticeProgress(goal: PracticeGoal(period: .daily, minutes: 20), seconds: 14 * 60,
                                   streak: 5, practicedToday: true, isRunning: false)
    )
}

// MARK: - Widget

struct PracticeProgressWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: PracticeAppGroup.progressWidgetKind,
                               intent: SelectStudentIntent.self,
                               provider: PracticeProgressProvider()) { entry in
            PracticeProgressWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
                .widgetURL(entry.student.map { PracticeLink.open(studentID: $0.id).url })
        }
        .configurationDisplayName("Practice Progress")
        .description("See a student's practice goal and streak.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct PracticeProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PracticeProgressEntry

    private var progress: PracticeProgress { entry.progress }

    var body: some View {
        if let student = entry.student {
            switch family {
            case .accessoryInline: inline
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular(student)
            case .systemMedium: medium(student)
            default: small(student)
            }
        } else if family == .accessoryInline || family == .accessoryCircular {
            Image(systemName: "music.note")
        } else {
            Text("Open ClefNotes to add a student")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Text

    private var timeText: String {
        if let goal = progress.goal { return "\(progress.minutes) of \(goal.minutes) min" }
        return "\(progress.minutes) min"
    }

    private var streakText: String { "\(progress.streak)-day streak" }

    // MARK: Home Screen

    private func small(_ student: StudentPractice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                ProgressRing(progress: progress)
                    .frame(width: 62, height: 62)
                Spacer()
                StreakBadge(progress: progress)
            }
            Spacer(minLength: 0)
            details(student)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func medium(_ student: StudentPractice) -> some View {
        HStack(spacing: 16) {
            ProgressRing(progress: progress)
                .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    details(student)
                    Spacer()
                    StreakBadge(progress: progress)
                }
                Link(destination: PracticeLink.start(studentID: student.id).url) {
                    Label(progress.isRunning ? "Practicing Now" : "Start Practice",
                          systemImage: progress.isRunning ? "timer" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .foregroundStyle(.white)
                        .background(progress.isRunning ? Color.green : Color.blue, in: Capsule())
                }
            }
        }
    }

    private func details(_ student: StudentPractice) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(student.name)
                .font(.headline)
                .lineLimit(1)
            Text("\(timeText) \(progress.periodName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }

    // MARK: Lock Screen

    private var inline: some View {
        Label(progress.goal == nil ? streakText : "\(timeText) \(progress.periodName)", systemImage: "music.note")
    }

    @ViewBuilder
    private var circular: some View {
        if progress.goal != nil {
            Gauge(value: progress.fraction) {
                Image(systemName: "music.note")
            } currentValueLabel: {
                if progress.isGoalMet {
                    Image(systemName: "checkmark")
                } else {
                    Text("\(progress.minutes)")
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .accessibilityLabel("\(timeText) practiced \(progress.periodName)")
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "flame.fill").font(.caption)
                    Text("\(progress.streak)").font(.title3.weight(.semibold))
                }
            }
            .accessibilityElement()
            .accessibilityLabel(streakText)
        }
    }

    private func rectangular(_ student: StudentPractice) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(student.name).font(.headline).lineLimit(1)
                Spacer()
                Image(systemName: "flame.fill")
                Text("\(progress.streak)")
            }
            Text("\(timeText) \(progress.periodName)")
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if progress.goal != nil {
                Gauge(value: progress.fraction) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StreakBadge: View {
    let progress: PracticeProgress

    var body: some View {
        if progress.streak > 0 {
            HStack(spacing: 2) {
                Image(systemName: "flame.fill")
                Text("\(progress.streak)")
            }
            .font(.subheadline.weight(.semibold))
            // Dimmed until today's practice is done.
            .foregroundStyle(progress.practicedToday ? Color.orange : Color.secondary)
            .accessibilityElement()
            .accessibilityLabel("\(progress.streak) day streak")
        }
    }
}

private struct ProgressRing: View {
    let progress: PracticeProgress

    private var tint: Color { progress.isGoalMet ? .green : .blue }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.2), lineWidth: 8)
            if progress.goal != nil {
                Circle()
                    .trim(from: 0, to: progress.fraction)
                    .stroke(tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if progress.isGoalMet {
                Image(systemName: "checkmark").foregroundStyle(.green)
            } else {
                Text("\(progress.minutes)").monospacedDigit()
            }
        }
        .font(.title3.weight(.bold))
        .padding(4)
        .accessibilityHidden(true)
    }
}
