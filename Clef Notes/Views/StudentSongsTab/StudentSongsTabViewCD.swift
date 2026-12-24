import SwiftUI
import CoreData

struct StudentSongsTabViewCD: View {
    @ObservedObject var student: StudentCD
    var onAddSong: () -> Void
    
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var audioManager: AudioManager

    // Fetched (rather than read from `student.songs`) so the list regroups as soon as any
    // song changes, e.g. when its status is edited. Observing the student alone only
    // refreshes when the student object itself changes.
    @FetchRequest private var songs: FetchedResults<SongCD>

    @ObservedObject private var filters: SongFilters

    init(student: StudentCD, onAddSong: @escaping () -> Void) {
        self.student = student
        self.onAddSong = onAddSong
        filters = SongFilters.shared(for: student)
        _songs = FetchRequest<SongCD>(
            sortDescriptors: [NSSortDescriptor(keyPath: \SongCD.title, ascending: true)],
            predicate: NSPredicate(format: "student == %@", student)
        )
    }
    
    // State for sorting and searching
    @State private var selectedSort: SongSortOption = .title
    @State private var searchText = ""
    
    // State for sheets and navigation
    @State private var editingSongForEditSheet: SongCD? = nil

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
        .searchable(text: $searchText, prompt: "Search Songs or Composers")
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
        // Presents the swipe-action "Edit" (rows set editingSongForEditSheet).
        .sheet(item: $editingSongForEditSheet) { song in
            EditSongSheetCD(song: song)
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
                        editingSong: $editingSongForEditSheet,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert
                    )
                    
                    SongSectionViewCD(
                        title: "Warm-ups",
                        songs: filteredSongs(for: .warmUp),
                        editingSong: $editingSongForEditSheet,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert
                    )
                    
                    SongSectionViewCD(
                        title: "Exercises",
                        songs: filteredSongs(for: .exercise),
                        editingSong: $editingSongForEditSheet,
                        songToDelete: $songToDelete,
                        showingDeleteAlert: $showingDeleteAlert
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
                        NavigationLink {
                            SongDetailViewCD(song: song, audioManager: audioManager)
                        } label: {
                            SongCardView(song: song)
                                .contentShape(Rectangle())   // ensures full row is tappable
                        }
                        .swipeActions(edge: .leading) {
                            Button { editingSongForEditSheet = song } label: { Label("Edit", systemImage: "pencil") }.tint(.orange)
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
