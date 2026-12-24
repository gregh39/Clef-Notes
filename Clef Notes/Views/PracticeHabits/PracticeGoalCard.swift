import SwiftUI

/// Goal progress and streak for one student. Tapping it opens the goal and reminder settings.
struct PracticeGoalCard: View {
    @ObservedObject var student: StudentCD
    @ObservedObject private var habits = PracticeHabitsManager.shared
    @State private var showingSettings = false

    var body: some View {
        Button { showingSettings = true } label: {
            // Redraws on its own so the ring moves while the timer is running.
            TimelineView(.periodic(from: .now, by: 10)) { context in
                content(habits.progress(for: student, at: context.date))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens goal and reminder settings")
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                PracticeHabitsView(student: student)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
        }
    }

    @ViewBuilder
    private func content(_ progress: PracticeProgress?) -> some View {
        if let progress, let goal = progress.goal {
            HStack(spacing: 16) {
                GoalRing(progress: progress)
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.period == .daily ? "Today's Goal" : "This Week's Goal")
                        .font(.headline)
                    Text("\(progress.minutes) of \(goal.minutes) min")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                if progress.streak > 0 {
                    // Not a Label: lists add a wide gap after a label's icon.
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                        Text("\(progress.streak)")
                    }
                    .font(.headline)
                    .foregroundStyle(.orange)
                    .accessibilityElement()
                    .accessibilityLabel("\(progress.streak) day streak")
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack {
                Label("Set a Practice Goal", systemImage: "target")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

private struct GoalRing: View {
    let progress: PracticeProgress

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress.fraction)
                .stroke(progress.isGoalMet ? AnyShapeStyle(.green) : AnyShapeStyle(.tint),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if progress.isGoalMet {
                Image(systemName: "checkmark")
                    .font(.headline)
                    .foregroundStyle(.green)
            } else {
                Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(3.5)
    }
}
