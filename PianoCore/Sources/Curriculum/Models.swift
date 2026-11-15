import Foundation
import MusicModel
import PracticeEngine
import Difficulty
import TheoryKit

public enum Track: String, Codable, Sendable, CaseIterable {
    case pianoTechnique, musicTheory
    public var title: String { self == .pianoTechnique ? "Piano technique & theory" : "Music theory" }
}

/// How far a piece of content has been checked. Nothing in this pack has been reviewed by a teacher.
public enum ReviewState: String, Codable, Sendable {
    case draft          // written, not yet checked against sources
    case crossChecked   // checked against references and by automated tests
    case published
}

public struct Skill: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var track: Track
    public var title: String
    public var prerequisites: [String]
}

public enum BlockType: String, Codable, Sendable {
    case text, keyboard, scale, chords, listen, exercise, generated, songLink, checklist
}

/// One piece of a lesson: some explanation, a picture, something to hear, or a question.
public struct LessonBlock: Codable, Hashable, Sendable {
    public var type: BlockType
    public var text: String?
    /// MIDI notes to light up on a keyboard picture.
    public var keys: [Int]?
    public var labels: [String]?
    public var scaleTonic: String?
    public var scaleType: ScaleType?
    public var hand: HandSelection?
    public var chords: [ChordSpec]?
    public var chordLabels: [String]?
    public var exercise: Exercise?
    public var generator: GeneratorSpec?
    public var songId: String?
    public var items: [String]?
}

public struct Lesson: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var summary: String
    public var minutes: Int
    public var skillIds: [String]
    public var reviewState: ReviewState
    public var sources: [String]?
    public var blocks: [LessonBlock]
}

public struct Unit: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var track: Track
    public var order: Int
    public var title: String
    public var summary: String
    public var lessons: [Lesson]
}

/// A bundled song with what the app knows about it.
public struct SongFile: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var level: Int
    /// Where the level comes from, such as a published syllabus grade. Nil means the level is the author's estimate.
    public var levelAnchor: String?
    public var about: String
    public var skillIds: [String]
    public var reviewState: ReviewState
    public var rights: String
    /// Phrase boundaries as [first, last] measure indexes. Nil lets the app split the piece itself.
    public var phrases: [[Int]]?
    /// Where the harmony changes, as [measure index, onset numerator, onset denominator] (onset in whole notes).
    /// Used to check pedal changes. Nil means the piece has no pedal feedback.
    public var chordChanges: [[Int]]?
    public var source: SongSource
}

public enum SongOrigin: String, Codable, Sendable { case bundled, imported }

/// A song ready to show in the library.
public struct SongEntry: Identifiable, Sendable {
    public var id: String
    public var origin: SongOrigin
    public var title: String
    public var composer: String
    public var level: Int
    public var levelIsEstimated: Bool
    public var about: String
    public var skillIds: [String]
    public var reviewState: ReviewState
    public var score: Score
    public var displayXML: String
    public var difficulty: DifficultyReport
    public var steps: [LearningStep]
    /// Where the harmony changes. Empty means no pedal feedback for this piece.
    public var chordChanges: [ScorePosition]
    /// Chord names worked out from the notes, in playing order (empty when none could be named).
    public var chordNames: [(position: ScorePosition, chord: ChordSpec)]
    /// Share of measures that must be nameable before chord names are shown for a piece.
    public static let chordNameCoverage = 0.75
    /// The notation with chord names printed above it.
    public var displayXMLWithChords: String

    public init(id: String, origin: SongOrigin, level: Int? = nil, about: String = "", skillIds: [String] = [],
                reviewState: ReviewState = .draft, score: Score, displayXML: String? = nil, phrases: [ClosedRange<Int>]? = nil,
                chordChanges: [ScorePosition] = []) {
        let report = DifficultyAnalyzer.analyze(score)
        self.id = id; self.origin = origin; self.title = score.title; self.composer = score.composer
        self.level = level ?? report.estimatedLevel
        self.levelIsEstimated = level == nil
        self.about = about; self.skillIds = skillIds; self.reviewState = reviewState
        self.score = score
        self.displayXML = displayXML ?? MusicXMLWriter.write(score)
        self.difficulty = report
        self.steps = LearningPath.generate(score: score, phrases: phrases, troubleSpots: report.hardestWindows)
        self.chordChanges = chordChanges
        var found = ChordFinder.labels(for: score)
        // A few scattered names confuse more than they help: show them only when most measures can be named.
        let namedMeasures = Set(found.keys.map { $0.measureIndex }).count
        let countable = score.measures.filter { !$0.isPickup }.count
        if countable == 0 || Double(namedMeasures) < SongEntry.chordNameCoverage * Double(countable) { found = [:] }
        self.chordNames = found.sorted { ($0.key.measureIndex, $0.key.onset) < ($1.key.measureIndex, $1.key.onset) }.map { (position: $0.key, chord: $0.value) }
        // Imported files keep their own notation; the printed names apply to the app's own engravings.
        self.displayXMLWithChords = origin == .bundled && !found.isEmpty
            ? MusicXMLWriter.write(score, harmonies: found.mapValues { $0.harmonyLabel })
            : self.displayXML
    }
}

/// Progress on one skill, with a simple spaced-review schedule.
public struct SkillProgress: Codable, Hashable, Sendable {
    public static let intervalsInDays = [1, 3, 7, 14, 30]
    public var skillId: String
    public var box: Int = 0
    public var correct: Int = 0
    public var incorrect: Int = 0
    public var nextReview: Date?

    public init(skillId: String) { self.skillId = skillId }

    public var isSecure: Bool { box >= 3 }

    public mutating func record(success: Bool, now: Date = Date()) {
        if success { correct += 1; box = min(box + 1, SkillProgress.intervalsInDays.count) }
        else { incorrect += 1; box = max(box - 1, 0) }
        let days = SkillProgress.intervalsInDays[max(0, min(box, SkillProgress.intervalsInDays.count) - 1)]
        nextReview = now.addingTimeInterval(Double(days) * 86_400)
    }
    public func isDue(now: Date = Date()) -> Bool { nextReview.map { $0 <= now } ?? false }
}

public struct LessonProgress: Codable, Hashable, Sendable {
    public var completed: Bool = false
    public var bestScore: Double = 0
    public var lastOpened: Date?
    public init() {}
}

/// How much the app helps while you find the notes in wait mode.
/// Research on motor learning suggests constant correction helps at first but can become a crutch,
/// and that learners who choose their own level of help often learn better. So it is the learner's choice.
public enum HelpLevel: String, Codable, Sendable, CaseIterable {
    case lots      // note names after the first wrong note, a message for every slip
    case some      // note names after three wrong notes (the original behaviour)
    case little    // no note names, no message per slip: the keyboard marks and the summary at the end

    public var title: String {
        switch self {
        case .lots: return "Lots of help"
        case .some: return "Some help"
        case .little: return "Little help"
        }
    }
    public var explanation: String {
        switch self {
        case .lots: return "Note names appear after the first wrong note, with a message for each slip. Good for a new piece."
        case .some: return "Note names appear after three wrong notes on the same chord."
        case .little: return "No note names and no message per slip: work it out, and read the summary at the end. Good once the notes are mostly known."
        }
    }
    /// Wrong notes on one chord before note names are shown. Never, for little help.
    public var hintAfterWrongNotes: Int {
        switch self {
        case .lots: return 1
        case .some: return 3
        case .little: return Int.max
        }
    }
    public var describesEachSlip: Bool { self != .little }
}

public struct AppSettings: Codable, Hashable, Sendable {
    public var strictChords = true
    public var calibrationOffsetMs = 0
    public var demoThroughPiano = true
    public var metronomeOn = true
    public var showNoteNames = false
    public var showChordNames = true
    public var accompanyOtherHand = true
    public var keyTouchNote = ""
    public var helpLevel: HelpLevel = .some
    public init() {}

    enum CodingKeys: String, CodingKey {
        case strictChords, calibrationOffsetMs, demoThroughPiano, metronomeOn, showNoteNames, accompanyOtherHand, keyTouchNote, helpLevel, showChordNames
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        strictChords = try c.decodeIfPresent(Bool.self, forKey: .strictChords) ?? d.strictChords
        calibrationOffsetMs = try c.decodeIfPresent(Int.self, forKey: .calibrationOffsetMs) ?? d.calibrationOffsetMs
        demoThroughPiano = try c.decodeIfPresent(Bool.self, forKey: .demoThroughPiano) ?? d.demoThroughPiano
        metronomeOn = try c.decodeIfPresent(Bool.self, forKey: .metronomeOn) ?? d.metronomeOn
        showNoteNames = try c.decodeIfPresent(Bool.self, forKey: .showNoteNames) ?? d.showNoteNames
        accompanyOtherHand = try c.decodeIfPresent(Bool.self, forKey: .accompanyOtherHand) ?? d.accompanyOtherHand
        keyTouchNote = try c.decodeIfPresent(String.self, forKey: .keyTouchNote) ?? d.keyTouchNote
        helpLevel = (try? c.decodeIfPresent(HelpLevel.self, forKey: .helpLevel)) ?? d.helpLevel
        showChordNames = try c.decodeIfPresent(Bool.self, forKey: .showChordNames) ?? d.showChordNames
    }
}

/// Everything the app remembers about the learner. Saved as one JSON file.
public struct AppProgress: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 1
    public var schemaVersion = AppProgress.currentSchemaVersion
    public var songs: [String: SongProgress] = [:]
    public var lessons: [String: LessonProgress] = [:]
    public var skills: [String: SkillProgress] = [:]
    public var settings = AppSettings()
    public var practiceSeconds: Double = 0
    public var techniqueHistory: [TechniqueSample] = []

    public init() {}

    enum CodingKeys: String, CodingKey { case schemaVersion, songs, lessons, skills, settings, practiceSeconds, techniqueHistory }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        songs = try c.decodeIfPresent([String: SongProgress].self, forKey: .songs) ?? [:]
        lessons = try c.decodeIfPresent([String: LessonProgress].self, forKey: .lessons) ?? [:]
        skills = try c.decodeIfPresent([String: SkillProgress].self, forKey: .skills) ?? [:]
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        practiceSeconds = try c.decodeIfPresent(Double.self, forKey: .practiceSeconds) ?? 0
        techniqueHistory = try c.decodeIfPresent([TechniqueSample].self, forKey: .techniqueHistory) ?? []
    }

    /// Clean-run ratio across every song, or nil before any graded attempt.
    public var overallCleanRunRatio: Double? {
        let graded = songs.values.reduce(0) { $0 + $1.gradedRuns }
        guard graded > 0 else { return nil }
        return Double(songs.values.reduce(0) { $0 + $1.cleanRuns }) / Double(graded)
    }

    /// Songs whose next-day or spaced review is due, soonest first.
    public func songsDueForReview(now: Date = Date()) -> [String] {
        songs.values.filter { $0.isReviewDue(now: now) }.sorted { ($0.nextReview ?? now, $0.songId) < ($1.nextReview ?? now, $1.songId) }.map { $0.songId }
    }

    public struct TechniqueSample: Codable, Hashable, Sendable {
        public var date: Date
        public var songId: String
        public var timingSpreadMs: Double?
        public var velocitySpread: Double?
        public var legatoShare: Double?
        public var handBalance: Double?
        public init(date: Date, songId: String, report: TechniqueReport) {
            self.date = date; self.songId = songId; timingSpreadMs = report.timingSpreadMs
            velocitySpread = report.velocitySpread; legatoShare = report.legatoShare; handBalance = report.handBalance
        }
    }

    public mutating func record(skills ids: [String], success: Bool, now: Date = Date()) {
        for id in ids {
            var p = skills[id] ?? SkillProgress(skillId: id)
            p.record(success: success, now: now)
            skills[id] = p
        }
    }
}

public enum ProgressStore {
    public enum ImportError: Error, Equatable, CustomStringConvertible {
        case notProgressFile
        case newerVersion(Int)
        public var description: String {
            switch self {
            case .notProgressFile: return "This file is not a Piano Tutor progress backup."
            case .newerVersion(let v): return "This backup was made by a newer version of the app (format \(v)). Update the app first."
            }
        }
    }

    static var decoder: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }
    static var encoder: JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .prettyPrinted]; return e }

    /// Reads a backup, refusing anything that is not a progress file this version understands.
    public static func decodeBackup(_ data: Data) throws -> AppProgress {
        // Older files may lack newer fields, but every real progress file has these two.
        struct Signature: Decodable { let schemaVersion: Int; let songs: [String: SongProgress] }
        guard (try? decoder.decode(Signature.self, from: data)) != nil,
              let progress = try? decoder.decode(AppProgress.self, from: data) else { throw ImportError.notProgressFile }
        guard progress.schemaVersion <= AppProgress.currentSchemaVersion else { throw ImportError.newerVersion(progress.schemaVersion) }
        return progress
    }

    public static func encodeBackup(_ progress: AppProgress) throws -> Data { try encoder.encode(progress) }

    public static func load(from url: URL) -> AppProgress {
        guard let data = try? Data(contentsOf: url) else { return AppProgress() }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        // A file that cannot be read is kept aside rather than overwritten.
        guard let progress = try? d.decode(AppProgress.self, from: data) else {
            try? data.write(to: url.appendingPathExtension("unreadable"))
            return AppProgress()
        }
        return progress
    }

    public static func save(_ progress: AppProgress, to url: URL) throws {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .prettyPrinted]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try e.encode(progress).write(to: url, options: .atomic)
    }
}

/// Keeps the most recent recordings of each song, so grading problems can be replayed and tolerances tuned.
public struct TraceStore: Sendable {
    public static let keepPerSong = 10
    public var folder: URL
    public init(folder: URL) { self.folder = folder }

    static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return f.string(from: date)
    }

    /// Saves a recording and removes the oldest ones beyond the limit for that song.
    @discardableResult
    public func save(_ trace: PerformanceTrace, songId: String, at date: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(songId)__\(TraceStore.stamp(date)).jsonl")
        try Data(try trace.jsonLines().utf8).write(to: url, options: .atomic)
        let old = files(songId: songId)
        if old.count > TraceStore.keepPerSong {
            for extra in old.prefix(old.count - TraceStore.keepPerSong) { try? FileManager.default.removeItem(at: extra) }
        }
        return url
    }

    /// Recordings for one song, oldest first.
    public func files(songId: String) -> [URL] {
        allFiles().filter { $0.lastPathComponent.hasPrefix("\(songId)__") }
    }

    /// Every recording, oldest first within each song.
    public func allFiles() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "jsonl" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}

/// Everything needed to tune grading for one piano, in one file the learner can send back.
public struct DiagnosticsBundle: Codable, Hashable, Sendable {
    public static let currentFormat = 1
    public struct Recording: Codable, Hashable, Sendable {
        public var fileName: String
        public var jsonLines: String
        public init(fileName: String, jsonLines: String) { self.fileName = fileName; self.jsonLines = jsonLines }
    }
    public var format = DiagnosticsBundle.currentFormat
    public var createdAt: Date
    public var appVersion: String
    public var device: String
    public var system: String
    public var midiInputs: [String]
    public var midiOutputs: [String]
    public var settings: AppSettings
    public var evaluatorVersion = Evaluator.version
    public var toleranceVersion = Tolerances.version
    public var recordings: [Recording]

    public init(createdAt: Date, appVersion: String, device: String, system: String, midiInputs: [String], midiOutputs: [String],
                settings: AppSettings, recordings: [Recording]) {
        self.createdAt = createdAt; self.appVersion = appVersion; self.device = device; self.system = system
        self.midiInputs = midiInputs; self.midiOutputs = midiOutputs; self.settings = settings; self.recordings = recordings
    }

    public static func collect(from store: TraceStore, createdAt: Date = Date(), appVersion: String, device: String, system: String,
                               midiInputs: [String], midiOutputs: [String], settings: AppSettings) -> DiagnosticsBundle {
        let recordings = store.allFiles().compactMap { url -> Recording? in
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            return Recording(fileName: url.lastPathComponent, jsonLines: text)
        }
        return DiagnosticsBundle(createdAt: createdAt, appVersion: appVersion, device: device, system: system,
                                 midiInputs: midiInputs, midiOutputs: midiOutputs, settings: settings, recordings: recordings)
    }

    public func encoded() throws -> Data { try ProgressStore.encoder.encode(self) }
    public static func decode(_ data: Data) throws -> DiagnosticsBundle { try ProgressStore.decoder.decode(DiagnosticsBundle.self, from: data) }
}
