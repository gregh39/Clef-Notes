import SwiftUI
import CoreData

/// The first-launch flow: what the app does, a first student, their goal, and The Neighbors.
///
/// Every answer stays in this view until the last screen, so going back changes an answer
/// instead of saving a second student.
struct OnboardingView: View {
    /// Shows every screen but saves nothing. For the Debug section of Settings.
    var isPreview = false
    /// Called at the end with the new student, or nil if no student was added.
    let onFinish: (StudentCD?) -> Void

    private enum Step: Hashable {
        case student, goal, neighbors
    }

    @Environment(\.managedObjectContext) private var viewContext
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \StudentCD.name, ascending: true)])
    private var existingStudents: FetchedResults<StudentCD>

    @State private var path: [Step] = []
    @State private var draft = StudentDraft()
    /// False if the student screen was skipped.
    @State private var addsStudent = false
    @State private var goalPeriod = PracticeGoal.Period.daily
    @State private var goalMinutes = PracticeGoal.Period.daily.defaultMinutes
    @State private var setsGoal = false
    @State private var saveFailed = false

    var body: some View {
        NavigationStack(path: $path) {
            WelcomePage { path.append(.student) }
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .student: studentPage
                    case .goal: goalPage
                    case .neighbors: neighborsPage
                    }
                }
        }
        .alert("Couldn't Save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Something went wrong while saving. Please try again.")
        }
    }

    // MARK: - Student

    /// Students can already be here from iCloud, or arrive while this screen is showing.
    /// Something already typed is never replaced.
    private var hasExistingStudents: Bool {
        !isPreview && !existingStudents.isEmpty && draft.trimmedName.isEmpty
    }

    @ViewBuilder
    private var studentPage: some View {
        if hasExistingStudents {
            OnboardingPage(
                icon: "person.crop.circle.badge.checkmark",
                title: "Your Students Are Here",
                message: "\(existingStudents.compactMap(\.name).formatted()) came from iCloud. You can add more students from the menu.",
                primaryTitle: "Continue",
                primaryAction: skipStudent
            ) { EmptyView() }
        } else {
            OnboardingPage(
                icon: "person.badge.plus",
                title: "Add a Student",
                message: "Whoever's practicing: your child, your student, or you.",
                primaryTitle: "Continue",
                isPrimaryDisabled: !draft.isComplete,
                primaryAction: {
                    addsStudent = true
                    path.append(.goal)
                },
                secondaryTitle: "Skip for Now",
                secondaryAction: skipStudent
            ) {
                StudentFields(draft: $draft)
                OnboardingFootnote("Already use ClefNotes on another device? Skip this, and your students will arrive from iCloud.")
            }
        }
    }

    private func skipStudent() {
        addsStudent = false
        path.append(.neighbors)
    }

    // MARK: - Goal

    private var goalPage: some View {
        OnboardingPage(
            icon: "target",
            title: "Set a Practice Goal",
            message: "A small goal helps practice become a habit. \(draft.trimmedName) can work toward one every day or every week.",
            primaryTitle: "Set Goal",
            primaryAction: {
                setsGoal = true
                path.append(.neighbors)
            },
            secondaryTitle: "No Goal for Now",
            secondaryAction: {
                setsGoal = false
                path.append(.neighbors)
            }
        ) {
            OnboardingCard {
                Picker("Goal", selection: $goalPeriod) {
                    Text("Daily").tag(PracticeGoal.Period.daily)
                    Text("Weekly").tag(PracticeGoal.Period.weekly)
                }
                .pickerStyle(.segmented)
                .onChange(of: goalPeriod) { goalMinutes = goalPeriod.defaultMinutes }

                Stepper(value: $goalMinutes, in: goalPeriod.minutesRange, step: 5) {
                    Text("\(goalMinutes) minutes \(goalPeriod == .daily ? "a day" : "a week")")
                        .monospacedDigit()
                }
            }
            OnboardingFootnote("You can change the goal or add reminders any time from the menu.")
        }
    }

    // MARK: - The Neighbors

    private var neighborsPage: some View {
        OnboardingPage(
            title: "Meet the Neighbors",
            message: "Every student gets a building full of music lovers who dance along to practice and leave friendly notes. More move in as practice days add up.",
            primaryTitle: "Show The Neighbors",
            primaryAction: { finish(showsNeighbors: true) },
            secondaryTitle: "No Thanks",
            secondaryAction: { finish(showsNeighbors: false) }
        ) {
            NeighborsPreview(instrument: addsStudent ? draft.instrument : .violin)
            OnboardingFootnote("You can change this any time in Settings.")
        }
    }

    // MARK: - Finishing

    private func finish(showsNeighbors: Bool) {
        guard !isPreview else { return onFinish(nil) }

        var student: StudentCD?
        if addsStudent {
            let newStudent = StudentCD(context: viewContext)
            newStudent.id = UUID()
            newStudent.name = draft.trimmedName
            newStudent.instrumentType = draft.instrument
            newStudent.suzukiStudent = NSNumber(value: draft.isSuzuki)
            newStudent.suzukiBook = draft.isSuzuki ? draft.suzukiBook : nil
            if setsGoal {
                newStudent.practiceGoal = PracticeGoal(period: goalPeriod, minutes: goalMinutes)
            }
            do {
                try viewContext.save()
            } catch {
                print("Failed to save the first student: \(error)")
                viewContext.delete(newStudent)
                saveFailed = true
                return
            }
            student = newStudent
        }
        UserDefaults.standard.set(showsNeighbors, forKey: NeighborsManager.showsCardKey)
        onFinish(student)
    }
}

// MARK: - Student details

private struct StudentDraft {
    var name = ""
    var instrument: Instrument?
    var isSuzuki = false
    var suzukiBook: SuzukiBook?

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isComplete: Bool { !trimmedName.isEmpty && instrument != nil }
}

private struct StudentFields: View {
    @Binding var draft: StudentDraft

    var body: some View {
        OnboardingCard {
            TextField("Name", text: $draft.name)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
            Divider()
            MenuRow(title: "Instrument", value: draft.instrument?.rawValue) {
                ForEach(instrumentSections) { section in
                    Section(section.name) {
                        ForEach(section.instruments) { instrument in
                            Toggle(instrument.rawValue, isOn: Binding {
                                draft.instrument == instrument
                            } set: { _ in
                                draft.instrument = instrument
                            })
                        }
                    }
                }
            }
            Divider()
            Toggle("Suzuki Student", isOn: $draft.isSuzuki)
            if draft.isSuzuki {
                Divider()
                MenuRow(title: "Suzuki Book", value: draft.suzukiBook?.rawValue) {
                    ForEach(SuzukiBook.allCases) { book in
                        Toggle(book.rawValue, isOn: Binding {
                            draft.suzukiBook == book
                        } set: { isOn in
                            draft.suzukiBook = isOn ? book : nil
                        })
                    }
                }
            }
        }
    }
}

/// A label and a menu of toggles, which show as checkmarks. A menu-style `Picker` cuts off a
/// long name at the largest text sizes, and iOS 17 leaves out the sections of a `Picker` in a `Menu`.
private struct MenuRow<Options: View>: View {
    let title: String
    let value: String?
    @ViewBuilder let options: Options
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        layout {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)   // the menu says it
            Menu {
                options
            } label: {
                HStack(spacing: 6) {
                    Text(value ?? "Choose").multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(title)
            .accessibilityValue(value ?? "Not chosen")
        }
    }
}

// MARK: - Pages

/// Everything the app does, on one screen.
private struct WelcomePage: View {
    let onContinue: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Welcome to ClefNotes",
            message: "Everything for music practice, in one place.",
            primaryTitle: "Continue",
            primaryAction: onContinue
        ) {
            VStack(alignment: .leading, spacing: 22) {
                FeatureLine(icon: "timer", title: "Track Practice",
                            detail: "Time each session and log songs, plays and notes.")
                FeatureLine(icon: "metronome", title: "Practice Tools",
                            detail: "Use a metronome, tuner, recorder and music games.")
                FeatureLine(icon: "music.note.list", title: "Organize Your Music",
                            detail: "Keep songs, recordings, videos and sheet music together.")
                FeatureLine(icon: "chart.bar.fill", title: "See Progress",
                            detail: "Build streaks, reach goals and earn awards.")
                FeatureLine(icon: "person.2.fill", title: "Share With Others",
                            detail: "Let a teacher or family member follow along.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        }
    }
}

struct FeatureLine: View {
    let icon: String
    let title: String
    let detail: String
    @ScaledMetric(relativeTo: .title2) private var iconWidth = 38.0

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Clef Court with everyone home and dancing.
struct NeighborsPreview: View {
    let instrument: Instrument?
    /// How much of the page the picture fills.
    var pageFraction = 0.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0.5 : timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                NeighborsBuilding(mood: NeighborsMood(t: t, music: 1, charmed: 1),
                                  player: PlayerSilhouette(instrument))
                    .draw(in: context, size: size)
            }
        }
        // Leaves room for the text on small screens.
        .containerRelativeFrame(.vertical) { height, _ in min(340, max(200, height * pageFraction)) }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityHidden(true)
    }
}

// MARK: - Layout

/// One screen: a heading and content that scroll if they don't fit, above buttons that
/// always stay in reach.
struct OnboardingPage<Content: View>: View {
    var icon: String?
    let title: String
    let message: String
    let primaryTitle: String
    var isPrimaryDisabled = false
    let primaryAction: () -> Void
    var secondaryTitle: String?
    var secondaryAction: () -> Void = {}
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: 20) {
                        heading
                        content
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
            }
            buttons
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heading: some View {
        VStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 60))
                    .foregroundStyle(.tint)
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        // Takes the height it needs, so a long title wraps instead of being cut off.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    private var buttons: some View {
        VStack(spacing: 0) {
            SaveButtonView(title: primaryTitle, action: primaryAction, isDisabled: isPrimaryDisabled)
            if let secondaryTitle {
                Button(secondaryTitle, action: secondaryAction)
                    .padding(.bottom, 12)
            }
        }
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
    }
}

private struct OnboardingCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct OnboardingFootnote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}
