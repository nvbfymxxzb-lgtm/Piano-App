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
    /// A short passage of a real song to play, in wait, in-time or rhythm-only practice (review T11).
    case phrase
}

/// How a phrase block is practised. `rhythmOnly` taps the rhythm on any key; pitch is ignored.
public enum PhraseMode: String, Codable, Sendable { case wait, rhythm, rhythmOnly }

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
    /// For phrase blocks: [first, last] measure indexes, the way to practise, and the tempo for in-time modes.
    public var measures: [Int]?
    public var phraseMode: PhraseMode?
    public var tempoPercent: Int?
    /// For a phrase block with its own few measures to play (a left-hand pattern, say) in place of a song's.
    public var notation: SongSource?
    /// Optional for existing patterns. An explicit empty intent leaves touch, dynamics
    /// and melody to the learner, e.g. a short bass against a joined tune.
    public var patternLevel: Int?
    public var patternIntent: MusicalIntent?
    /// For the Listen button alone: how loud each moment of a hand is, "right" and "left". Nil: as every song.
    public var loudness: [String: [Int]]?

    /// A phrase block's own measures as a song to practise, or nil for a block that plays a song's measures.
    public var inlineSong: SongEntry? {
        guard let notation, let score = try? TinyNotation.parse(notation) else { return nil }
        let slug = notation.title.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        return SongEntry(id: "lesson-pattern-\(slug)", origin: .bundled, level: patternLevel ?? 1, score: score,
                         intent: patternIntent ?? MusicalIntent(melody: hand == .left ? .left : .right, touch: .legato, dynamics: .even))
    }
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

/// Where a bundled arrangement comes from and what has been checked (review T13). Only a named musician's sign-off
/// earns a "checked" badge; automated tests show the file is consistent, not that it matches a source.
public struct SongProvenance: Codable, Hashable, Sendable {
    public enum CheckState: String, Codable, Hashable, Sendable { case pending, checked, needsChange }
    /// The checks a teacher or musician makes against the reference edition.
    public static let checkNames = ["pitches", "rhythm", "bass", "accidentals", "repeats", "ties", "phrases", "physicalSpans"]

    public var melodySource: String
    /// The edition the arrangement is checked against. Nil until one is chosen.
    public var referenceEdition: String?
    /// How the app's measures line up with the reference edition. Nil until checked against one.
    public var measureMap: String?
    public var arrangementChanges: [String]
    public var checks: [String: CheckState]
    public var signedOffBy: String?
    public var signedOffOn: String?

    /// True only with a sign-off and every check marked checked.
    public var isChecked: Bool {
        signedOffBy?.isEmpty == false && referenceEdition != nil
            && SongProvenance.checkNames.allSatisfy { checks[$0] == .checked }
    }
    public var pendingChecks: [String] { SongProvenance.checkNames.filter { checks[$0] != .checked } }
}

/// The kind of music a bundled piece is, for the song list's style filter.
public enum SongStyle: String, Codable, CaseIterable, Hashable, Sendable {
    case classical, folk, jazz, pop, rock

    /// The filter's name for it.
    public var title: String {
        switch self {
        case .classical: return "Classical"
        case .folk: return "Folk & hymns"
        case .jazz: return "Ragtime & jazz"
        case .pop: return "Pop & film"
        case .rock: return "Rock & blues"
        }
    }
}

/// A bundled song with what the app knows about it.
public struct SongFile: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var level: Int
    /// The kind of music, for the style filter. Every bundled song has one (`ContentPack.validate`).
    public var style: SongStyle?
    /// Where the level comes from, such as a published syllabus grade. Nil means the level is the author's estimate.
    public var levelAnchor: String?
    /// The level the hand lines, the hard parts and the drafted fingers (`tools/build_songs.py`) are made for, when it is
    /// not `level` (`SongEntry.hintLevel`). Nil for nearly every song.
    public var hintLevel: Int?
    public var about: String
    public var skillIds: [String]
    public var reviewState: ReviewState
    public var rights: String
    /// Phrase boundaries as [first, last] measure indexes. Nil lets the app split the piece itself.
    public var phrases: [[Int]]?
    /// Where the harmony changes, as [measure index, onset numerator, onset denominator] (onset in whole notes).
    /// Used to check pedal changes. Nil means the piece has no pedal feedback.
    public var chordChanges: [[Int]]?
    /// What the pedal should do at each chord change, parallel to `chordChanges`
    /// ("clearAndRepedal", "releaseOnly", "holdThrough", "unknown"). Nil means clear-and-repedal at every change.
    public var pedalTasks: [String]?
    /// Melody hand, touch and dynamics as the arranger intends them. Nil fields are unknown and not graded.
    public var intent: MusicalIntent?
    public var provenance: SongProvenance?
    /// The song as compact notation. Nil when the song comes from a MusicXML file (`scoreFile`).
    public var source: SongSource?
    /// A MusicXML file in the bundled `scores` folder. Used for pieces converted from a published score.
    public var scoreFile: String?
}

public enum SongOrigin: String, Codable, Sendable {
    case bundled, imported
    /// Made by the app from chords the learner typed (`ChordSong`).
    case chords

    /// The learner's own song, not one of the app's: it can be deleted, and it is never suggested to anyone.
    public var isOwn: Bool { self != .bundled }
}

/// A song ready to show in the library.
public struct SongEntry: Identifiable, Sendable {
    public var id: String
    public var origin: SongOrigin
    public var title: String
    public var composer: String
    public var level: Int
    public var levelIsEstimated: Bool
    /// The song file's own level for the hand lines and hard parts. Nil: they go by `level`.
    public internal(set) var ownHintLevel: Int?
    /// The level that decides which hand changes are said as moves (`HandPlaces.Rules`) and which hard parts are picked
    /// (`HardParts.plan`). A few songs whose level moved on 30 December 2026 keep what they had.
    public var hintLevel: Int { ownHintLevel ?? level }
    public var about: String
    public var skillIds: [String]
    /// The kind of music, for the style filter. Nil for a learner's own file.
    public var style: SongStyle?
    public var reviewState: ReviewState
    public var score: Score
    public var displayXML: String
    public var difficulty: DifficultyReport
    public var steps: [LearningStep]
    /// The phrases the steps are built on, as measure ranges in order.
    public var phrases: [ClosedRange<Int>]
    /// Where the harmony changes. Empty means no pedal feedback for this piece.
    public var chordChanges: [ScorePosition]
    /// What the pedal should do at each of `chordChanges` (same length).
    public var pedalTasks: [PedalTask]
    /// The song file's stated intent, filled in from the score's own marks where the file says nothing.
    public var intent: MusicalIntent
    /// Source and checking record for bundled arrangements that have one.
    public var provenance: SongProvenance?
    public var rights: String
    /// Chord names worked out from the notes, in playing order (empty when none could be named).
    public var chordNames: [(position: ScorePosition, chord: ChordSpec)]
    /// Share of measures that must be nameable before chord names are shown for a piece.
    public static let chordNameCoverage = 0.75
    /// The notation with chord names printed above it.
    public var displayXMLWithChords: String
    /// The names printed above a song made from chords, as the learner typed them, whatever the hints are set to: they
    /// are what the song is. Empty for every other song.
    public private(set) var printedNames: [ScorePosition: HarmonyLabel] = [:]
    /// The first chord of a song made from chords, for its cover. Empty for every other song.
    public private(set) var coverName = ""
    /// In a song made from chords, a bar of a phrase that comes back → the same bar the first time, where the phrase
    /// is taught. Empty for every other song.
    public private(set) var twins: [Int: Int] = [:]
    /// For a piece drawn from its own file: each note's `<note>` element in `displayXML` (empty otherwise).
    public var noteElementIndex: [String: Int]

    public init(id: String, origin: SongOrigin, level: Int? = nil, about: String = "", skillIds: [String] = [],
                reviewState: ReviewState = .draft, score: Score, displayXML: String? = nil, phrases: [ClosedRange<Int>]? = nil,
                chordChanges: [ScorePosition] = [], pedalTasks: [PedalTask] = [], intent: MusicalIntent = .unknown,
                provenance: SongProvenance? = nil, rights: String = "", noteElementIndex: [String: Int] = [:], style: SongStyle? = nil) {
        let report = DifficultyAnalyzer.analyze(score)
        self.style = style
        self.id = id; self.origin = origin; self.title = score.title; self.composer = score.composer
        self.level = level ?? report.estimatedLevel
        self.levelIsEstimated = level == nil
        self.about = about; self.skillIds = skillIds; self.reviewState = reviewState
        self.score = score
        self.displayXML = displayXML ?? MusicXMLWriter.write(score)
        self.difficulty = report
        self.phrases = phrases ?? LearningPath.autoPhrases(score)
        self.steps = LearningPath.generate(score: score, phrases: phrases, troubleSpots: report.hardestWindows)
        self.chordChanges = chordChanges
        self.pedalTasks = chordChanges.indices.map { $0 < pedalTasks.count ? pedalTasks[$0] : .clearAndRepedal }
        self.intent = intent.merged(with: score.musicalIntent)
        self.provenance = provenance
        self.rights = rights
        self.noteElementIndex = displayXML == nil ? [:] : noteElementIndex
        var found = ChordFinder.labels(for: score)
        // A few scattered names confuse more than they help: show them only when most measures can be named.
        let namedMeasures = Set(found.keys.map { $0.measureIndex }).count
        let countable = score.measures.filter { !$0.isPickup }.count
        if countable == 0 || Double(namedMeasures) < SongEntry.chordNameCoverage * Double(countable) { found = [:] }
        self.chordNames = found.sorted { ($0.key.measureIndex, $0.key.onset) < ($1.key.measureIndex, $1.key.onset) }.map { (position: $0.key, chord: $0.value) }
        // Imported files keep their own notation; the printed names apply to the app's own engravings.
        self.displayXMLWithChords = origin == .bundled && displayXML == nil && !found.isEmpty
            ? MusicXMLWriter.write(score, harmonies: found.mapValues { $0.harmonyLabel })
            : self.displayXML
    }

    /// A song made from chords: its names, phrases and steps come from the chords, not from looking at the notes.
    init(id: String, coverName: String, score: Score, printedNames: [ScorePosition: HarmonyLabel], chordNames: [(position: ScorePosition, chord: ChordSpec)],
         phrases: [ClosedRange<Int>], steps: [LearningStep], twins: [Int: Int]) {
        let report = DifficultyAnalyzer.analyze(score, wholeBeats: true)
        self.id = id; origin = .chords; title = score.title; composer = ""
        level = report.estimatedLevel; levelIsEstimated = true
        about = "Made by the app from your chords. No teacher has checked it."
        skillIds = []; style = nil; reviewState = .draft
        self.score = score
        displayXML = MusicXMLWriter.write(SongEntry.numbersOnce(score), harmonies: printedNames)
        displayXMLWithChords = displayXML
        difficulty = report
        self.phrases = phrases; self.steps = steps
        chordChanges = []; pedalTasks = []
        intent = MusicalIntent(melody: MusicalIntent.Melody.none, dynamics: .even)
        provenance = nil; rights = ""; noteElementIndex = [:]
        self.chordNames = chordNames; self.printedNames = printedNames; self.twins = twins; self.coverName = coverName
    }
}

extension SongEntry {
    /// The score with the finger numbers its own page shows (`notation` below), for a place that draws a few of its bars:
    /// Today's lesson, a rhythm to tap, one hand change. An imported piece shows only the numbers it came with.
    public func numberedScore(handSize: HandSize) -> Score {
        origin == .imported ? score : ChordFingers.filled(score, size: handSize)
    }

    /// The score as a song made from chords prints it: a hand that strikes the same keys again shows no numbers until
    /// they change or the next bar starts. The notes themselves keep theirs, for the drawn hands and the hints.
    static func numbersOnce(_ score: Score) -> Score {
        struct Moment: Hashable { var measure: Int; var hand: Hand; var onset: Rational }
        let struck = Dictionary(grouping: score.notes.filter(\.isAttack)) { Moment(measure: $0.measureIndex, hand: $0.hand, onset: $0.onset) }
        var again: Set<Moment> = [], last: (measure: Int, hand: Hand, keys: Set<Int>)?
        for (at, notes) in struck.sorted(by: { ($0.key.hand.rawValue, $0.key.measure, $0.key.onset) < ($1.key.hand.rawValue, $1.key.measure, $1.key.onset) }) {
            let keys = Set(notes.map(\.midi))
            if let l = last, l.measure == at.measure, l.hand == at.hand, l.keys == keys { again.insert(at) }
            last = (at.measure, at.hand, keys)
        }
        guard !again.isEmpty else { return score }
        var s = score
        s.notes = s.notes.map { n in
            guard again.contains(Moment(measure: n.measureIndex, hand: n.hand, onset: n.onset)) else { return n }
            var n = n; n.finger = nil; return n
        }
        return s
    }

    /// The notation to draw in practice. A bundled song shows its finger numbers, with suggested ones on chords the
    /// score leaves unfingered (`ChordFingers`, the fingers the drawn hands use at this hand size), and the chord names
    /// when asked. `fingering: false` leaves every finger number out. An imported file is drawn as it came, with chord
    /// names only where the app writes its own engraving.
    public func notation(chordNames: Bool, fingering: Bool, handSize: HandSize = .average) -> String {
        let names: [ScorePosition: HarmonyLabel] = origin == .chords ? printedNames : chordNames
            ? Dictionary(self.chordNames.map { ($0.position, $0.chord.harmonyLabel) }, uniquingKeysWith: { a, _ in a }) : [:]
        guard fingering else { return MusicXMLWriter.write(score, showFingering: false, harmonies: names) }
        guard origin != .imported else { return chordNames ? displayXMLWithChords : displayXML }
        let add = ChordFingers.suggested(for: score, size: handSize)
        if noteElementIndex.isEmpty {
            let numbered = numberedScore(handSize: handSize)
            return MusicXMLWriter.write(origin == .chords ? SongEntry.numbersOnce(numbered) : numbered, harmonies: names)
        }
        // Drawn from its own converted file: mark that file. A chord name goes before the first note struck at its
        // moment (the first of a chord, never one marked <chord/>), whichever staff that is.
        var fingers: [Int: Int] = [:]
        for (id, f) in add { if let e = noteElementIndex[id] { fingers[e] = f } }
        var harmonies: [Int: HarmonyLabel] = [:]
        if !names.isEmpty {
            var first: [ScorePosition: Int] = [:]
            for n in score.notes where !n.isGrace && n.id.hasSuffix(".p0") {
                guard let e = noteElementIndex[n.id] else { continue }
                let at = ScorePosition(measureIndex: n.measureIndex, onset: n.onset)
                if names[at] != nil, first[at].map({ e < $0 }) ?? true { first[at] = e }
            }
            for (at, e) in first { harmonies[e] = names[at] }
        }
        return MusicXMLMarks.add(to: displayXML, fingers: fingers, harmonies: harmonies)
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

    /// Records a result for this skill.
    /// Retention rule: the first success puts the skill in box 1 (review tomorrow). After that, a success moves it up
    /// only when its review is due, so repeats in the same sitting are practice, not retention. A failure always steps back.
    public mutating func record(success: Bool, now: Date = Date()) {
        let cal = Calendar(identifier: .gregorian)
        if success {
            correct += 1
            if box == 0 { box = 1 }
            else if isDue(now: now) { box = min(box + 1, SkillProgress.intervalsInDays.count) }
            else { return }   // not due yet: the schedule stays as it is
        } else {
            incorrect += 1
            box = max(box - 1, 0)
        }
        let days = SkillProgress.intervalsInDays[max(0, min(box, SkillProgress.intervalsInDays.count) - 1)]
        nextReview = cal.date(byAdding: .day, value: days, to: cal.startOfDay(for: now))
    }
    public func isDue(now: Date = Date()) -> Bool { nextReview.map { $0 <= now } ?? false }
}

/// The result of one assessed task in a lesson (a question, or a set of generated questions).
public struct TaskResult: Codable, Hashable, Sendable {
    /// Share answered right first time, 0…1.
    public var score: Double
    /// The learner asked for the answer, or needed help, somewhere in this task.
    public var assisted: Bool
    /// When this answer was given. Answers saved before this was tracked have none, and never count as new evidence.
    public var answeredAt: Date?
    public init(score: Double, assisted: Bool, answeredAt: Date? = Date()) {
        self.score = min(max(score, 0), 1); self.assisted = assisted; self.answeredAt = answeredAt
    }
}

/// Where a learner is with one lesson. These states are distinct:
/// viewed (opened), attempted (at least one task answered), completed (every required task answered and every
/// self-check ticked). Retention is tracked per skill, not per lesson.
public struct LessonProgress: Codable, Hashable, Sendable {
    public var completed: Bool = false
    public var bestScore: Double = 0
    public var lastOpened: Date?
    public var firstViewed: Date?
    public var completedAt: Date?
    /// Saved answers, keyed by block index, so a lesson can be left and resumed.
    public var taskResults: [String: TaskResult] = [:]
    public var checklistsDone: Set<Int> = []
    /// The newest answer time of the last set of answers that counted towards skills (review R2).
    /// A later save only counts again if every required task has been answered after this.
    public var creditedThrough: Date?
    public init() {}

    enum CodingKeys: String, CodingKey { case completed, bestScore, lastOpened, firstViewed, completedAt, taskResults, checklistsDone, creditedThrough }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        completed = try c.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        bestScore = try c.decodeIfPresent(Double.self, forKey: .bestScore) ?? 0
        lastOpened = try c.decodeIfPresent(Date.self, forKey: .lastOpened)
        firstViewed = try c.decodeIfPresent(Date.self, forKey: .firstViewed)
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        taskResults = try c.decodeIfPresent([String: TaskResult].self, forKey: .taskResults) ?? [:]
        checklistsDone = try c.decodeIfPresent(Set<Int>.self, forKey: .checklistsDone) ?? []
        creditedThrough = try c.decodeIfPresent(Date.self, forKey: .creditedThrough)
        // Older files: a completed lesson already counted once; its saved answers are not new evidence.
        if creditedThrough == nil && completed { creditedThrough = completedAt ?? .distantPast }
    }

    public var results: [Int: TaskResult] {
        Dictionary(uniqueKeysWithValues: taskResults.compactMap { k, v in Int(k).map { ($0, v) } })
    }
}

/// The scoring rules for a lesson, taken from the lesson's content rather than from what the screen happened to show.
public enum LessonScoring {
    public enum State: String, Codable, Sendable { case viewed, attempted, completed }

    public struct Outcome: Equatable, Sendable {
        public var required: Int
        public var answered: Int
        public var selfChecks: Int
        public var selfChecksDone: Int
        /// Sum of task scores divided by every required task, answered or not.
        public var score: Double
        public var assisted: Bool
        public var state: State
        public var isComplete: Bool { state == .completed }
        /// A completed lesson with at least one assessed task and at least 70% right first time.
        /// Self-checks alone never count as evidence of a skill.
        public var earnsMastery: Bool { isComplete && required > 0 && score >= 0.7 }
    }

    /// Blocks that must be answered: questions, generated question sets and phrases to play.
    public static func requiredTasks(_ lesson: Lesson) -> [Int] {
        lesson.blocks.indices.filter { [.exercise, .generated, .phrase].contains(lesson.blocks[$0].type) }
    }
    /// Blocks the learner ticks off themselves.
    public static func selfChecks(_ lesson: Lesson) -> [Int] {
        lesson.blocks.indices.filter { lesson.blocks[$0].type == .checklist }
    }

    public static func evaluate(_ lesson: Lesson, results: [Int: TaskResult], checklistsDone: Set<Int>) -> Outcome {
        let required = requiredTasks(lesson), checks = selfChecks(lesson)
        let answered = required.filter { results[$0] != nil }
        let score = required.isEmpty ? 0 : answered.reduce(0.0) { $0 + results[$1]!.score } / Double(required.count)
        let checksDone = checks.filter { checklistsDone.contains($0) }.count
        let state: State
        if answered.count == required.count && checksDone == checks.count && !(required.isEmpty && checks.isEmpty) { state = .completed }
        else if !answered.isEmpty || checksDone > 0 { state = .attempted }
        else { state = .viewed }
        return Outcome(required: required.count, answered: answered.count, selfChecks: checks.count, selfChecksDone: checksDone,
                       score: score, assisted: answered.contains { results[$0]!.assisted }, state: state)
    }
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
    /// For the practice screen's "Hints: Some" button.
    public var shortTitle: String {
        switch self {
        case .lots: return "Lots"
        case .some: return "Some"
        case .little: return "Little"
        }
    }
    public var explanation: String {
        switch self {
        case .lots: return "Note names appear after the first wrong note, with a message for each slip. Good for a new piece."
        case .some: return "Note names appear after three wrong notes on the same chord."
        case .little: return "No note names and no message per slip: work it out, and read the summary at the end. Good once the notes are mostly known."
        }
    }
    /// One sentence under the setting's name in Settings (UX plan 6.2); `explanation` is the full text behind its ⓘ.
    public var shortExplanation: String {
        switch self {
        case .lots: return "Note names after the first wrong note, and a message for each slip."
        case .some: return "Note names after three wrong notes on the same chord."
        case .little: return "No note names or slip messages; read the summary at the end."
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

/// How much of the hand-position guide to show (wishlist item 0).
/// Light: suggested finger numbers and shift cues. Full adds a drawn, see-through hand per hand on the keyboard.
/// The guide is advice from the score. It cannot see the learner's hands.
public enum HandGuideLevel: String, Codable, CaseIterable, Hashable, Sendable {
    case off, light, full

    public var title: String {
        switch self {
        case .off: return "Off"
        case .light: return "Light"
        case .full: return "Full"
        }
    }
    /// The practice screen's Hands button says what each level shows: "Hands: Numbers".
    public var practiceTitle: String {
        switch self {
        case .off: return "Off"
        case .light: return "Numbers"
        case .full: return "Drawn hands"
        }
    }

    public var explanation: String {
        switch self {
        case .off: return "No finger numbers from the app, and no hand-move cues."
        case .light: return "Suggested finger numbers on the music, and a short note when the hand should move. It describes the music, not your hands."
        case .full: return "Finger numbers, a note when the hand should move, and a light drawing of each hand on the keyboard with every finger on its key: spread for a stretch, closed for five neighbouring keys. The drawing is advice from the music. The app cannot see your hands."
        }
    }

    /// One sentence under the setting's name in Settings (UX plan 6.2); `explanation` is the full text behind its ⓘ.
    public var shortExplanation: String {
        switch self {
        case .off: return "No finger numbers from the app, and no hand-move cues."
        case .light: return "Finger numbers on the music, and a note when the hand should move."
        case .full: return "Finger numbers, a note when the hand should move, and a drawing of each hand."
        }
    }
}

/// How the hand-position hints read on the practice screen (owner's choice, 14 December: "Either abbreviated text or
/// full text"). Full sentences by default, as the owner asked for them; Short is the drawn line of PR #73.
public enum HandHintStyle: String, Codable, CaseIterable, Hashable, Sendable {
    case sentences, short

    public var title: String {
        switch self {
        case .sentences: return "Full sentences"
        case .short: return "Short"
        }
    }

    public var explanation: String {
        switch self {
        case .sentences: return "One sentence per hand, in larger type: \"Left hand: thumb (1) on D, little finger (5) on G.\" When it moves on the notes after: \"Right hand: stay. Then 3 white keys to the right, thumb (1) on C.\" After a wrong key, a hand that stays is told its finger. In the music a small dashed arrow marks each hand's next move. Fingers are numbered 1 to 5 from the thumb."
        case .short: return "Symbols in one line, for when you know them: the hand (L or R), finger numbers in circles and the key, an arrow and the distance for a move, \"Then\" before what comes on the next notes. In the music a small dashed arrow marks each hand's next move."
        }
    }

    /// One sentence under the setting's name in Settings; `explanation` is the full text behind its ⓘ.
    public var shortExplanation: String {
        switch self {
        case .sentences: return "Where each hand goes, in full sentences: \"Left hand: thumb (1) on D.\""
        case .short: return "Where each hand goes, in symbols: L ①D ⑤G."
        }
    }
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
    public var handGuide: HandGuideLevel = .light
    /// How large the sheet music is drawn. Stand is the size meant for reading from the bench.
    public var musicSize: MusicSize = .stand
    /// "Easier ways in" on song pages (melody only, melody and bass). Off hides them and nothing of them is worked out.
    public var easierWaysIn = true
    /// The hint box on the practice screen: the chord being played, its place in the key, a memory tip, and a
    /// fingering tip.
    public var showChordHints = true
    /// The hand the chord fingers and stretch hints are sized for (`HandSize`).
    public var handSize: HandSize = .average
    /// The hand-position hints in full sentences or short symbols (`HandHintStyle`).
    public var handHints: HandHintStyle = .sentences
    /// In a lesson, the iPad says what to do before each turn (docs/THE-APP-LEADS.md). Never while music sounds.
    public var saysSteps = false
    public init() {}

    enum CodingKeys: String, CodingKey {
        case strictChords, calibrationOffsetMs, demoThroughPiano, metronomeOn, showNoteNames, accompanyOtherHand, keyTouchNote, helpLevel, showChordNames, handGuide, musicSize
        case easierWaysIn, showChordHints, handSize, handHints, saysSteps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        saysSteps = (try? c.decodeIfPresent(Bool.self, forKey: .saysSteps)) ?? d.saysSteps
        strictChords = try c.decodeIfPresent(Bool.self, forKey: .strictChords) ?? d.strictChords
        calibrationOffsetMs = try c.decodeIfPresent(Int.self, forKey: .calibrationOffsetMs) ?? d.calibrationOffsetMs
        demoThroughPiano = try c.decodeIfPresent(Bool.self, forKey: .demoThroughPiano) ?? d.demoThroughPiano
        metronomeOn = try c.decodeIfPresent(Bool.self, forKey: .metronomeOn) ?? d.metronomeOn
        showNoteNames = try c.decodeIfPresent(Bool.self, forKey: .showNoteNames) ?? d.showNoteNames
        accompanyOtherHand = try c.decodeIfPresent(Bool.self, forKey: .accompanyOtherHand) ?? d.accompanyOtherHand
        keyTouchNote = try c.decodeIfPresent(String.self, forKey: .keyTouchNote) ?? d.keyTouchNote
        helpLevel = (try? c.decodeIfPresent(HelpLevel.self, forKey: .helpLevel)) ?? d.helpLevel
        showChordNames = try c.decodeIfPresent(Bool.self, forKey: .showChordNames) ?? d.showChordNames
        handGuide = (try? c.decodeIfPresent(HandGuideLevel.self, forKey: .handGuide)) ?? d.handGuide
        musicSize = (try? c.decodeIfPresent(MusicSize.self, forKey: .musicSize)) ?? d.musicSize
        // Settings saved before this existed: on, the default.
        easierWaysIn = (try? c.decodeIfPresent(Bool.self, forKey: .easierWaysIn)) ?? d.easierWaysIn
        showChordHints = (try? c.decodeIfPresent(Bool.self, forKey: .showChordHints)) ?? d.showChordHints
        handSize = (try? c.decodeIfPresent(HandSize.self, forKey: .handSize)) ?? d.handSize
        // Settings saved before this existed: full sentences, the default.
        handHints = (try? c.decodeIfPresent(HandHintStyle.self, forKey: .handHints)) ?? d.handHints
    }
}

/// How large the sheet music is drawn. The iPad's text size scales this further.
public enum MusicSize: String, Codable, CaseIterable, Hashable, Sendable {
    case smaller, stand, larger

    public var title: String {
        switch self {
        case .smaller: return "Smaller"
        case .stand: return "Music stand"
        case .larger: return "Larger"
        }
    }

    /// OpenSheetMusicDisplay zoom. 1 is the old default; stand is large enough to read from the bench.
    public var zoom: Double {
        switch self {
        case .smaller: return 1.05
        case .stand: return 1.5
        case .larger: return 1.9
        }
    }

    public var explanation: String {
        switch self {
        case .smaller: return "More of the page at once. Comfortable when the iPad is in your lap."
        case .stand: return "Larger notes, for reading from the piano bench. This is the usual size."
        case .larger: return "The largest notes. You will scroll more."
        }
    }

    /// One sentence under the setting's name in Settings (UX plan 6.2); `explanation` is the full text behind its ⓘ.
    public var shortExplanation: String {
        switch self {
        case .smaller: return "More of the page at once, for an iPad in your lap."
        case .stand: return "Larger notes, for reading from the piano bench."
        case .larger: return "The largest notes; you will scroll more."
        }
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
    /// The learner's saved starting point. Nil until they answer the placement questions (review T10).
    public var placement: PlacementProfile?
    /// Recent practice-plan sessions, newest last (review T12).
    public var sessions: [SessionRecord] = []
    /// Grades the learner said seemed wrong, each pointing at its recording on this iPad.
    public var gradeFeedback: [GradeFeedback] = []
    /// Practice per calendar day (seconds and graded runs), from the version that added it. See `PracticeLog`.
    public var practiceLog = PracticeLog()
    /// Easier steps passed, per song (`EasierStep.id`). Kept apart from `songs`: they never change a song's steps,
    /// level, rating, review schedule, skills or the Today card.
    public var easierStepsDone: [String: Set<String>] = [:]
    public var ear = EarProgress()
    public var chordChanges = ChordChangeProgress()
    /// Rhythm practice: the best result per exercise and speed, from the version that added it (24 December 2026).
    public var rhythm = RhythmProgress()
    /// Days (`PracticeLog.dayKey`) with a graded run of that day's sight-reading piece, newest kept.
    public var sightReadingDays: Set<String> = []
    /// How hard the new bars are for this learner by now, from the version that added it (30 December 2026).
    public var reading = ReadingProgress()
    /// "Learn the hard parts first": the stages done, per song (`HardPartStage.id`). Kept apart from `songs`, like
    /// `easierStepsDone`: they never change a song's steps, grades, reviews, skills, practice log or the Today card.
    public var hardPartsDone: [String: Set<String>] = [:]
    /// Songs whose hard parts were offered before starting them (taken or skipped), so the offer comes only once.
    public var hardPartsOffered: Set<String> = []
    /// Songs the learner made from their chords, by `ChordSong.id`. Typed by hand, so Reset keeps them and restoring a
    /// backup never removes one (`restored(over:)`).
    public var chordSongs: [String: ChordSong] = [:]
    /// "Learn it by heart", per song: the parts known and the bars hidden (docs/BY-HEART.md). Kept apart from `songs`:
    /// a part known by heart is not a step, a pass or a review.
    public var byHeart: [String: ByHeartProgress] = [:]
    /// "Teach me this song", by song: the steps the song has none for, and the lesson last opened (docs/TEACH-ME.md).
    public var teachMe: [String: TeachProgress] = [:]
    /// The lessons the app leads, by song: where the lesson stands, the bars left for another day, the help each bar still
    /// gets (docs/THE-APP-LEADS.md, "What is saved"). The ticks are in `songs`.
    public var lead: [String: LeadProgress] = [:]
    /// Touch lessons finished, by `TouchLesson.id` (docs/TOUCH-LESSONS.md). Kept apart from `songs` and `lessons`: they change
    /// no step, grade, review or skill.
    public var touch: [String: TouchProgress] = [:]
    /// Today's lesson as one: where it stands, the warm-ups, songs that rest (docs/WHOLE-LESSON.md). No grade is kept in it.
    public var wholeLesson = WholeLessonProgress()
    /// "Something's off": the spots the learner noted, oldest first (docs/SOMETHING-OFF.md). Reset keeps them and
    /// restoring a backup never removes one, like `chordSongs`: the learner wrote them.
    public var notedSpots: [KeptSpot] = []
    public static let sessionHistoryLength = 30
    public static let feedbackLength = 50

    public init() {}

    enum CodingKeys: String, CodingKey { case schemaVersion, songs, lessons, skills, settings, practiceSeconds, techniqueHistory, placement, sessions, gradeFeedback, practiceLog, easierStepsDone, sightReadingDays, reading, hardPartsDone, hardPartsOffered, ear, chordChanges, rhythm, chordSongs, byHeart, teachMe, lead, touch, wholeLesson, notedSpots }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        // One damaged song, lesson or skill loses only itself, never the rest (audit finding 13). What was lost is noted
        // in `DamageLog`, so that `ProgressStore.load` can keep a copy of the file and the app can say so.
        let damage = decoder.userInfo[.damageLog] as? DamageLog
        func each<T: Decodable>(_ key: CodingKeys) -> [String: T] {
            guard c.contains(key), (try? c.decodeNil(forKey: key)) != true else { return [:] }
            guard let read = try? c.decode([String: Lossy<T>].self, forKey: key) else { damage?.lost.append(key.rawValue); return [:] }
            for id in read.keys.sorted() where read[id]?.value == nil { damage?.lost.append("\(key.rawValue)/\(id)") }
            return read.compactMapValues(\.value)
        }
        songs = each(.songs)
        lessons = each(.lessons)
        skills = each(.skills)
        do {
            let read = try c.decodeIfPresent([Lossy<TechniqueSample>].self, forKey: .techniqueHistory) ?? []
            techniqueHistory = read.compactMap(\.value)
            if techniqueHistory.count < read.count { damage?.lost.append(CodingKeys.techniqueHistory.rawValue) }
        } catch { damage?.lost.append(CodingKeys.techniqueHistory.rawValue) }
        do {
            let read = try c.decodeIfPresent([Lossy<KeptSpot>].self, forKey: .notedSpots) ?? []
            notedSpots = read.compactMap(\.value)
            for i in read.indices where read[i].value == nil { damage?.lost.append("\(CodingKeys.notedSpots.rawValue)/\(i)") }
        } catch { damage?.lost.append(CodingKeys.notedSpots.rawValue) }
        // The other parts are dropped whole when damaged, and noted the same way.
        func part<T: Decodable>(_ key: CodingKeys, _ otherwise: T, valid: (T) -> Bool = { _ in true }) -> T {
            do {
                guard let read = try c.decodeIfPresent(T.self, forKey: key) else { return otherwise }
                if valid(read) { return read }
            } catch {}
            damage?.lost.append(key.rawValue)
            return otherwise
        }
        settings = part(.settings, AppSettings())
        practiceSeconds = part(.practiceSeconds, 0)
        placement = part(.placement, nil as PlacementProfile?)
        sessions = part(.sessions, [])
        gradeFeedback = part(.gradeFeedback, [])
        practiceLog = part(.practiceLog, PracticeLog())     // Older files have no log. It drops single damaged days itself.
        easierStepsDone = part(.easierStepsDone, [:])
        ear = part(.ear, EarProgress(), valid: \.valid)
        chordChanges = part(.chordChanges, ChordChangeProgress(), valid: \.valid)
        rhythm = part(.rhythm, RhythmProgress(), valid: \.valid)
        sightReadingDays = part(.sightReadingDays, [])
        reading = part(.reading, ReadingProgress())
        hardPartsDone = part(.hardPartsDone, [:])
        hardPartsOffered = part(.hardPartsOffered, [])
        chordSongs = each(.chordSongs)
        byHeart = each(.byHeart)
        teachMe = each(.teachMe)
        lead = each(.lead)
        touch = each(.touch)
        wholeLesson = part(.wholeLesson, WholeLessonProgress())
    }

    /// Settings → "Reset all progress": everything learned and recorded starts again, but the settings stay, the measured
    /// timing correction among them (audit finding 10, 16 December 2026: Reset used to put every setting back too), and
    /// so do the songs the learner typed in from their chords and the spots they noted.
    public mutating func resetKeepingSettings() {
        let kept = settings, typed = chordSongs, noted = notedSpots
        self = AppProgress()
        settings = kept
        chordSongs = typed
        notedSpots = noted
    }

    /// Ticks today's sight-reading. Only the last 400 days are kept.
    public mutating func markSightReadingDone(day: String) {
        sightReadingDays.insert(day)
        if sightReadingDays.count > 400 { sightReadingDays = Set(sightReadingDays.sorted().suffix(400)) }
    }

    /// The bars of the Songs page were played: a graded run ticks the day, and the first time through counts for how hard the
    /// next ones are.
    public mutating func recordSightReading(_ piece: SightReading.Piece, _ report: AttemptReport, day: String, songs: [SongEntry]) {
        guard report.result.isGraded else { return }
        markSightReadingDone(day: day)
        reading.record(piece, report, day: day, most: SightReading.hardestStep(progress: self, songs: songs))
    }

    /// Ticks an easier step of a song. Nothing else changes: not the song's progress, practice log, skills or reviews.
    public mutating func markEasierStepDone(songId: String, stepId: String) {
        easierStepsDone[songId, default: []].insert(stepId)
    }

    /// Saves where the learner is in a lesson (review R2). Completion follows LessonScoring. Skills are credited only
    /// for a complete set of required answers all given after the last credited set: reopening, restoring or saving
    /// old answers again never counts as a new assessment. Returns the outcome and whether skills were credited.
    @discardableResult
    public mutating func saveLesson(_ lesson: Lesson, results: [Int: TaskResult], checklistsDone: Set<Int>, now: Date = Date())
        -> (outcome: LessonScoring.Outcome, credited: Bool) {
        var p = lessons[lesson.id] ?? LessonProgress()
        p.taskResults = Dictionary(uniqueKeysWithValues: results.map { ("\($0.key)", $0.value) })
        p.checklistsDone = checklistsDone
        p.lastOpened = now
        let outcome = LessonScoring.evaluate(lesson, results: results, checklistsDone: checklistsDone)
        var credited = false
        if outcome.isComplete {
            if !p.completed { p.completedAt = now }
            p.completed = true
            p.bestScore = max(p.bestScore, outcome.score)
            let required = LessonScoring.requiredTasks(lesson)
            let times = required.compactMap { results[$0]?.answeredAt }
            if outcome.required > 0, times.count == required.count, let oldest = times.min(), let newest = times.max(),
               oldest > (p.creditedThrough ?? .distantPast) {
                // Self-checks never count; retention itself follows SkillProgress's due-review rule.
                record(skills: lesson.skillIds, success: outcome.earnsMastery, now: now)
                p.creditedThrough = newest
                credited = true
            }
        }
        lessons[lesson.id] = p
        return (outcome, credited)
    }

    public mutating func recordSession(_ record: SessionRecord) {
        sessions.append(record)
        if sessions.count > AppProgress.sessionHistoryLength { sessions.removeFirst(sessions.count - AppProgress.sessionHistoryLength) }
    }

    public mutating func recordFeedback(_ feedback: GradeFeedback) {
        gradeFeedback.removeAll { $0.traceFile == feedback.traceFile }
        gradeFeedback.append(feedback)
        if gradeFeedback.count > AppProgress.feedbackLength { gradeFeedback.removeFirst(gradeFeedback.count - AppProgress.feedbackLength) }
    }

    /// Later unassisted checks across songs: the retention figure, kept apart from practice runs.
    public var totalRetentionChecks: Int { songs.values.reduce(0) { $0 + $1.retentionChecks } }
    public var totalRetentionPasses: Int { songs.values.reduce(0) { $0 + $1.retentionPasses } }

    /// Totals across every song. Error-free counts only cover runs since that was tracked (see SongProgress).
    public var totalGradedRuns: Int { songs.values.reduce(0) { $0 + $1.gradedRuns } }
    public var totalPassedRuns: Int { songs.values.reduce(0) { $0 + $1.passedRuns } }
    public var totalErrorFreeRuns: Int { songs.values.reduce(0) { $0 + $1.errorFreeRuns } }
    public var totalErrorFreeTrackedRuns: Int { songs.values.reduce(0) { $0 + $1.gradedRuns - $1.legacyRunsWithoutErrorFreeData } }
    public var overallErrorFreeRatio: Double? {
        totalErrorFreeTrackedRuns <= 0 ? nil : Double(totalErrorFreeRuns) / Double(totalErrorFreeTrackedRuns)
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

/// The words of Settings' "Reset all progress?" dialog: exactly what `AppProgress.resetKeepingSettings` clears and what
/// stays (audit finding 10). `ProgressResetTests` fails when a new kind of progress is added without being named here.
public enum ProgressResetText {
    public static let message = "This clears every song's steps, runs and reviews, lesson answers, skills, the practice log, practice plans, "
        + "ear training, chord changes, rhythm practice results, technique history, hard-parts and easier-version ticks, what you know by heart, your place in Teach me and in the lessons, touch lessons finished, warm-ups and your place in today's lesson, sight-reading days, your starting point and the grades you flagged. "
        + "Your settings stay, the timing correction among them, and so do songs you made from their chords, the things you noted, imported songs and saved recordings."
}

/// Reads a value, or nothing if it is damaged, so its neighbours can still be read.
struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

/// What a progress file held that could not be read: "songs/ode-to-joy", or "settings" for a whole part.
final class DamageLog { var lost: [String] = [] }

extension CodingUserInfoKey { static let damageLog = CodingUserInfoKey(rawValue: "PianoTutor.damageLog")! }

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
        try readBackup(data).progress
    }

    /// A backup, and what in it was damaged and left out ("songs/ode-to-joy"), to say before it replaces anything.
    public static func readBackup(_ data: Data) throws -> (progress: AppProgress, lost: [String]) {
        // Older files may lack newer fields, but every real progress file has these two.
        struct Signature: Decodable { let schemaVersion: Int; let songs: [String: Lossy<SongProgress>] }
        guard (try? decoder.decode(Signature.self, from: data)) != nil, let read = parse(data) else { throw ImportError.notProgressFile }
        guard read.progress.schemaVersion <= AppProgress.currentSchemaVersion else { throw ImportError.newerVersion(read.progress.schemaVersion) }
        return read
    }

    private static func parse(_ data: Data) -> (progress: AppProgress, lost: [String])? {
        let log = DamageLog(), d = decoder
        d.userInfo[.damageLog] = log
        guard let progress = try? d.decode(AppProgress.self, from: data) else { return nil }
        return (progress, log.lost)
    }

    public static func encodeBackup(_ progress: AppProgress) throws -> Data { try encoder.encode(progress) }

    public struct LoadResult: Equatable, Sendable {
        public var progress: AppProgress
        /// The copy kept of a file that was damaged, whole or in part.
        public var setAside: URL?
        /// The damaged parts left out ("songs/ode-to-joy"); empty when all was read, or when none of it could be.
        public var lost: [String]
        /// None of the file could be read, so this is the last good copy.
        public var fromLastGood: Bool
        public init(progress: AppProgress, setAside: URL? = nil, lost: [String] = [], fromLastGood: Bool = false) {
            self.progress = progress
            self.setAside = setAside
            self.lost = lost
            self.fromLastGood = fromLastGood
        }

        /// What to tell the learner, in plain words. Nil when all was read.
        public var message: String? {
            if fromLastGood {
                return "Your progress file was damaged, so the app went back to its last good copy. Practice since you last opened the app may be missing."
            }
            guard !lost.isEmpty else {
                return setAside == nil ? nil : "Your progress file was damaged and could not be read. A copy of it was kept."
            }
            return "\(ProgressStore.lostText(lost)) in your progress file could not be read. Everything else is here, and a copy of the file was kept."
        }
    }

    /// "1 song and 2 lessons".
    public static func lostText(_ lost: [String]) -> String {
        let kinds = [("songs", "song", "songs"), ("lessons", "lesson", "lessons"), ("skills", "skill", "skills"),
                     ("chordSongs", "song made from chords", "songs made from chords"), ("notedSpots", "thing you noted", "things you noted")]
        var parts: [String] = kinds.compactMap { key, one, many in
            if lost.contains(key) { return "all \(many)" }
            let n = lost.filter { $0.hasPrefix(key + "/") }.count
            return n == 0 ? nil : "\(n) \(n == 1 ? one : many)"
        }
        if lost.contains("settings") { parts.append("the settings") }
        if lost.contains(where: { l in l != "settings" && !kinds.contains { l == $0.0 || l.hasPrefix($0.0 + "/") } }) {
            parts.append("some practice history")
        }
        let text = parts.count < 2 ? parts.first ?? "something" : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// The progress as it was when the app last opened and could read all of it.
    static func lastGoodURL(beside url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).last-good")
    }

    public static func load(from url: URL, now: Date = Date()) -> LoadResult {
        guard let data = try? Data(contentsOf: url) else { return LoadResult(progress: AppProgress()) }
        let good = lastGoodURL(beside: url)
        if let read = parse(data), read.lost.isEmpty {
            // A failed copy costs nothing now; the next launch tries again.
            if (try? Data(contentsOf: good)) != data { try? data.write(to: good, options: .atomic) }
            return LoadResult(progress: read.progress)
        }
        // Damaged: the file is kept as it was before anything is saved over it.
        let copy = unreadableCopyURL(beside: url, now: now)
        let kept = (try? data.write(to: copy, options: .atomic)) == nil ? nil : copy
        if let read = parse(data) { return LoadResult(progress: read.progress, setAside: kept, lost: read.lost) }
        if let old = try? Data(contentsOf: good), let read = parse(old) {
            return LoadResult(progress: read.progress, setAside: kept, lost: read.lost, fromLastGood: true)
        }
        return LoadResult(progress: AppProgress(), setAside: kept)
    }

    static func unreadableCopyURL(beside url: URL, now: Date) -> URL {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let stem = "\(url.lastPathComponent).unreadable-\(f.string(from: now))"
        let folder = url.deletingLastPathComponent()
        var candidate = folder.appendingPathComponent(stem)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(stem)-\(n)")
            n += 1
        }
        return candidate
    }

    public static func save(_ progress: AppProgress, to url: URL) throws {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .prettyPrinted]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try e.encode(progress).write(to: url, options: .atomic)
    }
}

/// Keeps the most recent recordings of each song, so grading problems can be replayed and tolerances tuned.
///
/// Since 17 December 2026 (audit finding 11) the song's notes are kept once per song version, in `scores/` beside the
/// recordings, named `<store name>__<hash>.json` (the store name is the `songId` a recording is saved under), and each
/// recording names its copy by `scoreHash` instead of carrying it (a whole-piece Entertainer recording went from about
/// 1 MB to under half that). A copy is removed once no recording of that name uses it. Older recordings, with the notes
/// inside, load and replay as before.
public struct TraceStore: Sendable {
    public static let keepPerSong = 10
    public var folder: URL
    public init(folder: URL) { self.folder = folder }

    /// Where the shared copies of the notes are kept.
    public var scoresFolder: URL { folder.appendingPathComponent("scores", isDirectory: true) }

    static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return f.string(from: date)
    }

    /// The file a recording saved under `songId` at `date` gets. Known before the recording is written, so the result
    /// card can point at it while it is still being saved.
    public static func fileName(songId: String, at date: Date) -> String { "\(songId)__\(stamp(date)).jsonl" }

    /// Saves a recording and drops the oldest beyond the limit, except files named in `protecting`
    /// (recordings the learner flagged as graded wrongly), then removes copies of the notes no recording uses any more.
    /// The notes are written before the recording that points to them, each file whole or not at all (atomic writes),
    /// so a recording on disk always finds its notes.
    @discardableResult
    public func save(_ trace: PerformanceTrace, songId: String, at date: Date = Date(), protecting: Set<String> = []) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(TraceStore.fileName(songId: songId, at: date))
        var header = trace.header
        var usedHash: String?
        if let score = header.scoreSnapshot {
            let data = try Replay.canonical(score)
            let hash = Replay.hash(bytes: data)
            // The header's hash is taken over the same bytes; if it ever is not, keep the notes inside the recording.
            if header.scoreHash == nil || header.scoreHash == hash {
                let shared = scoreURL(songId: songId, hash: hash)
                if !FileManager.default.fileExists(atPath: shared.path) {
                    try FileManager.default.createDirectory(at: scoresFolder, withIntermediateDirectories: true)
                    try data.write(to: shared, options: .atomic)
                }
                header.scoreSnapshot = nil
                header.scoreHash = hash
                header.traceVersion = TraceHeader.currentVersion
                usedHash = hash
            }
        }
        try Data(try PerformanceTrace(header: header, events: trace.events).jsonLines().utf8).write(to: url, options: .atomic)
        let old = files(songId: songId).filter { !protecting.contains($0.lastPathComponent) }
        if old.count > TraceStore.keepPerSong {
            for extra in old.prefix(old.count - TraceStore.keepPerSong) { try? FileManager.default.removeItem(at: extra) }
        }
        removeUnusedScores(songId: songId, justUsed: usedHash)
        return url
    }

    /// Reads a recording and, for one that names a shared copy of its notes, puts that copy back in `scoreSnapshot`, so
    /// `Replay.run` grades it exactly as it was graded live. A copy that is missing or does not match its hash is left out:
    /// the replay then says so (or uses the song, when the song's hash still matches).
    public func load(_ url: URL) throws -> PerformanceTrace {
        let trace = try PerformanceTrace(jsonLines: String(contentsOf: url, encoding: .utf8))
        return resolved(trace, songId: TraceStore.storeName(of: url.lastPathComponent))
    }

    /// The recording with its shared notes put back, when it names them and they are here.
    public func resolved(_ trace: PerformanceTrace, songId: String) -> PerformanceTrace {
        guard trace.header.scoreSnapshot == nil, let hash = trace.header.scoreHash,
              let data = try? Data(contentsOf: scoreURL(songId: songId, hash: hash)),
              let score = TraceStore.score(from: data, hash: hash) else { return trace }
        var out = trace
        out.header.scoreSnapshot = score
        return out
    }

    /// The notes in `data`, only if they are exactly the ones named by `hash`.
    static func score(from data: Data, hash: String) -> Score? {
        guard Replay.hash(bytes: data) == hash else { return nil }
        return try? JSONDecoder().decode(Score.self, from: data)
    }

    /// The name a recording file was saved under (`songId` in `save`): everything before its last "__".
    static func storeName(of fileName: String) -> String {
        guard let r = fileName.range(of: "__", options: .backwards) else { return fileName }
        return String(fileName[..<r.lowerBound])
    }

    func scoreURL(songId: String, hash: String) -> URL { scoresFolder.appendingPathComponent("\(songId)__\(hash).json") }

    /// Shared copies of the notes kept for recordings saved under `songId`.
    public func scoreFiles(songId: String) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: scoresFolder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" && TraceStore.storeName(of: $0.lastPathComponent) == songId }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Removes the copies of the notes that no recording saved under `songId` names any more. When the only copy left is
    /// the one just used, there is nothing to read.
    func removeUnusedScores(songId: String, justUsed: String?) {
        let copies = scoreFiles(songId: songId)
        if copies.isEmpty { return }
        if let justUsed, copies.count == 1, copies[0].lastPathComponent == "\(songId)__\(justUsed).json" { return }
        var used = Set<String>()
        for url in files(songId: songId) {
            // A recording that cannot be read keeps every copy: never remove notes a recording might still need.
            guard let hash = TraceStore.headerScoreHash(url) else { return }
            if let hash { used.insert(hash) }
        }
        for copy in copies {
            let name = copy.deletingPathExtension().lastPathComponent
            let hash = String(name.dropFirst(songId.count + 2))
            if !used.contains(hash) { try? FileManager.default.removeItem(at: copy) }
        }
    }

    private struct HeaderRef: Decodable { var scoreHash: String? }

    /// The `scoreHash` in a recording's first line: `.some(nil)` when it names none, nil when the file cannot be read.
    static func headerScoreHash(_ url: URL) -> String?? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var line = Data()
        while true {
            guard let chunk = try? handle.read(upToCount: 64 * 1024) else { return nil }
            if chunk.isEmpty { break }
            if let nl = chunk.firstIndex(of: UInt8(ascii: "\n")) { line.append(chunk[chunk.startIndex..<nl]); break }
            line.append(chunk)
        }
        guard let ref = try? JSONDecoder().decode(HeaderRef.self, from: line) else { return nil }
        return .some(ref.scoreHash)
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
///
/// Format 2 (17 December 2026, audit finding 11) adds `scores`: the shared copies of the notes that version-3 recordings
/// name by hash, each once. Format-1 files, whose recordings carry their notes, read as before.
public struct DiagnosticsBundle: Codable, Hashable, Sendable {
    public static let currentFormat = 2
    public struct Recording: Codable, Hashable, Sendable {
        public var fileName: String
        public var jsonLines: String
        public init(fileName: String, jsonLines: String) { self.fileName = fileName; self.jsonLines = jsonLines }
    }
    /// A shared copy of a song's notes, as saved beside the recordings (`TraceStore.scoresFolder`).
    public struct SharedScore: Codable, Hashable, Sendable {
        public var fileName: String
        public var json: String
        public init(fileName: String, json: String) { self.fileName = fileName; self.json = json }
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
    /// Grades the learner flagged, each naming its recording above.
    public var feedback: [GradeFeedback]?
    /// The notes the recordings above name by hash. Nil in format 1.
    public var scores: [SharedScore]?

    public init(createdAt: Date, appVersion: String, device: String, system: String, midiInputs: [String], midiOutputs: [String],
                settings: AppSettings, recordings: [Recording], feedback: [GradeFeedback]? = nil, scores: [SharedScore]? = nil) {
        self.createdAt = createdAt; self.appVersion = appVersion; self.device = device; self.system = system
        self.midiInputs = midiInputs; self.midiOutputs = midiOutputs; self.settings = settings; self.recordings = recordings
        self.feedback = feedback; self.scores = scores
    }

    public static func collect(from store: TraceStore, createdAt: Date = Date(), appVersion: String, device: String, system: String,
                               midiInputs: [String], midiOutputs: [String], settings: AppSettings,
                               feedback: [GradeFeedback] = []) -> DiagnosticsBundle {
        let recordings = store.allFiles().compactMap { url -> Recording? in
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            return Recording(fileName: url.lastPathComponent, jsonLines: text)
        }
        let scores = ((try? FileManager.default.contentsOfDirectory(at: store.scoresFolder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url -> SharedScore? in
                guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
                return SharedScore(fileName: url.lastPathComponent, json: text)
            }
        return DiagnosticsBundle(createdAt: createdAt, appVersion: appVersion, device: device, system: system,
                                 midiInputs: midiInputs, midiOutputs: midiOutputs, settings: settings, recordings: recordings,
                                 feedback: feedback.isEmpty ? nil : feedback, scores: scores.isEmpty ? nil : scores)
    }

    /// One recording read back, with the shared notes it names put back (see `TraceStore.load`).
    public func trace(_ recording: Recording) throws -> PerformanceTrace {
        let trace = try PerformanceTrace(jsonLines: recording.jsonLines)
        guard trace.header.scoreSnapshot == nil, let hash = trace.header.scoreHash else { return trace }
        let wanted = "\(TraceStore.storeName(of: recording.fileName))__\(hash).json"
        guard let shared = scores?.first(where: { $0.fileName == wanted }),
              let score = TraceStore.score(from: Data(shared.json.utf8), hash: hash) else { return trace }
        var out = trace
        out.header.scoreSnapshot = score
        return out
    }

    public func encoded() throws -> Data { try ProgressStore.encoder.encode(self) }
    public static func decode(_ data: Data) throws -> DiagnosticsBundle { try ProgressStore.decoder.decode(DiagnosticsBundle.self, from: data) }
}

/// A screen-local choice. Never overwrite the learner's saved preferences.
public enum PracticePreset: String, Sendable, CaseIterable {
    case custom = "My settings"
    case teach = "Teach me"
    case guide = "Guide me"
    /// Not "Let me play" as it was: that read like Just play, which keeps the hints and the keyboard.
    case play = "Score only"

    /// What the menu says. The name itself is saved with things the learner noted, so it stays.
    public var title: String { self == .custom ? "As in Settings" : rawValue }

    public func applying(to saved: AppSettings) -> AppSettings {
        guard self != .custom else { return saved }
        var settings = saved
        settings.helpLevel = self == .teach ? .lots : .little
        settings.handGuide = self == .teach ? .full : (self == .guide ? .light : .off)
        settings.showNoteNames = self == .teach
        settings.showChordNames = self == .teach
        settings.showChordHints = self == .teach
        return settings
    }
}
