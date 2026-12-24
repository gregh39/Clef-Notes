import SwiftUI
import CoreData
import PhotosUI
import UniformTypeIdentifiers

/// Adds a link, photo, video, or file to a song. The media type is worked out from what was chosen.
struct AddMediaSheetCD: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var song: SongCD

    @State private var linkText = ""
    @FocusState private var isEditingLink: Bool
    @State private var picked: PickedMedia?
    @State private var name = ""

    @State private var isShowingPhotos = false
    @State private var isShowingFiles = false
    @State private var photoItem: PhotosPickerItem?

    @State private var loadTask: Task<Void, Never>?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isSaved = false

    private var trimmedLink: String { linkText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var linkURL: URL? { MediaLink.url(in: linkText) }
    private var link: MediaLink? { linkURL.flatMap(MediaLink.init(url:)) }

    /// What will be added, once it's been recognized.
    private var mediaType: MediaType? {
        if let picked {
            switch picked.kind {
            case .sheetMusic: return .sheetMusic
            case .audio: return .audioRecording
            case .video: return .localVideo
            }
        }
        switch link {
        case .youTube: return .youtubeVideo
        case .spotify: return .spotifyLink
        case .appleMusic: return .appleMusicLink
        case nil: return nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if isLoading {
                    loadingSection
                } else if let picked, let mediaType {
                    pickedSection(picked, type: mediaType)
                } else {
                    linkSection
                    if let link, let mediaType {
                        linkPreviewSection(link, type: mediaType)
                    } else {
                        deviceSection
                    }
                }

                if !isLoading, let mediaType {
                    Section("Name") {
                        TextField(mediaType.rawValue, text: $name)
                            .textInputAutocapitalization(.words)
                    }
                }
            }
            .addDoneButtonToKeyboard()
            .navigationTitle("Add Media")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save)
                        .disabled(isLoading || mediaType == nil || isSaved)
                }
            }
            .photosPicker(isPresented: $isShowingPhotos, selection: $photoItem, matching: .any(of: [.images, .videos]))
            .fileImporter(isPresented: $isShowingFiles, allowedContentTypes: [.audio, .pdf, .image, .movie]) { result in
                switch result {
                case .success(let url): load { try await PickedMedia.load(from: url) }
                case .failure(let error): errorMessage = error.localizedDescription
                }
            }
            .onChange(of: photoItem) {
                guard let item = photoItem else { return }
                photoItem = nil // So the same photo can be chosen again.
                load { try await PickedMedia.load(from: item) }
            }
            .alert("Couldn’t Add Media", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .onDisappear {
                // Also runs when a picker covers the sheet on some systems; nothing is loading then.
                if !isShowingPhotos && !isShowingFiles { loadTask?.cancel() }
            }
        }
    }

    // MARK: Sections

    private var linkSection: some View {
        Section {
            HStack {
                Image(systemName: "link")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Paste a link", text: $linkText)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isEditingLink)
                if linkText.isEmpty {
                    PasteButton(payloadType: String.self) { strings in
                        linkText = strings.first ?? ""
                        isEditingLink = false // Otherwise the keyboard covers the name field.
                    }
                    .labelStyle(.titleOnly)
                    .buttonBorderShape(.capsule)
                } else {
                    Button("Clear Link", systemImage: "xmark.circle.fill") { linkText = "" }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Link")
        } footer: {
            if link == nil {
                // Don't complain about a link that's still being typed.
                if trimmedLink.isEmpty || (isEditingLink && linkURL == nil) {
                    Text("YouTube, Spotify, or Apple Music")
                } else {
                    Text(MediaLink.problem(with: linkText))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var deviceSection: some View {
        Section("From This Device") {
            sourceButton("Photos", detail: "Videos and pictures of sheet music", systemImage: "photo.on.rectangle") {
                isShowingPhotos = true
            }
            sourceButton("Files", detail: "Audio, PDFs, images, and videos", systemImage: "folder") {
                isShowingFiles = true
            }
        }
    }

    private func sourceButton(_ title: String, detail: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Color.primary)
                    Text(detail).font(.caption).foregroundStyle(Color.secondary)
                }
            } icon: {
                Image(systemName: systemImage)
            }
        }
    }

    private var loadingSection: some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text("Opening…").foregroundStyle(.secondary)
            }
        }
    }

    private func linkPreviewSection(_ link: MediaLink, type: MediaType) -> some View {
        Section {
            // Apple Music needs permission to show a song, so it's left for the Media tab.
            if link.hasWebPlayer {
                MediaLinkPlayer(link: link)
                    .listRowInsets(EdgeInsets())
            }
            recognizedRow(type.linkDescription, detail: nil)
        }
    }

    private func pickedSection(_ picked: PickedMedia, type: MediaType) -> some View {
        Section {
            if let file = picked.videoFile {
                VideoFilePlayer(file: file)
                    .listRowInsets(EdgeInsets())
            } else if picked.kind == .audio {
                AudioPreviewPlayer(data: picked.data, duration: picked.duration, id: song.objectID)
                    .listRowSeparator(.hidden)
            } else if let thumbnail = picked.thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .accessibilityHidden(true)
            }
            HStack {
                recognizedRow(picked.kind == .video ? "Video" : type.rawValue, detail: picked.detail)
                Spacer()
                Button("Remove") {
                    if name == picked.suggestedName { name = "" }
                    self.picked = nil
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func recognizedRow(_ title: String, detail: String?) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
    }

    // MARK: Actions

    private func load(_ operation: @escaping () async throws -> PickedMedia) {
        loadTask?.cancel()
        isLoading = true
        loadTask = Task {
            do {
                let media = try await operation()
                guard !Task.isCancelled else { return }
                picked = media
                linkText = ""
                if name.isEmpty { name = media.suggestedName }
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func save() {
        guard !isSaved, let mediaType else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let media = MediaReferenceCD(context: viewContext)
        media.song = song
        media.student = song.student
        media.type = mediaType
        media.title = trimmedName.isEmpty ? mediaType.rawValue : trimmedName
        if let picked {
            media.data = picked.data
            media.duration = picked.duration
        } else {
            media.url = linkURL
        }

        do {
            try viewContext.save()
            isSaved = true
            dismiss()
        } catch {
            print("Failed to save media: \(error)")
            viewContext.delete(media)
            errorMessage = "It couldn’t be saved. Please try again."
        }
    }
}

private extension MediaType {
    var linkDescription: String {
        switch self {
        case .youtubeVideo: "YouTube video"
        case .spotifyLink: "Spotify link"
        case .appleMusicLink: "Apple Music song"
        default: rawValue
        }
    }
}
