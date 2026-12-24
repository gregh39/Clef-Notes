//
//  SongFilterSheet.swift
//  Clef Notes
//
//  Created by Greg Holland on 8/7/25.
//
import SwiftUI
import CoreData

struct SongFilterSheet: View {
    @ObservedObject var filters: SongFilters
    /// All of the student's songs, which decide the choices offered.
    let songs: [SongCD]
    let isSuzuki: Bool
    @Environment(\.dismiss) private var dismiss
    
    private var availablePieceTypes: [PieceType] {
        Set(songs.compactMap { $0.pieceType }).sorted { $0.rawValue < $1.rawValue }
    }

    private var availableCollections: [CollectionCD] {
        Set(songs.compactMap { $0.collection }).sorted { ($0.name ?? "") < ($1.name ?? "") }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Piece Type") {
                    Picker("Filter by Type", selection: $filters.pieceType) {
                        Text("All Types").tag(nil as PieceType?)
                        ForEach(availablePieceTypes, id: \.self) { type in
                            Text(type.rawValue).tag(Optional(type))
                        }
                    }
                }
                
                if isSuzuki {
                    Section("Suzuki Book") {
                        Picker("Filter by Book", selection: $filters.suzukiBook) {
                            Text("All Books").tag(nil as SuzukiBook?)
                            ForEach(SuzukiBook.allCases) { book in
                                Text(book.rawValue).tag(Optional(book))
                            }
                        }
                    }
                }
                
                Section("Collection") {
                    Picker("Filter by Collection", selection: $filters.collection) {
                        Text("All Collections").tag(nil as CollectionCD?)
                        ForEach(availableCollections, id: \.self) { collection in
                            Text(collection.name ?? "Unnamed").tag(Optional(collection))
                        }
                    }
                }
                
                Section {
                    Toggle("Show Archived Songs", isOn: $filters.showArchived)
                }
            }
            .navigationTitle("Filter Songs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") { filters.reset() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

