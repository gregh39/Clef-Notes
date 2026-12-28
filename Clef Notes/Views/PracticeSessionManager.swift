import Foundation
import CoreData
import AVFoundation
import Combine
import TelemetryDeck

/// App-level state for "the session you're practicing in".
///
/// A session becomes current as soon as it's opened (timed or not) and stays current while
/// you move between tabs, so the practice bar (`PracticeBarView`) can offer the metronome,
/// tuner, and recorder from anywhere. The metronome engine and the recorder live here rather
/// than in a screen, so they keep running when their sheet closes or you switch tabs.
@MainActor
final class PracticeSessionManager: ObservableObject {

    static let shared = PracticeSessionManager()

    enum Tool: String, Identifiable {
        case metronome, tuner
        var id: String { rawValue }
    }

    /// The session the practice bar is attached to.
    @Published private(set) var currentSession: PracticeSessionCD?
    /// Tool sheet currently presented from the practice bar.
    @Published var presentedTool: Tool?
    /// The session whose detail screen is on screen right now, if any. The practice bar uses
    /// it to decide whether tapping it should navigate back to the session.
    @Published private(set) var visibleSessionScreen: PracticeSessionCD?

    /// A session a widget asked to show. `StudentDetailNavigationView` navigates to it and clears it.
    @Published var sessionToShow: PracticeSessionCD?

    /// Shared so it keeps playing after its sheet is dismissed.
    let metronome = MetronomeEngine()
    let recorder: AudioRecorderManager

    /// The session an in-progress (or just finished) recording will be saved to. Captured
    /// when recording starts, in case the current session changes before it's saved.
    private(set) var recordingSession: PracticeSessionCD?

    private let viewContext: NSManagedObjectContext
    private var contextObserver: NSObjectProtocol?

    private init() {
        viewContext = PersistenceController.shared.persistentContainer.viewContext
        recorder = AudioRecorderManager(audioManager: AudioManager.shared)
        // A timer restored at launch brings its session back as the current one.
        currentSession = SessionTimerManager.shared.activeSession

        contextObserver = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextObjectsDidChange,
            object: viewContext,
            queue: .main
        ) { [weak self] note in
            let deleted = note.userInfo?[NSDeletedObjectsKey] as? Set<NSManagedObject> ?? []
            guard !deleted.isEmpty else { return }
            MainActor.assumeIsolated { self?.handleDeleted(deleted) }
        }
    }

    // MARK: - Starting from a widget

    /// Shows the student's running session, or creates one and starts its timer.
    func startPractice(for student: StudentCD) {
        let timer = SessionTimerManager.shared
        if let running = timer.activeSession, running.student == student {
            timer.resume()
            sessionToShow = running
            return
        }

        let session = PracticeSessionCD(context: viewContext)
        session.day = .now
        session.setDuration(seconds: 0)
        session.studentID = student.id
        session.title = SettingsManager.shared.defaultSessionTitle
        session.student = student
        do {
            try viewContext.save()
            TelemetryDeck.signal("session_created", parameters: ["source": "widget"])
            timer.start(session: session)
            sessionToShow = session
        } catch {
            viewContext.delete(session)
            print("Failed to start practice from widget: \(error)")
        }
    }

    // MARK: - Current session

    /// Call when a session screen is shown.
    func open(_ session: PracticeSessionCD) {
        if currentSession != session {
            currentSession = session
        }
        visibleSessionScreen = session
    }

    /// Call when a session screen goes away (popped, or its tab was switched away from).
    func sessionScreenDidDisappear(_ session: PracticeSessionCD) {
        if visibleSessionScreen == session {
            visibleSessionScreen = nil
            ReviewRequester.practiceMayHaveEnded(session)
        }
    }

    /// True when nobody is in the middle of practicing.
    var isIdle: Bool {
        visibleSessionScreen == nil && presentedTool == nil && !metronome.isRunning
            && !recorder.isRecording && SessionTimerManager.shared.activeSession == nil
    }

    /// True when closing the bar would affect something still running (timer or recording),
    /// so the bar asks before closing.
    var hasActivityToEnd: Bool {
        guard let session = currentSession else { return false }
        return recorder.isRecording || SessionTimerManager.shared.activeSession == session
    }

    /// Dismisses the bar. An in-progress recording is always saved first; the timer is
    /// stopped (saving its duration) only if `stopTimer` is true, otherwise it keeps running
    /// (the Live Activity still shows it, and reopening the session brings the bar back).
    func close(stopTimer: Bool = true) {
        if recorder.isRecording {
            autoSaveRecording()
        }
        if stopTimer, let session = currentSession, SessionTimerManager.shared.activeSession == session {
            SessionTimerManager.shared.stop()
        }
        stopMetronome()
        presentedTool = nil
        if let session = currentSession { ReviewRequester.practiceMayHaveEnded(session) }
        currentSession = nil
    }

    /// Called when the student detail screen appears. A session from another student is put
    /// away: its recording is saved, and the metronome stops.
    func studentDidChange(to student: StudentCD) {
        if let session = currentSession, session.student != student {
            if recorder.isRecording {
                autoSaveRecording()
            }
            stopMetronome()
            presentedTool = nil
            currentSession = nil
        }
        // A running timer for this student keeps its session attached.
        if currentSession == nil,
           let timed = SessionTimerManager.shared.activeSession,
           timed.student == student {
            currentSession = timed
        }
    }

    private func handleDeleted(_ deleted: Set<NSManagedObject>) {
        if let recordingSession, deleted.contains(recordingSession) {
            recorder.discardRecording()
            self.recordingSession = nil
        }
        if let visibleSessionScreen, deleted.contains(visibleSessionScreen) {
            self.visibleSessionScreen = nil
        }
        if let session = currentSession, deleted.contains(session) {
            stopMetronome()
            presentedTool = nil
            currentSession = nil
        }
    }

    // MARK: - Metronome

    func stopMetronome() {
        guard metronome.isRunning else { return }
        metronome.stop()
        AudioManager.shared.releaseSession(for: .metronome)
    }

    // MARK: - Recording

    func toggleRecording() {
        if recorder.isRecording {
            // Publishes finishedRecordingURL; PracticeSessionChrome presents the save sheet.
            recorder.stopRecording()
        } else {
            guard let session = currentSession else { return }
            recordingSession = session
            recorder.startRecording()
        }
    }

    func saveRecording(url: URL, title: String, songs: Set<SongCD>) {
        guard let session = recordingSession, !session.isDeleted else { return }
        do {
            let audioData = try Data(contentsOf: url)
            let duration = (try? AVAudioPlayer(data: audioData))?.duration ?? 0

            let recording = AudioRecordingCD(context: viewContext)
            recording.id = UUID()
            recording.data = audioData
            recording.dateRecorded = .now
            recording.title = title.isEmpty ? "Recording" : title
            recording.duration = duration
            recording.session = session
            recording.addToSongs(songs as NSSet)
            recording.student = session.student

            try viewContext.save()
        } catch {
            print("Error saving recorded file data: \(error)")
        }
    }

    /// Stops the current recording and saves it with a default title and no linked songs.
    func autoSaveRecording() {
        recorder.stopRecording()
        if let url = recorder.finishedRecordingURL {
            saveRecording(url: url, title: "Recording", songs: [])
        }
        recorder.reset()
    }
}
