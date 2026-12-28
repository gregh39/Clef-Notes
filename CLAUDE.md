# Clef Notes — Project Context

## What the app is
Music practice tracker for iOS. Teachers log students, practice sessions, songs, plays, notes, and recordings. Includes a metronome, pitch tuner, three music games, stats/streaks, awards, and CloudKit sharing.

- **Bundle ID:** `com.clefnotesapp.Clef-Notes`
- **Current version:** 1.5 (build 5)
- **Deployment target:** iOS 17.0 (project setting); some views use `#available(iOS 18, *)` / `#available(iOS 26, *)` guards
- **Previous App Store version:** 1.1 — this codebase is a large update not yet released

## Key dependencies
| Library | Used for |
|---|---|
| RevenueCat | Subscription management (`SubscriptionManager.swift`) |
| TelemetryDeck | Analytics / event signals |
| AudioKit / SoundpipeAudioKit | Pitch tuner (`PitchTunerViewModel`) |
| TipKit | Contextual onboarding tips |
| PencilKit | Sketch area inside notes |
| NSPersistentCloudKitContainer | Core Data + iCloud sync + CloudKit sharing |

## Architecture
- **Core Data** for all persistence. Managed object subclasses live in `Core Data/` (suffix `CD`).
- **Views** split into `Core Data Views/` (views that take CD objects directly) and `Views/` (feature views, add/edit sheets, etc.).
- **No third-party UI framework** — pure SwiftUI throughout.
- Shared singletons: `AudioManager` (audio session arbitration), `SettingsManager`, `SubscriptionManager`, `SessionTimerManager`, `PracticeSessionManager` — all passed via `.environmentObject`.
- `PersistenceController.shared` holds the CloudKit container. `privatePersistentStore` and `sharedPersistentStore` are **optional** (set asynchronously in the `loadPersistentStores` callback — do not force-unwrap them).

## Data model (Core Data entities)
Current model version: `ClefNotesCD_v6`. All `StudentCD` to-many relationships cascade on delete.

`StudentCD` → has many `PracticeSessionCD`, `SongCD`, `NoteCD`, `InstructorCD`, `AudioRecordingCD`, `MediaReferenceCD`, `EarnedAwardCD`, `CollectionCD`  
`CollectionCD` → belongs to one `StudentCD` (v5; older collections may have none), has many `SongCD`  
`PracticeSessionCD` → has many `PlayCD`, `NoteCD`, `AudioRecordingCD`  
`PlayCD` → belongs to one `SongCD`  
`SongCD` → has many `PlayCD`; observes context saves via Combine in `observeContext()`

## Known issues / deliberate decisions

### Release build — Swift optimizer crash (WORKAROUND IN PLACE)
The SIL performance inliner (`isCallerAndCalleeLayoutConstraintsCompatible`) crashes with infinite recursion under whole-module optimization. **Workaround:** `SWIFT_OPTIMIZATION_LEVEL = "-Onone"` is set in the Release build configuration in `project.pbxproj`. This should be revisited after an Xcode update. Do not remove this without verifying archive succeeds.

### Subscription gate
`SubscriptionManager` (RevenueCat entitlement "ClefNotes Pro", $10/year set in App Store Connect) holds all the rules:
- **Free:** one student, with sessions, songs, notes and everything else unlimited. The metronome and tuner are free inside a session (practice bar).
- **Pro:** unlimited students, plus the metronome and tuner from the side menu without a session, plus accent colors beyond blue, a custom color, and alternate app icons. Appearance mode (light/dark) stays free.
- Appearance lock: `SubscriptionManager` calls `SettingsManager.setProAppearanceUnlocked(_:)` with confirmed RevenueCat results. Use `activeAccentColor` / `effectiveAccentColor` / `effectiveAppIcon`, never the raw stored `accentColor` / `appIcon`. The user's choice is kept while locked.
- `canAddStudent()` counts owned students (private store) live, so shared-with-me students don't count and deleting frees the slot. Existing students are never locked.
- `canUseToolsOutsideSession` gates the side-menu Metronome/Tuner.
- Gates are UI-only: the Add New buttons in `SideMenuView` and `ContentView`. Save functions don't re-check.
- `UsageManager` and its counters were removed. The `UsageTrackerCD` entity remains in the model but is unused.

### iCloud environment
`Clef_Notes.entitlements` is used by both Debug and Release, so its `icloud-container-environment` and `aps-environment` decide which iCloud data every build uses. Use Development to try model changes, and Production for releases. Deploy the schema in CloudKit Console before releasing a new model version.

### Audio session arbitration
`AudioManager` is the single gatekeeper for `AVAudioSession`. Clients (`.metronome`, `.tuner`, `.recorder`, `.player`, `.game`) call `requestSession(for:)` and `releaseSession(for:)`. `requestSession` changes the category on the active session (no `setActive(false)` first — that fails with "busy" while other I/O runs). Several clients can hold the session at once. While one of them uses the microphone, the category and mode are left alone, because changing them silently ends a running recording (`.playAndRecord` also plays sound, so every client still works). `releaseSession` always clears that client's ownership and deactivates only when nobody is left. Always go through `AudioManager.shared` (its `init` is private), and release whatever you request. `AVAudioRecorder.isRecording` and `currentTime` keep going after its audio is cut off, so `AudioRecorderManager` watches the file grow instead and shows the recording as paused if it stops. There is **no** timer client and **no** silent audio track — don't reintroduce either (App Review guideline 2.5.4 risk).

### Metronome
`MetronomeEngine` (Views/) schedules clicks on an `AVAudioPlayerNode` at exact sample times with a ~150 ms lookahead, driven from a private serial queue. It is not driven by `Timer`. It restarts itself after `AVAudioEngineConfigurationChange` and interruptions. UI animations follow `engine.beatPulse`, which fires when each click reaches the speaker.

### Session timer + Live Activity
`SessionTimerManager.shared` works from timestamps: elapsed = `accumulated` + time since `segmentStart`. There is no per-second timer and no `@Published` clock string. Views show the clock with `TimelineView(.periodic(from:by: 1))` + `elapsed(at:)`. State persists in UserDefaults (`sessionTimer.*`) and is restored at launch. If the app was killed and not reopened for more than 6 h, the timer is restored paused at the last-active time. The Live Activity (`ClefNotesWidgetsExtension` target, `ClefNotesWidgets/PracticeTimerLiveActivity.swift`) renders `Text(_, style: .timer)`. Its Pause/Resume/Stop `LiveActivityIntent`s call into the app via `TimerIntentBridge`.
- `Clef Notes/Shared/PracticeTimerActivity.swift` is compiled into **both** targets through a `PBXFileSystemSynchronizedBuildFileExceptionSet` in `project.pbxproj`. Put any new shared app/widget file in `Shared/` and add it to that exception set.
- Keep the widget's `MARKETING_VERSION`/`CURRENT_PROJECT_VERSION` in sync with the app's.

### Practice bar (session tools)
`PracticeSessionManager.shared` (Views/) tracks the session you're in. `SessionDetailViewCD` calls `open(_:)` when it appears, whether or not the session is timed. The manager owns the shared `MetronomeEngine` and the `AudioRecorderManager`, so both keep running across tabs and after their sheets close.
- `PracticeBarView` shows timer, metronome, tuner, record and close controls. On iOS 26.1+ it's the `TabView` bottom accessory (`PracticeBarAccessoryModifier`; `tabViewBottomAccessory(isEnabled:)` needs 26.1). On earlier versions it floats at the bottom of the session screen and the student screen.
- `PracticeSessionChrome` (`.practiceSessionChrome(for:)` on `StudentDetailNavigationView`) presents the metronome/tuner half-height sheets, the paywall, and the recording save sheet, from any tab.
- The session screen is a plain `Form` with a large title. Don't switch its content between sections: swapping the scroll view broke the large title.

### Practice goals, reminders, and widgets
`PracticeHabitsManager.shared` (Resources/) owns goals and reminders:
- **Goals** belong to the student: `StudentCD.practiceGoal` (model **v6**, `practiceGoalPeriod` + `practiceGoalMinutes`), so everyone the student is shared with has the same one. A cleared goal is stored as "none"; nil means nobody has chosen. Goal controls are disabled when `student.canEdit` is false. **Before release:** deploy the CloudKit schema to Production so the two fields sync.
- **Reminders** belong to the person: `NSUbiquitousKeyValueStore`, one `reminder.<student key>` entry per student. Never put them in Core Data, where they'd be shared with the student.
- **Remind Me on This iPhone** is stored only on the device (UserDefaults) and is off on a new device, so reminders don't go off twice.

`refresh()` runs after saves, iCloud changes, timer changes, and app activation/backgrounding. It rebuilds the `PracticeSnapshot` for the widgets and re-plans the notifications.
- Widgets never open the Core Data store. They read `PracticeSnapshot` (`Shared/PracticeSnapshot.swift`) from the App Group `group.com.clefnotesapp.Clef-Notes`, which both targets' entitlements need.
- `ReminderPlanner` is pure. Notifications can't check anything when they fire, so "skip if already practiced" works by re-planning. Reminders repeat weekly per weekday; only today's weekday becomes one-off dates while someone has already practiced. Students due at the same time share one notification (iOS allows 64 pending).
- Two Home Screen widgets: `PracticeProgressWidget` (one student, chosen in Edit Widget) and `AllStudentsWidget` (everyone, not-yet-practiced first). `refresh()` reloads both kinds.
- Widget links use `clefnotes://open|start?student=<id>` (`PracticeLink`), handled in `ContentView`. `PracticeSessionManager.startPractice(for:)` creates and times the session, and `sessionToShow` navigates to it.

### Onboarding
`OnboardingView` is the first-launch flow: Welcome (every feature on one screen), Add a Student, Set a Practice Goal, Meet the Neighbors. Add new features to the Welcome screen rather than adding screens.
- Answers stay in `@State` and everything is saved once, on the last screen, so going back never creates a second student. Skipping the student also skips the goal.
- If students are already here (iCloud on a new device, or shared), the student screen says so instead of offering the form, unless a name has been typed.
- Yes/no choices are the two bottom buttons, which are always on screen. A control in the scrolling part can be missed on an iPhone SE.
- `isPreview` shows every screen and saves nothing. Debug builds open it from Settings → Show Onboarding.
- Goal defaults and limits come from `PracticeGoal.Period`, shared with `PracticeHabitsView`.

### What's New
`WhatsNewView` is shown once to people updating, and never right after onboarding. `ContentView.launchScreen` decides which of the two shows. For a release worth announcing, change its text and `WhatsNewView.release` together; leave both alone for small fixes. Debug builds open it from Settings → Show What's New.

### Review requests
`ReviewRequester` (Resources/) shows Apple's rating prompt. It must stay rare, so don't add more places that ask.
- It's considered only when someone leaves a session's screen or closes the practice bar, with nothing running and no sheet open. The session must be from today and at least 5 minutes long, and the student's goal, if there is one, must be met.
- `Policy` is pure: 14 days since this device first opened a version with this feature, 5 practice days since then, and 180 days between requests. The last request is in `NSUbiquitousKeyValueStore`, so a second device doesn't ask again.
- Apple decides whether the prompt really appears (never in TestFlight, always in Debug), and the app can't tell.

### The Neighbors
Each student has an illustrated apartment building, Clef Court (`Views/Neighbors/`), whose residents hear them practice and leave notes. It's free, and opens from a card on the Sessions screen (`NeighborsCard`) or the side menu. `NeighborsManager.showsCardKey` hides both on that device; it's asked in onboarding (yes is the main button) and can be changed in Settings.
- **Nothing is stored in Core Data.** `NeighborsStory` is pure and works out every note from the practice history, seeded by the student's ID, so everyone a student is shared with sees the same building. Never add randomness or unordered iteration to it. Editing or reordering `NeighborLines` can change notes nobody has opened yet.
- What a person has seen is theirs, like reminders: `NSUbiquitousKeyValueStore` holds `neighbors.metOn.<key>` and `neighbors.opened.<key>`. Opened notes are also kept word for word in Application Support/Neighbors, so later edits to history don't rewrite them.
- `NeighborsManager.shared` builds the notes off the main thread and refreshes on saves, iCloud changes and timer changes. Today's note waits until the student's timer stops. A note counts as opened only once it's on screen.
- New neighbors arrive by number of days practiced (`Neighbor.arrival`). Notes never scold anyone for missing practice.
- **Tone:** most readers are children, so every note must sound fine coming from a stranger. Neighbors enjoy the music; they never spy, wait outside a door or window, ask a child to come over or keep a secret, or sound sinister. Even Mr. Pruitt's grumbling must be clearly affectionate and never put down the playing. A line that names another neighbor needs a `days` range starting after that neighbor's `arrival`, unless its author arrives later.
- All the art is drawn in code with `Canvas` (`NeighborsPen`, `NeighborCharacters`, `NeighborsBuilding`); there are no image files. Drawings are functions of `NeighborsMood`, and Reduce Motion holds them still.

### Games
Side menu → Games (`Views/Games/`) opens Mouse Choir, the Pitch Game and Name That Note. All are free and work without a student.
- **Pitch Game** (`PitchGame`): every question plays a first note to compare with, because naming a note on its own takes perfect pitch. Levels go from Higher or Lower to all 12 notes, and none is locked. Three Notes picks a new trio for every question and starts from its lowest note; the last two levels start from C. Mrs. Okafor hosts, unless The Neighbors is turned off.
- **Mouse Choir** (`MouseChoir`): the tune grows by one note each round, with two second chances. `ChoirMouse` also holds each mouse's look, used by the quartet in the building. The mice sing here even before they've moved into 4B, and when The Neighbors is off.
- **Name That Note** (`NoteGame`): name the note on the staff in treble, alto or bass clef. The clef starts as the one the student's instrument usually reads (`Clef.usual(for:)`) and is remembered per student, with separate best scores for each clef. Mr. Pruitt hosts. `StaffView` draws the staff and scales the clefs from Apple Symbols so they sit on their lines.
- The Pitch Game and Name That Note share their level rows, answers, Next button and results (`GameParts`).
- `GameSound` makes the notes in code (no sound files) and tunes them to `a4Frequency`. Call `stop()` when a game leaves the screen, so it releases the `.game` audio client.
- Best scores (`GameScores`) are kept per student in UserDefaults on the device, never in Core Data.
- Same tone as the Neighbors: a miss is met kindly, and a right answer is never taken away. At accessibility text sizes these two hide the portrait so the answers fit.

### Screen sizes (iPhone Duo, iPhone SE, iPad)
Layouts adapt to the space they measure, never to the device, idiom or orientation. The iPhone Duo's screens are 466×678 pt closed and 951×669 pt open or half open. The system puts its status bar, toolbar and tabs in a strip down the trailing edge, so the leading and trailing safe areas differ, and half open it moves sheets to the left half.
- Don't use the size class inside a sheet: it's compact even on the open screen. Measure with `onGeometryChange`. When measuring height, put `.frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)` before it, or content that doesn't fit reports its own height.
- `PracticeBarView` under 320 pt wide drops its title and shows only the time. `MetronomeSectionView` under 320 pt high puts the visualizer beside the controls, and the tuner tightens its spacing. The song wheel shrinks under 660 pt high.
- `AddNoteSheetCD` moves Save to the toolbar when the sketch is showing and the **window** is over 500 pt wide, because the full drawing palette covers the bottom button. It stays there after folding shut, since the palette stays open.
- `ListDetailView` (StudentDetailContainer/, iOS 26+) shows the Sessions and Songs lists beside the open item when it's at least 700 pt wide. The item always stays in the same `NavigationStack`; the side list is a second copy of the list that's hidden, not removed, when the phone folds. Sheets opened from the lists (Edit Song, Edit Session, The Neighbors) are presented by `StudentDetailNavigationView`: folding makes a sheet that a list or row presents start over. Don't replace it with `NavigationSplitView`, which closes and reopens the item's sheets when it collapses and loses unsaved text. The two copies share the search text through the container; anything else they both need goes there too. Rows in the side list are `SelectableRow`s.
- The open item can now be deleted from the list beside it, so session and song screens must cope with an object that has just been deleted (no `play.song!`).
- `NeighborsView`'s scene fills the horizontal safe area. Onboarding is at most 480 pt wide.
- The Live Activity uses smaller type when `isDynamicIslandLimitedInWidth` (iOS 27), since the Duo's island is only as wide as the camera.
- Folding resizes the running app. Keep state in the views and managers that hold it now, and don't swap whole view trees by size, which would lose the open session, sheets or typed text.

### Song filters
`SongFilters.shared(for: student)` (StudentSongsTab/) holds the piece type, Suzuki book, collection and archived filters. The Songs screen and the add-play song list both use it, so add new filters there. Archived songs are hidden unless Show Archived Songs is on.

### Song media
`AddMediaSheetCD` has no type picker: the type comes from what was chosen. `MediaLink` (Resources/) is the only place that recognizes YouTube, Spotify and Apple Music links; the sheet uses it to reject bad links and `MediaCellCD` uses it to play them. `PickedMedia` (Resources/) loads a photo or file and checks it opens before anything is saved. Create the `MediaReferenceCD` only at save time, never before an `await`. `AudioPreviewPlayer` and `VideoFilePlayer` play the chosen file before it's added; the Media tab plays saved videos through `SavedVideoPlayer`. Videos need a file on disk: always use `TemporaryFile`, which deletes itself, and never create one in a view's `body`. Stop players in `onDisappear`, not `deinit`, because `VideoPlayer` can keep its player alive for seconds after it's removed.

### Durations
Model **v4** adds `PracticeSessionCD.durationSeconds`. Always write durations with `setDuration(seconds:)`, which also keeps `durationMinutes` in sync for older app versions and stats. Read them with `totalSeconds`. **Before release:** deploy the CloudKit schema to Production so `durationSeconds` syncs.

### CloudKit zones and collections
Every record linked to a shared student must live in that student's share zone. A record whose related records span two zones makes `NSCloudKitMirroringDelegate` fail with "Object graph corruption … assigned to multiple zones" and **all** private-store sync stops. Model **v5** adds `CollectionCD.student`: always create collections with `CollectionCD.create(named:for:in:)`, which sets the student and assigns the student's store before the first save, and only offer a student's own collections in pickers. Never save a collection or any other student-owned object before it's linked to its student. `CollectionCD.assignOwnersToLegacyCollections(in:)` runs every launch to backfill older collections. Side menu → Manage Collections (`CollectionsListView(student:)`) deletes collections; songs are kept. **Before release:** deploy the CloudKit schema to Production so `CollectionCD.student` syncs.

## Release checklist
1. Deploy the CloudKit schema to Production (CloudKit Console). 1.5 needs models v4 to v6: `durationSeconds`, `CollectionCD.student` and the two practice goal fields.
2. Check that `Clef_Notes.entitlements` says Production for both iCloud and `aps-environment`, and that the app and widget versions match.
3. Update from the App Store version through TestFlight with real data. Everything must survive the model migrations, and What's New should appear, not onboarding.
4. Test sharing a student between two Apple Accounts.
5. On real devices, including an iPad: the games with sound, recording with the metronome on, and buying and restoring Pro.

## Patterns to follow
- Add/Edit sheets use local `@State` copies of fields, write back to Core Data only in the save action.
- `SaveButtonView` takes an optional `isDisabled:` parameter — always pass it when there's a required field (e.g., non-empty title).
- When creating a new Core Data object before showing a sheet (so the sheet has something to bind to), delete it on cancel if `note.objectID.isTemporaryID` — see `AddNoteSheetCD.swift`.
- Core Data save errors: use `do { try viewContext.save() } catch { print(...) }` — **never** `fatalError` in user-facing save paths.
- `SongCD.observeContext()` Combine sink: always guard `!self.isDeleted, !self.isFault` before accessing managed object properties.

## File layout
```
Clef Notes/
  Core Data/          — NSManagedObject subclasses
  Core Data Views/    — Views that take CD objects as input
  Views/
    Add_Sheets/       — New-object sheets
    Edit_Sheets/      — Edit-object sheets
    StudentDetailContainer/
    StudentSongsTab/
    StatsTab/
    SessionList/
    StudentNotes/
    Awards/
    PracticeHabits/   — Goal card, goal & reminder settings
    Neighbors/        — Clef Court: neighbors, their notes, the building and mailbox
    Games/            — Mouse Choir, the Pitch Game and Name That Note
  Main App/           — App/Scene/AppDelegate entry points
  Resources/          — Managers, helpers, shared components
  Theme System/       — AppTheme
  Shared/             — Files compiled into both the app and the widget extension
ClefNotesWidgets/     — Widget extension (practice progress and all-students widgets, practice timer Live Activity)
```

## Session history (what was done in the first big session)

### Bug fixes (PR #5, merged to main)
1. `Persistence.swift` — `privatePersistentStore` / `sharedPersistentStore` made optional; callers in `StudentCD` and `SceneDelegate` updated to guard
2. `DataExporter.swift` — replaced force-unwrap on optional URL with `guard let`
3. `SongCD.swift` — added `!self.isDeleted, !self.isFault` guard in Combine context observer
4. `RecordingMetadataSheetCD.swift` — `onDisappear` now explicitly invalidates timer before nil-ing `audioPlayer`
5. `AddSessionSheetCD.swift` — save button disabled when title is blank; instructor name trimmed before save
6. `AddNoteSheetCD.swift` — Cancel button deletes the note if `objectID.isTemporaryID` (fixes blank notes created on cancel)

### Pre-release cleanup (same PR)
- Deleted `MyPlayground.swift` (scratch file with test data)
- Removed ~20 verbose `print()` calls from `PitchTunerViewModel` including ones inside the per-frame pitch callback
- Removed debug `print()` calls from `SessionDetailViewCD` (subscription status on appear, "Metronome pressed")
- Removed bare `print(url)` / `print(request)` from `MediaCellCD`
- Replaced `fatalError` on Core Data save failure in `SideMenuView`, `AddStudentSheetView`, `AddSongSheetCD`, `StudentSongsTabViewCD`

### Archive fix (main, commit 3aa2e12)
- Added `SWIFT_OPTIMIZATION_LEVEL = "-Onone"` to Release config in `project.pbxproj` to work around Swift compiler inliner crash under WMO
