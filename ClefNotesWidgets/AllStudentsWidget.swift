//
//  AllStudentsWidget.swift
//  ClefNotesWidgets
//
//  Home Screen widget listing every student's goal progress and streak. Students who
//  haven't practiced today come first. Tapping a row opens that student.
//

import WidgetKit
import SwiftUI

// MARK: - Timeline

struct AllStudentsEntry: TimelineEntry {
    let date: Date
    let rows: [PracticeSnapshot.Row]
}

struct AllStudentsProvider: TimelineProvider {
    func placeholder(in context: Context) -> AllStudentsEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (AllStudentsEntry) -> Void) {
        let now = Date()
        let rows = PracticeSnapshot.load().rows(at: now)
        completion(context.isPreview && rows.isEmpty ? .sample : AllStudentsEntry(date: now, rows: rows))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AllStudentsEntry>) -> Void) {
        let snapshot = PracticeSnapshot.load()
        let entries = PracticeTimeline.dates(isRunning: snapshot.live != nil).map {
            AllStudentsEntry(date: $0, rows: snapshot.rows(at: $0))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private extension AllStudentsEntry {
    static var sample: AllStudentsEntry {
        func row(_ name: String, minutes: Int, streak: Int) -> PracticeSnapshot.Row {
            .init(
                student: StudentPractice(id: name, name: name, goal: nil, secondsByDay: [:], practicedDays: []),
                progress: PracticeProgress(goal: PracticeGoal(period: .daily, minutes: 20), seconds: minutes * 60,
                                           streak: streak, practicedToday: minutes > 0, isRunning: false)
            )
        }
        return AllStudentsEntry(date: .now, rows: [
            row("Liam", minutes: 0, streak: 3),
            row("Emma", minutes: 14, streak: 5),
            row("Noah", minutes: 20, streak: 8)
        ])
    }
}

// MARK: - Widget

struct AllStudentsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PracticeAppGroup.allStudentsWidgetKind, provider: AllStudentsProvider()) { entry in
            AllStudentsWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("All Students")
        .description("See who still needs to practice today.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct AllStudentsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AllStudentsEntry

    private var isLarge: Bool { family == .systemLarge }
    private var visibleRows: ArraySlice<PracticeSnapshot.Row> { entry.rows.prefix(isLarge ? 6 : 3) }
    private var hiddenCount: Int { entry.rows.count - visibleRows.count }
    private var practicedCount: Int { entry.rows.filter(\.progress.hasPracticedToday).count }

    var body: some View {
        if entry.rows.isEmpty {
            Text("Open ClefNotes to add a student")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        } else {
            VStack(alignment: .leading, spacing: isLarge ? 6 : 4) {
                HStack {
                    Text("\(practicedCount) of \(entry.rows.count) practiced today")
                    Spacer()
                    if hiddenCount > 0 { Text("+\(hiddenCount) more") }
                }
                .font(isLarge ? .subheadline.weight(.semibold) : .caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

                ForEach(visibleRows) { row in
                    Link(destination: PracticeLink.open(studentID: row.id).url) {
                        StudentRow(row: row, isLarge: isLarge)
                    }
                    // Rows grow to fill bigger phones, but don't spread out when there are few.
                    .frame(maxHeight: isLarge ? 52 : 36)
                    .layoutPriority(1)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

private struct StudentRow: View {
    let row: PracticeSnapshot.Row
    let isLarge: Bool

    private var progress: PracticeProgress { row.progress }

    private var timeText: String {
        guard let goal = progress.goal else { return "\(progress.minutes) min" }
        let text = "\(progress.minutes) of \(goal.minutes) min"
        return goal.period == .weekly ? "\(text) this week" : text
    }

    var body: some View {
        HStack(spacing: 10) {
            RowRing(progress: progress)
                .frame(width: isLarge ? 34 : 24, height: isLarge ? 34 : 24)
            if isLarge {
                VStack(alignment: .leading, spacing: 1) {
                    name
                    time
                }
                Spacer(minLength: 8)
            } else {
                name
                Spacer(minLength: 8)
                time
            }
            if progress.isRunning {
                Image(systemName: "timer")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .accessibilityLabel("Practicing now")
            }
            StreakBadge(progress: progress)
        }
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Text(row.student.name)
            .font(isLarge ? .headline : .subheadline.weight(.semibold))
            .lineLimit(1)
    }

    private var time: some View {
        Text(timeText)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

private struct RowRing: View {
    let progress: PracticeProgress

    /// Without a goal, any practice today counts as done.
    private var isDone: Bool { progress.goal == nil ? progress.hasPracticedToday : progress.isGoalMet }
    private var tint: Color { isDone ? .green : .blue }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.2), lineWidth: 4)
            Circle()
                .trim(from: 0, to: isDone ? 1 : progress.fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if isDone {
                Image(systemName: "checkmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(2)
        .accessibilityHidden(true)
    }
}
