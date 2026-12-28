import SwiftUI
import CoreData
import TelemetryDeck

struct SessionListViewCD: View {
    @ObservedObject var student: StudentCD
    @EnvironmentObject var audioManager: AudioManager
    //@State private var path = NavigationPath()

    /// The open session, when the list is a column beside it. Otherwise rows push the session.
    var selection: Binding<PracticeSessionCD?>? = nil
    @Binding var searchText: String
    // The student's container presents these.
    @Binding var sessionToEdit: PracticeSessionCD?
    @Binding var showingNeighbors: Bool
    var onAddSession: () -> Void

    @State private var sessionToDelete: PracticeSessionCD? = nil
    @ObservedObject private var habits = PracticeHabitsManager.shared
    @AppStorage(NeighborsManager.showsCardKey) private var showsNeighbors = true
    

    private var filteredSessions: [PracticeSessionCD] {
        if searchText.isEmpty {
            return student.sessionsArray
        } else {
            return student.sessionsArray.filter { session in
                let searchTextLowercased = searchText.lowercased()

                // Check session title
                if let title = session.title, title.lowercased().contains(searchTextLowercased) {
                    return true
                }
                // Check instructor name
                if let instructor = session.instructor?.name, instructor.lowercased().contains(searchTextLowercased) {
                    return true
                }
                // Check location
                if let location = session.location?.rawValue, location.lowercased().contains(searchTextLowercased) {
                    return true
                }
                // Check songs played in the session
                for play in session.playsArray {
                    if let songTitle = play.song?.title, songTitle.lowercased().contains(searchTextLowercased) {
                        return true
                    }
                }
                return false
            }
        }
    }

    var body: some View {
            Group {
                if student.sessionsArray.isEmpty {
                    // A new student can already have a goal and neighbors, from onboarding.
                    if habits.goal(for: student) != nil || showsNeighbors {
                        List {
                            cards
                            Section { noSessions.listRowBackground(Color.clear) }
                        }
                        .listStyle(.insetGrouped)
                    } else {
                        noSessions
                    }
                } else if filteredSessions.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        cards
                        ForEach(filteredSessions) { session in
                            Section {
                                if #available(iOS 26.0, *) {
                                    Group {
                                        if let selection {
                                            SelectableRow(item: session, selection: selection) {
                                                SessionCardViewCD(session: session)
                                            }
                                        } else {
                                            NavigationLink(value: session) {
                                                SessionCardViewCD(session: session)
                                                    .contentShape(Rectangle())   // ensures full row is tappable
                                            }
                                            .buttonStyle(.glass)
                                        }
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            sessionToDelete = session
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        .tint(.red)
                                    }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        Button {
                                            sessionToEdit = session
                                        } label: {
                                            Label("Edit", systemImage: "pencil")
                                        }
                                        .tint(.orange)
                                    }
                                } else {
                                    NavigationLink {
                                        SessionDetailViewCD(session: session, audioManager: audioManager)
                                    } label: {
                                        SessionCardViewCD(session: session)
                                            .contentShape(Rectangle())   // ensures full row is tappable
                                    }
                                    .buttonStyle(.plain)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            sessionToDelete = session
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        .tint(.red)
                                    }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        Button {
                                            sessionToEdit = session
                                        } label: {
                                            Label("Edit", systemImage: "pencil")
                                        }
                                        .tint(.orange)
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .alert("Delete Session?", isPresented: Binding(get: { sessionToDelete != nil }, set: { if !$0 { sessionToDelete = nil } }), presenting: sessionToDelete) { session in
                        Button("Delete", role: .destructive) { deleteSession(session) }
                        Button("Cancel", role: .cancel) {}
                    } message: { _ in
                        Text("Are you sure you want to delete this session? All associated plays, notes, and recordings will also be permanently deleted.")
                    }
                }
            }
           // .navigationDestination(for: PracticeSessionCD.self) { session in
           //     SessionDetailViewCD(session: session, audioManager: audioManager)
           // }
            .searchable(text: $searchText, placement: selection == nil ? .automatic : .navigationBarDrawer, prompt: "Search Sessions")
        
    }
    
    @ViewBuilder
    private var cards: some View {
        if searchText.isEmpty, habits.goal(for: student) != nil {
            Section { PracticeGoalCard(student: student) }
        }
        if searchText.isEmpty, showsNeighbors {
            Section { NeighborsCard(student: student, showingBuilding: $showingNeighbors) }
        }
    }

    private var noSessions: some View {
        ContentUnavailableView {
            Label("No Sessions Yet", systemImage: "calendar.badge.plus")
        } description: {
            Text("Tap the button to log your first practice session.")
        } actions: {
            Button("Add First Session", action: onAddSession)
                .buttonStyle(.borderedProminent)
        }
    }

    private func deleteSession(_ session: PracticeSessionCD) {
        guard let context = session.managedObjectContext else { return }
        context.delete(session)
        do {
            try context.save()
            TelemetryDeck.signal("session_deleted")
        } catch {
            print("Error deleting session: \(error)")
            TelemetryDeck.signal("session_delete_failed")
        }
        sessionToDelete = nil
    }
}

