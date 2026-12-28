import SwiftUI
import CoreData
import PencilKit

struct AddNoteSheetCD: View {
    // 1. Define an enum for the focusable fields
    private enum FocusField: Hashable, CaseIterable {
        case title, text
    }

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var note: NoteCD

    @FetchRequest private var songs: FetchedResults<SongCD>

    // 2. Add the @FocusState property wrapper
    @FocusState private var focusedField: FocusField?

    /// The widest the window has been since this sheet opened.
    @State private var windowWidth: CGFloat = 0

    // Local state for editing
    @State private var noteTitle: String = ""
    @State private var noteText: String = ""
    @State private var drawingData: Data = Data()
    @State private var taggedSongs: Set<SongCD> = []
    @State private var noteDate: Date = .now

    @State private var showSketchArea: Bool
    @State private var selectedDetent: PresentationDetent

    @State private var showingFullScreenDrawing = false

    init(note: NoteCD) {
        self.note = note
        let hasDrawing = !(note.drawing?.isEmpty ?? true)
        _showSketchArea = State(initialValue: hasDrawing)
        _selectedDetent = State(initialValue: hasDrawing ? .large : .medium)

        let studentPredicate: NSPredicate
        if let student = note.student ?? note.session?.student {
            studentPredicate = NSPredicate(format: "student == %@", student)
        } else {
            studentPredicate = NSPredicate(value: false)
        }

        _songs = FetchRequest<SongCD>(
            sortDescriptors: [NSSortDescriptor(keyPath: \SongCD.title, ascending: true)],
            predicate: studentPredicate
        )
    }

    var body: some View {
        NavigationStack {
            VStack {
                Form {
                    Section("Note") {
                        TextField("Title", text: $noteTitle)
                            .focused($focusedField, equals: .title) // 3. Apply .focused

                        TextField("Enter note text", text: $noteText, axis: .vertical)
                            .lineLimit(3...6)
                            .focused($focusedField, equals: .text) // 3. Apply .focused

                        if note.session == nil {
                            DatePicker("Date", selection: $noteDate, displayedComponents: .date)
                        }

                        Button(showSketchArea ? "Hide Sketch" : "Add Sketch") {
                            withAnimation {
                                showSketchArea.toggle()
                                selectedDetent = showSketchArea ? .large : .medium
                            }
                        }
                    }

                    if showSketchArea {
                        Section {
                            DrawingView(drawingData: $drawingData)
                                .frame(height: 300)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                )
                        } header: {
                            HStack {
                                Text("Sketch")
                                Spacer()
                                Button {
                                    showingFullScreenDrawing = true
                                } label: {
                                    Label("Expand", systemImage: "arrow.up.left.and.arrow.down.right")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }

                    Section("Tag Songs") {
                        Picker("Add Song", selection: Binding<SongCD?>(get: { nil }, set: { selected in
                            if let song = selected {
                                taggedSongs.insert(song)
                            }
                        })) {
                            Text("Select a song...").tag(Optional<SongCD>.none)
                            ForEach(songs) { song in
                                Text(song.title ?? "Unknown").tag(Optional(song))
                            }
                        }

                        ForEach(Array(taggedSongs)) { taggedSong in
                            HStack {
                                Text(taggedSong.title ?? "Unknown")
                                Spacer()
                                Button(role: .destructive) {
                                    taggedSongs.remove(taggedSong)
                                } label: {
                                    Image(systemName: "minus.circle")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .addKeyboardNavigation(for: FocusField.allCases, focus: $focusedField)

                if !savesFromToolbar {
                    SaveButtonView(title: "Save Note", action: saveNote)
                }
            }
            .background(WindowWidthReader { windowWidth = max(windowWidth, $0) })
            .navigationTitle("Edit Note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if note.objectID.isTemporaryID {
                            viewContext.delete(note)
                        }
                        dismiss()
                    }
                }
                if savesFromToolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: saveNote)
                    }
                }
            }
            .onAppear {
                noteTitle = note.title ?? ""
                noteText = note.text ?? ""
                drawingData = note.drawing ?? Data()
                taggedSongs = note.songs as? Set<SongCD> ?? []
                noteDate = note.date ?? .now
            }
            .fullScreenCover(isPresented: $showingFullScreenDrawing) {
                FullScreenDrawingView(drawingData: $drawingData)
            }
        }
    }

    /// In wide windows the drawing tools open as a full palette along the bottom, right over
    /// where the Save button would be. It goes by the window, not this sheet, which is only half
    /// as wide on a half-open iPhone Duo. The palette stays open when the iPhone is folded shut,
    /// so once Save has moved it stays put.
    private var savesFromToolbar: Bool { showSketchArea && windowWidth > 500 }

    private func saveNote() {
        note.title = noteTitle
        note.text = noteText
        note.drawing = drawingData
        note.songs = NSSet(array: Array(taggedSongs))

        if let session = note.session {
            note.student = session.student
            note.date = session.day
        } else {
            note.date = noteDate
        }

        try? viewContext.save()
        dismiss()
    }
}

private struct FullScreenDrawingView: View {
    @Binding var drawingData: Data
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            DrawingView(drawingData: $drawingData)
                .edgesIgnoringSafeArea(.bottom)
                .navigationTitle("Sketch")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
        }
    }
}

/// Reports the width of the window it's in. A sheet can't tell from its own size or size class.
private struct WindowWidthReader: UIViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: ReaderView, context: Context) {
        uiView.onChange = onChange
    }

    final class ReaderView: UIView {
        var onChange: ((CGFloat) -> Void)?
        private var reported: CGFloat?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        private func report() {
            guard let width = window?.bounds.width, width != reported else { return }
            reported = width
            // Not during a view update.
            DispatchQueue.main.async { [weak self] in self?.onChange?(width) }
        }
    }
}
