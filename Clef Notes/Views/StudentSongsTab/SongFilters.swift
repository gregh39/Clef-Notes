import SwiftUI
import CoreData
import Combine

/// The song filters for one student, shared by the Songs screen and the song list when adding a
/// play. Changing them in one place changes them in the other. They last until the app closes.
@MainActor
final class SongFilters: ObservableObject {
    @Published var pieceType: PieceType?
    @Published var suzukiBook: SuzukiBook?
    @Published var collection: CollectionCD?
    @Published var showArchived = false

    private static var filtersByStudent: [NSManagedObjectID: SongFilters] = [:]

    static func shared(for student: StudentCD?) -> SongFilters {
        guard let student else { return SongFilters() }
        if let existing = filtersByStudent[student.objectID] { return existing }
        let filters = SongFilters()
        filtersByStudent[student.objectID] = filters
        return filters
    }

    /// Nil once the chosen collection has been deleted.
    private var activeCollection: CollectionCD? {
        guard let collection, !collection.isDeleted, collection.managedObjectContext != nil else { return nil }
        return collection
    }

    var activeCount: Int {
        [pieceType != nil, suzukiBook != nil, activeCollection != nil, showArchived].filter { $0 }.count
    }

    func reset() {
        pieceType = nil
        suzukiBook = nil
        collection = nil
        showArchived = false
    }

    /// The songs that match the filters and the search text, in their original order.
    func apply(to songs: some Sequence<SongCD>, searchText: String) -> [SongCD] {
        let collection = activeCollection
        return songs.filter { song in
            (showArchived || !song.archived)
                && (collection == nil || song.collection == collection)
                && (pieceType == nil || song.pieceType == pieceType)
                && (suzukiBook == nil || song.suzukiBook == suzukiBook)
                && (searchText.isEmpty
                    || song.title?.localizedCaseInsensitiveContains(searchText) == true
                    || song.composer?.localizedCaseInsensitiveContains(searchText) == true)
        }
    }
}

/// Toolbar button that opens the filters and shows how many are on.
struct SongFilterButton: View {
    @ObservedObject var filters: SongFilters
    let songs: [SongCD]
    let isSuzuki: Bool
    @State private var showingSheet = false

    var body: some View {
        Button {
            showingSheet = true
        } label: {
            ZStack {
                Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                    // iOS 26 toolbars show only the icon, not the count over it.
                    .symbolVariant(filters.activeCount > 0 ? .fill : .none)
                if filters.activeCount > 0 {
                    Text("\(filters.activeCount)")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(5)
                        .background(Color.red)
                        .clipShape(Circle())
                        .offset(x: 12, y: -12)
                }
            }
        }
        .sheet(isPresented: $showingSheet) {
            SongFilterSheet(filters: filters, songs: songs, isSuzuki: isSuzuki)
                .presentationDetents([.medium])
        }
    }
}

/// Shown when the filters or the search hide every song.
struct NoMatchingSongsView: View {
    let searchText: String

    var body: some View {
        if searchText.isEmpty {
            ContentUnavailableView(
                "No Songs to Show",
                systemImage: "line.3.horizontal.decrease.circle",
                description: Text("Change the filters to see more songs.")
            )
        } else {
            ContentUnavailableView.search(text: searchText)
        }
    }
}
