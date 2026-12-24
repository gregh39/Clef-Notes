//
//  PickedMedia.swift
//  Clef Notes
//
//  A file or photo chosen in Add Media: works out what it is and checks it can be opened
//  before anything is saved.
//

import SwiftUI
import AVFoundation
import PDFKit
import PhotosUI
import UniformTypeIdentifiers

/// A file that is deleted once nothing uses it anymore.
nonisolated final class TemporaryFile: Sendable {
    let url: URL

    init(data: Data, pathExtension: String) throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(pathExtension)
        try data.write(to: url)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// Deletes video copies left by an app that was closed while showing one, or by older
    /// versions, which never deleted them. Call at launch, before any are created.
    static func removeLeftoverVideos() {
        let fileManager = FileManager.default
        let files = (try? fileManager.contentsOfDirectory(at: fileManager.temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "mov"
            && UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil {
            try? fileManager.removeItem(at: file)
        }
    }
}

nonisolated struct PickedMedia: Sendable {
    enum Kind: Sendable {
        case sheetMusic, audio, video
    }

    let kind: Kind
    let data: Data
    /// From the file name. Empty for photos, which don't have a useful one.
    let suggestedName: String
    /// For example "PDF, 2 pages" or "3:05".
    let detail: String
    /// For sheet music.
    let thumbnail: UIImage?
    let duration: Double
    /// The video's data on disk, which is what video players need.
    var videoFile: TemporaryFile?

    enum LoadError: LocalizedError {
        case unreadable, unsupported

        var errorDescription: String? {
            switch self {
            case .unreadable: "That file couldn’t be opened. It may be damaged or not downloaded yet."
            case .unsupported: "Only audio, video, PDFs, and images can be added."
            }
        }
    }

    // MARK: Loading

    static func load(from url: URL) async throws -> PickedMedia {
        // Reading and decoding a large file must not block the screen.
        let (data, type) = try await Task.detached(priority: .userInitiated) {
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { throw LoadError.unreadable }
            let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
                ?? UTType(filenameExtension: url.pathExtension)
            return (data, type)
        }.value
        guard let type else { throw LoadError.unsupported }
        return try await make(data: data, types: [type], name: url.deletingPathExtension().lastPathComponent)
    }

    static func load(from item: PhotosPickerItem) async throws -> PickedMedia {
        guard let data = try? await item.loadTransferable(type: Data.self) else { throw LoadError.unreadable }
        return try await make(data: data, types: item.supportedContentTypes, name: "")
    }

    private static func make(data: Data, types: [UTType], name: String) async throws -> PickedMedia {
        func isAny(_ type: UTType) -> Bool { types.contains { $0.conforms(to: type) } }

        // Images first: a Live Photo is both an image and a movie.
        if isAny(.image) {
            return try await Task.detached(priority: .userInitiated) {
                guard let image = UIImage(data: data) else { throw LoadError.unreadable }
                return PickedMedia(kind: .sheetMusic, data: data, suggestedName: name, detail: "Image",
                                   thumbnail: thumbnail(of: image), duration: 0)
            }.value
        }
        if isAny(.pdf) {
            return try await Task.detached(priority: .userInitiated) {
                guard let document = PDFDocument(data: data) else { throw LoadError.unreadable }
                let pages = document.pageCount
                return PickedMedia(kind: .sheetMusic, data: data, suggestedName: name,
                                   detail: "PDF, \(pages) \(pages == 1 ? "page" : "pages")",
                                   thumbnail: document.page(at: 0)?.thumbnail(of: thumbnailSize, for: .cropBox),
                                   duration: 0)
            }.value
        }
        // Audio before video: some audio files are also reported as movies.
        if isAny(.audio) {
            return try await Task.detached(priority: .userInitiated) {
                guard let player = try? AVAudioPlayer(data: data) else { throw LoadError.unreadable }
                return PickedMedia(kind: .audio, data: data, suggestedName: name, detail: text(for: player.duration),
                                   thumbnail: nil, duration: player.duration)
            }.value
        }
        if isAny(.movie) {
            return try await video(data: data, name: name)
        }
        throw LoadError.unsupported
    }

    private static func video(data: Data, name: String) async throws -> PickedMedia {
        do {
            let file = try await Task.detached(priority: .userInitiated) {
                try TemporaryFile(data: data, pathExtension: "mov")
            }.value
            let asset = AVURLAsset(url: file.url)
            guard try await asset.load(.isPlayable) else { throw LoadError.unreadable }
            let duration = try await asset.load(.duration).seconds
            return PickedMedia(kind: .video, data: data, suggestedName: name, detail: text(for: duration),
                               thumbnail: nil, duration: 0, videoFile: file)
        } catch {
            throw LoadError.unreadable
        }
    }

    // MARK: Helpers

    private static let thumbnailSize = CGSize(width: 800, height: 800)

    private static func thumbnail(of image: UIImage) -> UIImage? {
        let scale = min(1, thumbnailSize.width / max(image.size.width, image.size.height, 1))
        return image.preparingThumbnail(of: CGSize(width: image.size.width * scale, height: image.size.height * scale))
    }

    static func text(for seconds: Double) -> String {
        guard seconds.isFinite else { return "" }
        // Whole seconds, rounded down like the rest of the app.
        return Duration.seconds(Int(seconds)).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
