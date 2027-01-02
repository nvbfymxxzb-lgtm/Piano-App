import Foundation
import SwiftUI
import UIKit
import PianoCore

/// A MusicXML file that has been read but not saved yet.
struct PendingImport: Identifiable {
    let id = UUID()
    var filename: String
    var data: Data
    var song: SongEntry
}

/// Everything the screens share: the song and lesson library, saved progress, the piano connection and sound.
final class AppModel: ObservableObject {
    let midi = MIDIManager()
    let sound = SoundPlayer()
    let pack: ContentPack
    private let importStore: ImportedSongStore
    private let progressURL: URL
    /// Saves recordings off the main thread (audit finding 11).
    private let recordings: RecordingWriter
    /// The recordings folder, once every recording handed over so far is written, so what is read here includes it.
    var traceStore: TraceStore { recordings.flush(); return recordings.store }
    private let supportFolder: URL

    @Published private(set) var songs: [SongEntry] = []
    @Published var progress: AppProgress { didSet { saveSoon() } }
    /// The keys held down right now. In their own small object, so a key press redraws only the few views that show
    /// held keys (welcome check, connection test, theory exercises), not every screen that observes the app (pre-audit S3).
    let held = HeldKeys()
    var heldNotes: Set<Int> { held.notes }
    /// While a piano is connected the iPad does not dim and lock: the learner plays without touching the screen,
    /// so the usual auto-lock would turn it off mid-piece. Unplugged, the normal auto-lock comes back.
    @Published private(set) var isPianoConnected = false {
        didSet { UIApplication.shared.isIdleTimerDisabled = isPianoConnected }
    }
    @Published var importError: String?
    /// A short confirmation, such as a song that was just imported.
    @Published var notice: String?
    /// A save that failed. Shown once; the session carries on.
    @Published var saveProblem: String?
    /// Said once at launch when the progress file was damaged, whole or in part (audit finding 13).
    @Published var loadProblem: String?

    /// The practice screen sets this to receive every message with its exact time.
    var practiceHandler: ((MIDIDecoder.Message, Int64) -> Void)?
    var practiceConnectionHandler: ((Bool) -> Void)?
    private var active = ActiveNotes()
    /// How long the learner has been playing without a pause: in memory only (`TimeAtPiano`).
    private var atPiano = TimeAtPiano()
    /// Said once, on the last page of a lesson.
    var needsRest: Bool { atPiano.needsRest(at: Date()) }
    /// Read between takes only. This also sees a pedal pressed before opening practice.
    var readyForCountIn: Bool { active.held.isEmpty && !active.pedalDown }
    private var saveScheduled = false

    init() {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let root = support.appendingPathComponent("PianoTutor", isDirectory: true)
        progressURL = root.appendingPathComponent("progress.json")
        recordings = RecordingWriter(store: TraceStore(folder: root.appendingPathComponent("recordings", isDirectory: true)))
        supportFolder = root
        importStore = ImportedSongStore(folder: root.appendingPathComponent("imported", isDirectory: true))
        pack = ContentPack.loadBundled()
        let loaded = ProgressStore.load(from: progressURL)
        progress = loaded.progress
        loadProblem = loaded.message
        reloadSongs()
        isPianoConnected = midi.isConnected

        midi.onMessage = { [weak self] message, timeUs in self?.receive(message, timeUs: timeUs) }
        midi.onConnectionChange = { [weak self] connected in self?.connectionChanged(connected) }
        if LaunchScreen.simulatedPiano {
            // Scripted runs start from empty progress so the cloud build can check exactly what one run saved.
            isPianoConnected = true
            // `by-heart-again` reads what the run before it saved, after the app was started again.
            // So does `lead-again`, a lesson left in the middle.
            if LaunchScreen.autoPlay != "by-heart-again", LaunchScreen.autoPlay?.hasPrefix("lead-again") != true { progress = AppProgress() }
            reloadChordSongs()
            // Recordings live in their own folder, so clear it too: each scripted run counts only its own.
            try? FileManager.default.removeItem(at: root.appendingPathComponent("recordings", isDirectory: true))
            try? FileManager.default.removeItem(at: AppModel.autoPlayResultURL)
        }
        if LaunchScreen.songsFull {
            let sample = LaunchScreen.fullSongs(songs)
            songs = ContentPack.ranked(sample.songs)
            progress = sample.progress
        }
        if LaunchScreen.learnSample { progress = LaunchScreen.learnProgress(pack) }
        UIApplication.shared.isIdleTimerDisabled = isPianoConnected   // didSet does not run inside init
        if LaunchScreen.longAtPiano { for minutes in stride(from: 24.0, through: 0, by: -4) { atPiano.played(at: Date().addingTimeInterval(-60 * minutes)) } }
        if let guide = LaunchScreen.handGuide {
            progress.settings.handGuide = guide
        }
        if let hints = LaunchScreen.handHints {
            progress.settings.handHints = hints
        }
        if let noted = LaunchScreen.noted {
            progress.notedSpots = noted == "three" ? NotedSpot.madeUp(songs).map(KeptSpot.init) : []
        }
    }

    /// Where a scripted run writes what it saved, for the cloud build to check.
    static var autoPlayResultURL: URL {
        (FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("autoplay-result.json")
    }

    func writeAutoPlayResult(_ fields: [String: Any]) {
        guard LaunchScreen.autoPlay != nil else { return }
        var fields = fields
        if LaunchScreen.flag == "run" { fields.merge(scriptedNote) { mine, _ in mine } }
        guard let data = try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys]) else { return }
        try? data.write(to: AppModel.autoPlayResultURL, options: .atomic)
    }

    /// The route events are tagged with: Bluetooth or USB when the driver says so, otherwise not identified.
    var inputSource: InputSource { LaunchScreen.simulatedPiano ? .virtual : midi.route }

    /// The sustain pedal is down now, as far as the messages from the piano say. Up again when the piano disconnects.
    var pedalIsDown: Bool { active.pedalDown }

    /// Every message from the piano arrives here, whether from Core MIDI or the simulated piano used by the cloud build.
    func receive(_ message: MIDIDecoder.Message, timeUs: Int64) {
        active.apply(PerformanceEvent(seq: 0, type: message.type, pitch: message.pitch, velocity: message.velocity, pedalValue: message.pedalValue, timeUs: timeUs))
        if held.notes != active.held { held.notes = active.held }
        if message.type == .noteOn { atPiano.played(at: Date()) }
        practiceHandler?(message, timeUs)
    }

    func connectionChanged(_ connected: Bool) {
        isPianoConnected = connected
        if !connected {
            active.apply(PerformanceEvent(seq: 0, type: .disconnect, timeUs: Clock.nowUs))
            held.notes = []
        }
        practiceConnectionHandler?(connected)
    }

    // MARK: Songs

    /// Songs made from chords, ready for the library, by id and title: only a changed one is made again.
    private var chordEntries: [String: SongEntry] = [:]

    private func reloadSongs() {
        songs = ContentPack.ranked(pack.songs + importStore.loadAll() + loadChordSongs())
    }

    /// Only the songs made from chords again, after one was added, changed or deleted.
    private func reloadChordSongs() {
        songs = ContentPack.ranked(songs.filter { $0.origin != .chords } + loadChordSongs())
    }

    private func loadChordSongs() -> [SongEntry] {
        func key(_ song: ChordSong) -> String { "\(song.entryId ?? "")|\(song.title)" }
        let finished = progress.chordSongs.values.filter(\.isFinished)
        let missing = finished.filter { chordEntries[key($0)] == nil }
        // Side by side on the processor's cores, so that opening the app with thirty of them is not slower to see.
        var made = [SongEntry?](repeating: nil, count: missing.count)
        made.withUnsafeMutableBufferPointer { buffer in
            let places = buffer
            DispatchQueue.concurrentPerform(iterations: missing.count) { i in places[i] = missing[i].entry() }
        }
        for (song, entry) in zip(missing, made) { chordEntries[key(song)] = entry }
        let wanted = Set(finished.map(key))
        chordEntries = chordEntries.filter { wanted.contains($0.key) }
        return finished.compactMap { chordEntries[key($0)] }
    }

    func songs(level: Int) -> [SongEntry] { songs.filter { $0.level == level } }
    /// A song made from chords gets another id when its notes change: a page still open on the earlier one finds it here.
    func song(_ id: String) -> SongEntry? {
        songs.first { $0.id == id } ?? ChordSong.songId(of: id).flatMap { own in songs.first { ChordSong.songId(of: $0.id) == own } }
    }

    // MARK: Songs made from chords

    /// What the song was made from. Nil for every other song.
    func chordSong(_ song: SongEntry) -> ChordSong? {
        guard song.origin == .chords, let id = ChordSong.songId(of: song.id) else { return nil }
        return progress.chordSongs[id]
    }

    /// The learner's level, as the Songs page has it, for the way of playing that fits.
    var learnerLevel: Int { SongShelves.level(songs: songs, progress: progress) }

    /// Keeps what the making page holds while it is typed.
    func keepChordDraft(_ id: String, _ sheet: ChordSheet) {
        var p = progress
        p.keepChordDraft(id, sheet)
        if p.chordSongs[id] != progress.chordSongs[id] { progress = p }
    }

    /// Saves a song made from chords and puts it on its shelf. Returns its id in the library, or nil when the chords are not ready.
    @discardableResult
    func finishChordSong(_ id: String, sheet: ChordSheet, way: ChordWay) -> String? {
        var p = progress
        guard let entry = p.finishChordSong(id, sheet: sheet, way: way) else { return nil }
        progress = p
        reloadChordSongs()
        return entry
    }

    /// The saved song played another way, from its page.
    func playChordSong(_ id: String, way: ChordWay) {
        var p = progress
        guard p.playChordSong(id, way: way) != nil else { return }
        progress = p
        reloadChordSongs()
    }

    func deleteChordSong(_ id: String) {
        progress.deleteChordSong(id)
        reloadChordSongs()
    }

    /// Plays some bars on the piano or the iPad, for "Listen" and the ways of playing. `silence()` stops it. Calls `ended` when it is over.
    func play(_ score: Score, ended: @escaping () -> Void) {
        silence()
        let timeline = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        var end = 0.0
        for note in timeline.attacks {
            let start = 0.1 + Double(note.timeUs) / 1_000_000, length = Double(note.durationUs) / 1_000_000 * 0.94
            // The low notes a little softer, so the chords are heard over them.
            scheduleDemo(after: start) { self.noteOn(note.midi, velocity: note.hand == .left ? 62 : 70) }
            scheduleDemo(after: start + length) { self.noteOff(note.midi) }
            end = max(end, start + length)
        }
        scheduleDemo(after: end + 0.05, ended)
    }

    /// Reads a file and builds the song the import screen shows. Nothing is saved until `commitImport`.
    func makeImportPreview(from url: URL) throws -> PendingImport {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let filename = url.lastPathComponent
        let result = try ScoreImporter.importFile(data: data, filename: filename)
        let song = SongEntry(id: "preview", origin: .imported, about: "Imported from \(filename).", score: result.score, displayXML: result.displayXML)
        return PendingImport(filename: filename, data: data, song: song)
    }

    func commitImport(_ preview: PendingImport) throws {
        let song = try importStore.add(data: preview.data, filename: preview.filename)
        reloadSongs()
        notice = "Added \(song.title). It is on the shelf \u{201C}\(SongShelves.ownTitle)\u{201D}, at the end of the Songs page."
    }

    func importSong(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let song = try importStore.add(data: data, filename: url.lastPathComponent)
            reloadSongs()
            notice = "Added \(song.title). It is on the shelf \u{201C}\(SongShelves.ownTitle)\u{201D}, at the end of the Songs page."
        } catch let error as ScoreImportError {
            importError = error.description
        } catch {
            importError = "The file could not be read."
        }
    }

    func deleteSong(_ song: SongEntry) {
        if song.origin == .chords, let id = ChordSong.songId(of: song.id) { return deleteChordSong(id) }
        guard song.origin == .imported else { return }
        importStore.delete(id: song.id)
        progress.songs[song.id] = nil
        reloadSongs()
    }

    func songProgress(_ id: String) -> SongProgress { progress.songs[id] ?? SongProgress(songId: id) }

    // MARK: Sound out

    var playsThroughPiano: Bool { progress.settings.demoThroughPiano && midi.canSend }

    func noteOn(_ note: Int, velocity: Int = 70) {
        if playsThroughPiano { midi.noteOn(note, velocity: velocity) } else { sound.noteOn(note, velocity: velocity) }
    }
    func noteOff(_ note: Int) {
        if playsThroughPiano { midi.noteOff(note) } else { sound.noteOff(note) }
    }
    /// Stops all sound and cancels any demonstration notes still scheduled, so nothing plays after leaving a screen.
    func silence() {
        demos.cancel()
        midi.allNotesOff()
        sound.silence()
    }

    private var demos = DemoSchedule()

    /// Runs `action` after `seconds`, unless `silence()` is called first.
    func scheduleDemo(after seconds: Double, _ action: @escaping () -> Void) {
        let token = demos.token
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.demos.isCurrent(token) else { return }
            action()
        }
    }

    /// Plays notes one after another and then together, for listening exercises.
    func playNotes(_ notes: [Int], together: Bool, gap: Double = 0.55) {
        var delay = 0.0
        if !together || notes.count > 1 {
            for note in notes where !together {
                scheduleDemo(after: delay) { self.noteOn(note) }
                scheduleDemo(after: delay + gap * 0.9) { self.noteOff(note) }
                delay += gap
            }
        }
        scheduleDemo(after: delay) { for note in notes { self.noteOn(note) } }
        scheduleDemo(after: delay + 1.2) { for note in notes { self.noteOff(note) } }
    }

    // MARK: Progress

    /// Saves an attempt. Returns a note about the next-day review when this run scheduled one.
    @discardableResult
    func recordAttempt(song: SongEntry, step: LearningStep?, report: AttemptReport, context: RunContext?, technique: TechniqueReport?,
                       seconds: Double, trace: TraceDraft) -> String? {
        var p = songProgress(song.id)
        let now = Date()
        // A chorus played where it comes back is the one chorus the steps teach (songs made from chords only).
        var counted = report
        counted.troubleMeasures = song.whereTaught(report.troubleMeasures)
        p.record(counted, context: context.map(song.whereTaught), now: now, phrases: song.phrases)
        if let step, report.result == .pass { p.completedSteps.insert(step.id) }
        let wholePiece = trace.passage == song.score.wholePassage
        if report.result == .pass, report.mode == .rhythm, wholePiece {
            p.bestFullTempoPercent = max(p.bestFullTempoPercent, trace.tempoPercent)
        }
        // A run of the whole piece, both hands, in time, at full speed, starts or advances the review schedule.
        var note: String? = nil
        let fullRun = report.mode == .rhythm && wholePiece && trace.hand == .both && trace.tempoPercent >= 100
        if fullRun && report.result.isGraded {
            let wasDue = p.isReviewDue(now: now)
            let firstTime = p.reviewBox == 0
            p.recordFullRun(passed: report.result == .pass, clean: report.mistakeCount == 0, now: now)
            if report.result == .pass && firstTime {
                note = "Come back tomorrow and play it once more. Pieces often feel easier after a night's sleep, and the app will remind you."
            } else if report.result == .pass && wasDue, let when = p.nextReviewText(now: now) {
                note = report.mistakeCount == 0
                    ? "Review done. The next check is \(when)."
                    : "Review passed, with \(report.mistakeCount) slip\(report.mistakeCount == 1 ? "" : "s"), so the gap stays the same: the next check is \(when). A run with no mistakes spaces it further out."
            } else if report.result == .fail && wasDue, let when = p.nextReviewText(now: now) {
                note = "This one slipped a little since last time, which is normal. It will come back for review \(when)."
            }
        }
        progress.songs[song.id] = p
        progress.recordPracticeTime(seconds: seconds, gradedRun: report.result.isGraded, now: now)
        if report.result.isGraded, !song.skillIds.isEmpty, step?.kind == .wholeFull || step?.kind == .perform {
            progress.record(skills: song.skillIds, success: report.result == .pass)
        }
        if let technique, report.result == .pass, technique.timingSpreadMs != nil {
            progress.techniqueHistory.append(.init(date: now, songId: song.id, report: technique))
            if progress.techniqueHistory.count > 500 { progress.techniqueHistory.removeFirst(progress.techniqueHistory.count - 500) }
        }
        // Keep recent performances so grading can be checked and tuned later (Settings → Export diagnostics).
        // Recordings the learner flagged as graded wrongly are never pruned.
        saveRecording(trace, songId: song.id, at: now, result: report.result, sayIfItFails: true)
        return note
    }

    /// Hands the recording to the background writer. Its file name is known now, so the result card can point at it
    /// (to flag its grade) while it is still being written; if the save fails, the card stops pointing at it.
    private func saveRecording(_ trace: TraceDraft, songId: String, storeName: String? = nil, at date: Date, result: AttemptResult,
                               sayIfItFails: Bool) {
        let name = storeName ?? songId
        let file = TraceStore.fileName(songId: name, at: date)
        let last = LastRecording(songId: songId, file: file, result: result)
        lastRecording = last
        recordings.save(trace, songId: name, at: date, protecting: Set(progress.gradeFeedback.map { $0.traceFile })) { [weak self] error in
            guard let self, let error else { return }
            if self.lastRecording == last { self.lastRecording = nil }
            if sayIfItFails { self.saveProblem = "This run was graded, but its recording could not be saved: \(error.localizedDescription)" }
        }
    }

    struct LastRecording: Equatable { let songId: String; let file: String; let result: AttemptResult }
    /// The recording of the most recent graded run, so the learner can say its grade seemed wrong.
    @Published private(set) var lastRecording: LastRecording?

    /// Marks the last run's grade as seeming wrong. Stays on this iPad; it is only shared inside a diagnostics export.
    func flagLastGrade(note: String) {
        guard let r = lastRecording else { return }
        progress.recordFeedback(GradeFeedback(date: Date(), songId: r.songId, traceFile: r.file, result: r.result, note: note))
    }

    func isFlagged(_ file: String) -> Bool { progress.gradeFeedback.contains { $0.traceFile == file } }

    /// Songs due for their next-day or spaced review today.
    var songsDueForReview: [SongEntry] { progress.songsDueForReview().compactMap { song($0) } }

    // MARK: Easier ways in

    /// Easier versions worked out so far, one entry per song (nil: not eligible). Not published: filled on first use.
    private var easierCache: [String: EasierVersions?] = [:]

    /// The easier ways into a song, worked out once and then cached. Nil when the setting is off (nothing is worked
    /// out then), for imported songs, and for songs that are not eligible.
    /// Works it out on the spot: only for the `-uiScreen practice:<id>@easy1` launch option. Pages use `loadEasierVersions`.
    func easierVersions(for song: SongEntry) -> EasierVersions? {
        guard progress.settings.easierWaysIn, song.origin == .bundled, EasierVersions.candidateIds.contains(song.id) else { return nil }
        if let cached = easierCache[song.id] { return cached }
        let made = EasierVersions.make(for: song)
        easierCache[song.id] = made
        return made
    }

    /// The same, for the song page: from the cache at once, or worked out off the main thread the first time and
    /// handed back on the main thread. Calls back with nil (and works nothing out) when the setting is off or the song
    /// is not a candidate.
    func loadEasierVersions(for song: SongEntry, completion: @escaping (EasierVersions?) -> Void) {
        guard progress.settings.easierWaysIn, song.origin == .bundled, EasierVersions.candidateIds.contains(song.id) else {
            completion(nil)
            return
        }
        if let cached = easierCache[song.id] { completion(cached); return }
        DispatchQueue.global(qos: .userInitiated).async {
            let made = EasierVersions.make(for: song)
            DispatchQueue.main.async { [weak self] in
                self?.easierCache[song.id] = made
                completion(made)
            }
        }
    }

    /// Saves a run of an easier step. A pass of the step as set ticks it; nothing else in the progress changes.
    /// The recording is kept under its own name, so it never pushes out the song's ordinary recordings.
    /// Returns true when this run ticked the step for the first time.
    @discardableResult
    func recordEasierAttempt(song: SongEntry, step: EasierStep, report: AttemptReport, credited: Bool, trace: TraceDraft) -> Bool {
        var newlyDone = false
        if credited && report.result == .pass && !(progress.easierStepsDone[song.id]?.contains(step.id) ?? false) {
            progress.markEasierStepDone(songId: song.id, stepId: step.id)
            newlyDone = true
        }
        saveRecording(trace, songId: song.id, storeName: "\(song.id).easier", at: Date(), result: report.result, sayIfItFails: false)
        return newlyDone
    }

    func markStepDone(song: SongEntry, step: LearningStep) {
        var p = songProgress(song.id)
        p.completedSteps.insert(step.id)
        p.lastPracticed = Date()
        progress.songs[song.id] = p
    }

    func rate(song: SongEntry, rating: Int) {
        var p = songProgress(song.id)
        p.userRating = rating
        progress.songs[song.id] = p
    }

    /// Marks a lesson opened.
    func lessonViewed(_ lesson: Lesson) {
        var p = progress.lessons[lesson.id] ?? LessonProgress()
        if p.firstViewed == nil { p.firstViewed = Date() }
        p.lastOpened = Date()
        progress.lessons[lesson.id] = p
    }

    /// Saves where the learner is in a lesson. Completion and skill credit follow the core rules (review R2):
    /// only a complete set of answers given since the last credit counts towards skills.
    @discardableResult
    func saveLesson(_ lesson: Lesson, results: [Int: TaskResult], checklistsDone: Set<Int>) -> LessonScoring.Outcome {
        progress.saveLesson(lesson, results: results, checklistsDone: checklistsDone).outcome
    }

    // MARK: Things noted (docs/SOMETHING-OFF.md)

    /// Notes made during a run. Kept here, not published, until the run is over: setting `progress` redraws the screens
    /// that observe the app and starts a save of all of it.
    private var newNotes: [KeptSpot] = []
    /// Words said about a note that is still being written out.
    private var earlyWords: [String: (about: NotedSpot.About?, words: String)] = [:]

    /// A note, written out by now. `running`: a run is going on, whose end keeps it (`keepNotes`).
    func noted(_ spot: KeptSpot, running: Bool) {
        var spot = spot
        if let said = earlyWords.removeValue(forKey: spot.id) { spot.about = said.about; spot.words = said.words }
        newNotes.append(spot)
        if !running { keepNotes() }
    }

    /// Puts the notes of a run with the rest: with the run's own save, at Stop, on leaving the screen and when the app is
    /// switched away from. Nothing happens when there are none.
    func keepNotes() {
        guard !newNotes.isEmpty else { return }
        let notes = newNotes
        newNotes = []
        progress.keep(notes)
    }

    func say(_ about: NotedSpot.About?, _ words: String, ofNote id: String) {
        if let i = progress.notedSpots.firstIndex(where: { $0.id == id }) {
            guard progress.notedSpots[i].about != about || progress.notedSpots[i].words != words else { return }
            var note = progress.notedSpots[i]
            note.about = about; note.words = words
            progress.notedSpots[i] = note
        } else if let i = newNotes.firstIndex(where: { $0.id == id }) {
            newNotes[i].about = about; newNotes[i].words = words
        } else {
            earlyWords[id] = (about, words)
        }
    }

    /// A note without a spot, written in the list. Nothing typed, nothing kept.
    func writeNote(_ words: String, id: String) {
        guard !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if progress.notedSpots.contains(where: { $0.id == id }) { return say(nil, words, ofNote: id) }
        progress.keep([KeptSpot(NotedSpot(id: id, date: Date(), app: AppModel.version, words: words))])
    }

    func deleteNote(_ id: String) { progress.notedSpots.removeAll { $0.id == id } }

    func makeNotedText(_ text: String) throws -> URL {
        let stamp = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PianoTutor-noted-\(stamp).txt")
        try Data(text.utf8).write(to: url, options: .atomic)
        return url
    }

    /// Which copy of the code this app was made from, for the notes.
    static let version = NotedSpot.version(versionFile)
    /// When that code was finished, for the last line of Settings; nil in a copy GitHub did not pack.
    static let versionDate = NotedSpot.versionDate(versionFile)
    private static let versionFile = Bundle.main.url(forResource: "version", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }

    /// What a scripted run says of the flag it tapped (`-uiFlag run`): in which phase, and what the note holds.
    var flagTappedIn = ""
    private var scriptedNote: [String: Any] {
        let last = progress.notedSpots.last?.spot
        return ["flagTappedIn": flagTappedIn, "noted": progress.notedSpots.count, "notedMoments": last?.moments.count ?? 0,
                "notedKeys": last?.keys.count ?? 0, "notedHidden": last?.last?.hidden ?? false, "notedNotes": last?.last?.notes.count ?? 0,
                "notedVersion": last?.app ?? ""]
    }

    // MARK: Backups and diagnostics

    /// Writes a copy of all progress to a file that can be saved or sent with the share sheet.
    func makeProgressBackup() throws -> URL {
        let stamp = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PianoTutor-progress-\(stamp).json")
        try ProgressStore.encodeBackup(progress).write(to: url, options: .atomic)
        return url
    }

    /// Reads a backup without changing anything yet.
    func readProgressBackup(from url: URL) throws -> (progress: AppProgress, lost: [String]) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try ProgressStore.readBackup(Data(contentsOf: url))
    }

    /// Songs made from chords that are here and not in the backup stay (`AppProgress.restored`).
    func replaceProgress(with backup: AppProgress) {
        progress = backup.restored(over: progress)
        reloadChordSongs()
    }

    /// Recent recordings, calibration and piano details, in one file to send for grading to be tuned.
    func makeDiagnostics() throws -> URL {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        var system = utsname()
        uname(&system)
        let machine = withUnsafeBytes(of: &system.machine) { raw in String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self) }
        let bundle = DiagnosticsBundle.collect(from: traceStore, appVersion: version, device: "\(UIDevice.current.model) (\(machine))",
                                               system: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
                                               midiInputs: midi.sourceNames, midiOutputs: midi.destinationNames, settings: progress.settings,
                                               feedback: progress.gradeFeedback)
        let stamp = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PianoTutor-diagnostics-\(stamp).json")
        try bundle.encoded().write(to: url, options: .atomic)
        return url
    }

    var recordingCount: Int { traceStore.allFiles().count }

    /// Settings → "Reset all progress": the settings stay, the timing correction among them (`AppProgress.resetKeepingSettings`).
    func resetProgress() { progress.resetKeepingSettings() }

    /// Writes progress at once. Called when the app leaves the screen, because iOS may close it before
    /// the half-second save below runs (audit, 30 November). A save still pending afterwards just writes the same again.
    func saveNow() {
        recordings.flush()
        keepNotes()
        guard !LaunchScreen.songsFull, !LaunchScreen.learnSample else { return }   // Made-up progress for a screenshot is never saved.
        do { try ProgressStore.save(progress, to: progressURL) }
        catch { saveProblem = "Your progress could not be saved just now (\(error.localizedDescription)). The app will try again after your next change." }
    }

    private func saveSoon() {
        guard !saveScheduled, !LaunchScreen.songsFull, !LaunchScreen.learnSample else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            self.saveScheduled = false
            do { try ProgressStore.save(self.progress, to: self.progressURL) }
            catch { self.saveProblem = "Your progress could not be saved just now (\(error.localizedDescription)). The app will try again after your next change." }
        }
    }

    var tolerances: Tolerances {
        var t = Tolerances()
        t.strictChords = progress.settings.strictChords
        t.calibrationOffsetUs = Int64(progress.settings.calibrationOffsetMs) * 1000
        t.hintAfterWrongNotes = progress.settings.helpLevel.hintAfterWrongNotes
        return t
    }
}

/// The keys held down right now, published on their own (see `AppModel.held`).
final class HeldKeys: ObservableObject {
    @Published fileprivate(set) var notes: Set<Int> = []
}
