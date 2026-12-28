import SwiftUI
import CoreData

struct StudentSongsTabViewCD: View {
    @ObservedObject var student: StudentCD
    /// The open song, when the list is a column beside it. Otherwise rows push the song.
    var selection: Binding<SongCD?>?
    @Binding var searchText: String
    var onAddSong: () -> Void
    
    @Environment(\.managedObjectContext) private var viewContext

    // Fetched (rather than read from `student.songs`) so the list regroups as soon as any
    // song changes, e.g. when its status is edited. Observing the student alone only
    // refreshes when the student object itself changes.
    @FetchRequest private var songs: FetchedResults<SongCD>

    @ObservedObject private var filters: SongFilters

    init(student: StudentCD, selection: Binding<SongCD?>? = nil, searchText: Binding<String>, songToEdit: Binding<SongCD?>, onAddSong: @escaping () -> Void) {
        self.student = student
        self.selection = selection
        _searchText = searchText
        _songToEdit = songToEdit
        self.onAddSong = onAddSong
        filters = SongFilters.shared(for: student)
        _songs = FetchRequest<SongCD>(
            sortDescriptors: [NSSortDescriptor(keyPath: \SongCD.title, ascending: true)],
            predicate: NSPredicate(format: "student == %@", student)
        )
    }
    
    // State for sorting
    @State private var selectedSort: SongSortOption = .title
    
    /// Set by the swipe action "Edit". The student's container presents the sheet.
    @Binding var songToEdit: SongCD?

    // Add state for the delete confirmation alert
    @State private var songToDelete: SongCD?
    @State private var showingDeleteAlert = false

    // Computed property that handles sorting AND filtering
    private var filteredAndSortedSongs: [SongCD] {
        let filteredSongs = filters.apply(to: songs, searchText: searchText)

        // Apply sorting
        switch selectedSort {
        case .title:
            return filteredSongs.sorted { ($0.title ?? "") < ($1.title ?? "") }
        case .playCount:
            return filteredSongs.sorted { $0.totalPlayCount > $1.totalPlayCount }
        case .recentlyPlayed:
            return filteredSongs.sorted { ($0.lastPlayedDate ?? .distantPast) > ($1.lastPlayedDate ?? .distantPast) }
        }
    }
    
    var body: some View {
        Group {
            if songs.isEmpty {
                ContentUnavailableView {
                    Label("No Songs Added", image: "add.song")
                } description: {
                    Text("Tap the button to add your first song.")
                } actions: {
                    Button("Add First Song", action: onAddSong)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                songList
            }
        }
        .searchable(text: $searchText, placement: selection == nil ? .automatic : .navigationBarDrawer, prompt: "Search Songs or Composers")
        .alert(isPresented: $showingDeleteAlert) {
            Alert(
                title: Text("Delete Song?"),
                message: Text("Are you sure you want to delete this song? All of its plays will be deleted as well."),
                primaryButton: .destructive(Text("Delete")) {
                    if let song = songToDelete {
                        delete(song: song)
                    }
                },
                secondaryButton: .cancel()
            )
        }
        .toolbar {
            ToolbarItem() {
                SongFilterButton(filters: filters, songs: Array(songs), isSuzuki: student.suzukiStudent?.boolValue == true)
            }
        }
    }

    @ViewBuilder
    private var songList: some View {
        VStack(spacing: 0) {
            if filteredAndSortedSongs.isEmpty {
                NoMatchingSongsView(searchText: searchText)
            } else {
                List {
                    songsSection
                    
                    SongSectionViewCD(
                        title: "Scales",
                        songs: filteredSongs(for: .scale),
                        editingSong: $songToEdit,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert,
                        selection: selection
                    )
                    
                    SongSectionViewCD(
                        title: "Warm-ups",
                        songs: filteredSongs(for: .warmUp),
                        editingSong: $songToEdit,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert,
                        selection: selection
                    )
                    
                    SongSectionViewCD(
                        title: "Exercises",
                        songs: filteredSongs(for: .exercise),
                        editingSong: $songToEdit,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert,
                        selection: selection
                    )
                }
                .listStyle(.insetGrouped)
            }
        }
    }

    @ViewBuilder
    private var songsSection: some View {
        let normalSongs = filteredAndSortedSongs.filter { $0.pieceType == nil || $0.pieceType == .song }
        let grouped = Dictionary(grouping: normalSongs, by: { $0.songStatus })
        
        let sortedKeys = PlayType.allCases.map { Optional($0) } + [nil]

        ForEach(sortedKeys, id: \.self) { status in
            if let songsInGroup = grouped[status], !songsInGroup.isEmpty {
                Section(header: Text(status?.rawValue ?? "No Status")) {
                    ForEach(songsInGroup) { song in
                        SongRowLink(song: song, selection: selection)
                        .swipeActions(edge: .leading) {
                            Button { songToEdit = song } label: { Label("Edit", systemImage: "pencil") }.tint(.orange)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                songToDelete = song
                                showingDeleteAlert = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                }
            }
        }
    }
    
    private func filteredSongs(for type: PieceType) -> [SongCD] {
        return filteredAndSortedSongs.filter { $0.pieceType == type }
    }

    private func delete(song: SongCD) {
        viewContext.delete(song)
        do {
            try viewContext.save()
        } catch {
            print("Failed to delete song: \(error)")
        }
    }
}
