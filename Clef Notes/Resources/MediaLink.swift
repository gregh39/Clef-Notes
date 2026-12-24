//
//  MediaLink.swift
//  Clef Notes
//
//  Recognizes the web links a song can hold: YouTube, Spotify, and Apple Music.
//

import Foundation

/// A link the app knows how to play. Anything else is rejected, so it can't be saved as a blank item.
nonisolated enum MediaLink: Equatable, Sendable {
    case youTube(videoID: String)
    /// `embedURL` is the page shown in the player.
    case spotify(embedURL: URL)
    case appleMusic(songID: String)

    /// Apple Music plays through MusicKit instead.
    var hasWebPlayer: Bool {
        if case .appleMusic = self { return false }
        return true
    }

    init?(url: URL) {
        guard let host = url.host?.lowercased() else { return nil }
        let path = url.pathComponents.filter { $0 != "/" }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        if Self.host(host, matches: "youtube.com") || Self.host(host, matches: "youtu.be")
            || Self.host(host, matches: "youtube-nocookie.com") {
            var id = query.first { $0.name == "v" }?.value
            if Self.host(host, matches: "youtu.be") {
                id = path.first
            } else if path.count > 1, ["shorts", "live", "embed", "v"].contains(path[0]) {
                id = path[1]
            }
            guard let id, id.count == 11,
                  id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
            self = .youTube(videoID: id)
        } else if Self.host(host, matches: "open.spotify.com") {
            // The path can start with a language ("intl-de") or "embed".
            let kinds = ["track", "album", "playlist", "episode", "show", "artist"]
            guard let index = path.firstIndex(where: kinds.contains), index + 1 < path.count,
                  let embedURL = URL(string: "https://open.spotify.com/embed/\(path[index])/\(path[index + 1])") else { return nil }
            self = .spotify(embedURL: embedURL)
        } else if Self.host(host, matches: "spotify.link"), !path.isEmpty {
            // Short share links only reveal what they point to once opened.
            self = .spotify(embedURL: url)
        } else if Self.host(host, matches: "music.apple.com") {
            // A song is either "?i=<id>" on its album's link, or a "/song/…/<id>" link.
            let id = query.first { $0.name == "i" }?.value ?? (path.contains("song") ? path.last : nil)
            guard let id, !id.isEmpty, id.allSatisfy(\.isNumber) else { return nil }
            self = .appleMusic(songID: id)
        } else {
            return nil
        }
    }

    /// The first web address in `text`, which may be missing "https://" or have words around it.
    static func url(in text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        for match in detector?.matches(in: text, range: range) ?? [] {
            guard let url = match.url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  ["http", "https"].contains(components.scheme?.lowercased()) else { continue }
            components.scheme = "https"
            return components.url
        }
        return nil
    }

    /// Why `text` can't be added, in words that say what to do about it.
    static func problem(with text: String) -> String {
        guard let url = url(in: text), let host = url.host?.lowercased() else {
            return "That doesn’t look like a link. Copy one from YouTube, Spotify, or Apple Music."
        }
        if Self.host(host, matches: "music.apple.com") {
            return "That link isn’t for a single song. In Apple Music, open the song’s menu and copy its link."
        }
        if Self.host(host, matches: "youtube.com") || Self.host(host, matches: "youtu.be") {
            return "That link isn’t for a single video. Open the video in YouTube and copy its link."
        }
        if Self.host(host, matches: "spotify.com") {
            return "That Spotify link can’t be played here. Copy the link to a song, album, or playlist."
        }
        return "Only YouTube, Spotify, and Apple Music links can be added."
    }

    private static func host(_ host: String, matches domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }
}
