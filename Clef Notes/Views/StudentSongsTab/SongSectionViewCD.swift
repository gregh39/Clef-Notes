//
//  SongSectionViewCD.swift
//  Clef Notes
//
//  Created by Greg Holland on 8/7/25.
//
import SwiftUI

struct SongSectionViewCD: View {
    let title: String
    let songs: [SongCD]
    @Binding var editingSong: SongCD?
    @Binding var songToDelete: SongCD?
    @Binding var showingDeleteAlert: Bool
    var selection: Binding<SongCD?>? = nil

    var body: some View {
        if !songs.isEmpty {
            Section(header: Text(title)) {
                ForEach(songs) { song in
                    SongRowLink(song: song, selection: selection)
                    .swipeActions(edge: .leading) {
                        Button { editingSong = song } label: { Label("Edit", systemImage: "pencil") }.tint(.orange)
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

/// A song in the Songs list. Tapping it opens the song.
struct SongRowLink: View {
    let song: SongCD
    /// Set when the list is a column beside the open song.
    let selection: Binding<SongCD?>?
    @EnvironmentObject var audioManager: AudioManager

    var body: some View {
        if let selection {
            SelectableRow(item: song, selection: selection) { label }
        } else if #available(iOS 26.0, *) {
            NavigationLink(value: song) { label }
        } else {
            NavigationLink {
                SongDetailViewCD(song: song, audioManager: audioManager)
            } label: {
                label
            }
        }
    }

    private var label: some View {
        SongCardView(song: song)
            .contentShape(Rectangle())   // ensures full row is tappable
    }
}
