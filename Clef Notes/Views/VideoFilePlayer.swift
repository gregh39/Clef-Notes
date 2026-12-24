//
//  VideoFilePlayer.swift
//  Clef Notes
//
//  Plays videos stored in the app: saved ones in the Media tab, and the chosen one in Add Media.
//

import SwiftUI
import AVKit
import Combine

/// Plays a saved video, keeping one temporary copy on disk only while it's needed.
struct SavedVideoPlayer: View {
    let data: Data?
    @ObservedObject var audioPlayerManager: AudioPlayerManager

    @State private var file: TemporaryFile?
    @State private var couldNotOpen = false

    var body: some View {
        Group {
            if let file {
                VideoFilePlayer(file: file, height: 200, isAudioPlaying: audioPlayerManager.isPlaying) {
                    if audioPlayerManager.isPlaying { audioPlayerManager.pause() }
                }
                .cornerRadius(8)
            } else if data == nil {
                Text("Video data is missing.").foregroundStyle(.red)
            } else if couldNotOpen {
                Text("This video couldn’t be opened.").foregroundStyle(.red)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        // Runs again if the video arrives from iCloud later.
        .task(id: data == nil) {
            guard file == nil, let data else { return }
            file = await Task.detached(priority: .userInitiated) {
                try? TemporaryFile(data: data, pathExtension: "mov")
            }.value
            couldNotOpen = file == nil
        }
    }
}

struct VideoFilePlayer: View {
    private let height: CGFloat
    private let isAudioPlaying: Bool
    private let onPlay: () -> Void
    @StateObject private var model: Model

    /// - Parameters:
    ///   - isAudioPlaying: Pauses the video when this becomes true.
    ///   - onPlay: Called each time the video starts playing.
    init(file: TemporaryFile, height: CGFloat = 220, isAudioPlaying: Bool = false, onPlay: @escaping () -> Void = {}) {
        self.height = height
        self.isAudioPlaying = isAudioPlaying
        self.onPlay = onPlay
        _model = StateObject(wrappedValue: Model(file: file))
    }

    /// Pauses whichever video is playing.
    static func pauseCurrent() {
        Model.current?.player.pause()
    }

    var body: some View {
        VideoPlayer(player: model.player)
            .frame(height: height)
            .overlay {
                // The system player hides its controls, so nothing would show this can be played.
                if !model.hasStarted {
                    Button("Play", systemImage: "play.circle.fill") { model.player.play() }
                        .labelStyle(.iconOnly)
                        .font(.system(size: 56))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.6))
                        .buttonStyle(.borderless)
                }
            }
            .onReceive(model.didPlay) { onPlay() }
            .onChange(of: isAudioPlaying) { _, isPlaying in
                if isPlaying { model.yieldToAudio() }
            }
            // Not in the model's `deinit`: the system player can keep it alive for seconds,
            // long enough to be heard or to end the session of the next player.
            .onDisappear { model.stop() }
    }

    @MainActor
    private final class Model: ObservableObject {
        /// The video that last started, which is the one using the audio session.
        static weak var current: Model?

        let player: AVPlayer
        let didPlay = PassthroughSubject<Void, Never>()
        @Published private(set) var hasStarted = false
        private let file: TemporaryFile
        private var statusObserver: AnyCancellable?

        init(file: TemporaryFile) {
            self.file = file
            player = AVPlayer(url: file.url)
            statusObserver = player.publisher(for: \.timeControlStatus)
                .removeDuplicates()
                .filter { $0 == .playing }
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    MainActor.assumeIsolated { self?.playbackStarted() }
                }
        }

        private func playbackStarted() {
            hasStarted = true
            if let other = Self.current, other !== self { other.player.pause() }
            Self.current = self
            didPlay.send()
            // Without the playback session, videos are silent when the ringer is off.
            guard AudioManager.shared.activeClient != .player else { return }
            _ = AudioManager.shared.requestSession(for: .player, category: .playback)
        }

        /// Leaves the audio session alone, because the audio is using it now.
        func yieldToAudio() {
            player.pause()
            if Self.current === self { Self.current = nil }
        }

        func stop() {
            player.pause()
            guard Self.current === self else { return }
            Self.current = nil
            AudioManager.shared.releaseSession(for: .player)
        }
    }
}
