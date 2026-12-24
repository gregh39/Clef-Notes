//
//  AudioPreviewPlayer.swift
//  Clef Notes
//
//  A small player in Add Media, for checking an audio file before adding it.
//

import SwiftUI
import CoreData

struct AudioPreviewPlayer: View {
    let data: Data
    let duration: Double
    /// Tells the player which audio is playing. There's no saved object yet, so any stable ID works.
    let id: NSManagedObjectID

    @StateObject private var player = AudioPlayerManager(audioManager: .shared)
    /// Set while dragging, so playback doesn't pull the slider back.
    @State private var scrubTime: Double?

    private var isLoaded: Bool { player.currentlyPlayingID == id }
    private var time: Double { min(scrubTime ?? player.currentTime, duration) }

    var body: some View {
        HStack(spacing: 12) {
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.circle.fill" : "play.circle.fill") {
                if isLoaded {
                    player.togglePlayPause()
                } else {
                    player.play(data: data, id: id)
                }
            }
            .labelStyle(.iconOnly)
            .font(.largeTitle)
            .buttonStyle(.borderless)

            Slider(value: Binding(get: { time }, set: { scrubTime = $0 }), in: 0...max(duration, 0.1)) {
                Text("Position")
            } onEditingChanged: { isEditing in
                if !isEditing, let scrubTime {
                    player.seek(to: scrubTime)
                    self.scrubTime = nil
                }
            }
            .accessibilityValue(PickedMedia.text(for: time))
            .disabled(!isLoaded)

            Text(PickedMedia.text(for: time))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .onDisappear {
            if isLoaded { player.stop() }
        }
    }
}
