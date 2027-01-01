import Foundation
import MusicModel
import PracticeEngine

/// "Something's off" (docs/SOMETHING-OFF.md): one tap on the practice screen notes a wrong spot, exactly enough to find
/// it again without a film of the screen. This file has the note, the moments the screen keeps for it, and the text the
/// learner sends. Pure values: a tap copies what was on the screen and changes nothing about the run.
public struct NotedSpot: Codable, Hashable, Sendable, Identifiable {
    /// What was off, one tap each. None is chosen for the learner.
    public enum About: String, Codable, CaseIterable, Hashable, Sendable {
        case line, finger, hands, music, sound, grade, other

        public var title: String {
            switch self {
            case .line: return "The line above the keys"
            case .finger: return "Finger number"
            case .hands: return "The drawn hands"
            case .music: return "The music"
            case .sound: return "The sound or the beat"
            case .grade: return "The grade"
            case .other: return "Something else"
            }
        }
    }

    /// The bars, the hand and the speed something was shown for.
    public struct Passage: Codable, Hashable, Sendable {
        /// Bars as places in the score, from 0.
        public var first: Int
        public var last: Int
        public var hand: HandSelection
        /// The speed the times below were worked out at.
        public var tempoPercent: Int
        /// The hand lines were those of a run with the beat, or of Listen.
        public var inTime: Bool

        public init(first: Int, last: Int, hand: HandSelection, tempoPercent: Int, inTime: Bool) {
            self.first = first; self.last = last; self.hand = hand; self.tempoPercent = tempoPercent; self.inTime = inTime
        }
        enum CodingKeys: String, CodingKey { case first = "a", last = "z", hand = "h", tempoPercent = "s", inTime = "i" }
    }

    /// How the practice screen was opened.
    public struct Place: Codable, Hashable, Sendable {
        public var songId: String
        public var title: String
        /// `Replay.hash` of the song's notes, as recordings use. Empty until it is worked out (off the main thread).
        public var scoreHash = ""
        public var first: Int
        public var last: Int
        /// The same bars as the music numbers them.
        public var firstBar: String
        public var lastBar: String
        public var hand: HandSelection
        public var mode: PracticeMode
        public var tempoPercent: Int
        public var stepId: String?
        public var stepTitle: String?
        public var justPlay = false
        public var byHeart = false
        /// An easier version's step (`EasierStep.id`).
        public var easierId: String?
        /// Played as an exercise (a warm-up, a hard part, a lesson): its runs are not saved to a song.
        public var exercise = false
        /// In a lesson ("The app leads"): its number. The keys may have shown less than usual.
        public var lesson: Int?

        public init(songId: String, title: String, first: Int, last: Int, firstBar: String, lastBar: String, hand: HandSelection,
                    mode: PracticeMode, tempoPercent: Int) {
            self.songId = songId; self.title = title; self.first = first; self.last = last
            self.firstBar = firstBar; self.lastBar = lastBar; self.hand = hand; self.mode = mode; self.tempoPercent = tempoPercent
        }
        enum CodingKeys: String, CodingKey {
            case songId = "id", title = "t", scoreHash = "x", first = "a", last = "z", firstBar = "b", lastBar = "c", hand = "h", mode = "m"
            case tempoPercent = "s", stepId = "p", stepTitle = "q", justPlay = "j", byHeart = "y", easierId = "e", exercise = "u", lesson = "n"
        }
    }

    public struct Note: Codable, Hashable, Sendable {
        public var hand: Hand
        public var midi: Int
        /// As the music spells it, without the octave.
        public var name: String
        public var finger: Int?

        public init(hand: Hand, midi: Int, name: String, finger: Int?) {
            self.hand = hand; self.midi = midi; self.name = name; self.finger = finger
        }
        enum CodingKeys: String, CodingKey { case hand = "h", midi = "k", name = "n", finger = "f" }
    }

    /// One hand's line above the keys, as it was shown.
    public struct Line: Codable, Hashable, Sendable {
        public var hand: Hand
        public var text: String

        public init(hand: Hand, text: String) { self.hand = hand; self.text = text }
        enum CodingKeys: String, CodingKey { case hand = "h", text = "t" }
    }

    /// A drawn hand: its fingertips, thumb first, on the scale of `HandShape.centre`. Nil: no picture for these notes.
    public struct Drawn: Codable, Hashable, Sendable {
        public var hand: Hand
        public var tips: [Double]?

        /// To a hundredth of a white key.
        public init(hand: Hand, tips: [Double]?) { self.hand = hand; self.tips = tips.map { $0.map { ($0 * 100).rounded() / 100 } } }
        enum CodingKeys: String, CodingKey { case hand = "h", tips = "f" }
    }

    /// What the screen showed at one moment.
    public struct Moment: Codable, Hashable, Sendable {
        public enum Kind: String, Codable, Sendable { case beforeStart = "b", playing = "p", listening = "l" }
        public var kind: Kind
        public var bar: String
        /// Microseconds from the passage's start, as the hand lines are looked up by.
        public var atUs: Int64
        /// Where the notes are in their bar, in whole notes: "1/4".
        public var inBar: String
        public var notes: [Note]
        public var lines: [Line]
        public var drawn: [Drawn]
        /// How long before the tap this came up.
        public var agoMs: Int
        /// Where the learner had gone back to in this run.
        public var wentBackToUs: Int64?
        /// By heart: these notes were hidden, so the screen showed no line and no hands.
        public var hidden: Bool
        /// By heart: the notes after them were hidden, so no line said "Then".
        public var nextHidden: Bool
        /// A wrong key had been pressed for these notes, so a hand that stays was told its finger. Nil in older notes.
        public var slipped: Bool?
        public var passage: Passage

        enum CodingKeys: String, CodingKey {
            case kind = "k", bar = "b", atUs = "t", inBar = "o", notes = "n", lines = "l", drawn = "d", agoMs = "g"
            case wentBackToUs = "w", hidden = "x", nextHidden = "y", slipped = "s", passage = "p"
        }
    }

    public struct Key: Codable, Hashable, Sendable {
        public var midi: Int
        public var agoMs: Int

        public init(midi: Int, agoMs: Int) { self.midi = midi; self.agoMs = agoMs }
        enum CodingKeys: String, CodingKey { case midi = "k", agoMs = "g" }
    }

    /// How the screen was set up.
    public struct Screen: Codable, Hashable, Sendable {
        public var width: Int
        public var height: Int
        public var textSize: String
        public var musicSize: MusicSize
        /// The screen's Hints choice ("My settings", "Teach me" …).
        public var hints: String
        public var help: HelpLevel
        public var hands: HandGuideLevel
        public var handSize: HandSize
        public var handHints: HandHintStyle
        public var chordNames: Bool
        public var noteNames: Bool

        /// `shown`: the settings the screen follows, its own Hints choice included.
        public init(width: Int, height: Int, textSize: String, hints: String, shown: AppSettings, hands: HandGuideLevel) {
            self.width = width; self.height = height; self.textSize = textSize; self.hints = hints; self.hands = hands
            musicSize = shown.musicSize; help = shown.helpLevel; handSize = shown.handSize; handHints = shown.handHints
            chordNames = shown.showChordNames; noteNames = shown.showNoteNames
        }
        enum CodingKeys: String, CodingKey {
            case width = "w", height = "h", textSize = "t", musicSize = "m", hints = "i", help = "p", hands = "g", handSize = "z"
            case handHints = "l", chordNames = "c", noteNames = "n"
        }
    }

    public var id: String
    public var date: Date
    /// Nil for a note added by hand in the list, which has words only.
    public var place: Place?
    public var moments: [Moment]
    public var keys: [Key]
    /// The message on the screen.
    public var message: String
    public var screen: Screen?
    /// Which version of the app, or "unknown".
    public var app: String
    public var about: About?
    public var words: String

    public init(id: String = UUID().uuidString, date: Date, place: Place? = nil, moments: [Moment] = [], keys: [Key] = [],
                message: String = "", screen: Screen? = nil, app: String, about: About? = nil, words: String = "") {
        self.id = id; self.place = place; self.moments = moments; self.keys = keys
        // Whole seconds, as it is saved.
        self.date = Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
        self.message = message; self.screen = screen; self.app = app; self.about = about; self.words = words
    }
    enum CodingKeys: String, CodingKey {
        case id, date, place, moments, keys, message = "said", screen, app, about, words
    }

    /// The moment on the screen when the flag was tapped.
    public var last: Moment? { moments.last }
}

extension NotedSpot.Screen {
    /// The saved settings with the hints this screen had: for opening the spot again.
    public func applied(to saved: AppSettings) -> AppSettings {
        var s = saved
        s.helpLevel = help; s.handGuide = hands; s.showChordNames = chordNames; s.showNoteNames = noteNames
        return s
    }
}

// MARK: The moments the screen keeps

/// The last moments the practice screen showed, oldest first. By the time a finger reaches the flag the moment has often
/// gone by, so a note holds all of them. Adding one keeps references to what the screen shows anyway: no text is made
/// and nothing is published until the flag is tapped.
public struct RecentMoments: Sendable {
    public static let length = 12

    public struct Shown: Sendable {
        public var kind: NotedSpot.Moment.Kind
        public var due: [ExpectedAttack]
        public var lines: [HandCueLine]
        public var hands: PracticeHands
        public var passage: NotedSpot.Passage
        public var wentBackToUs: Int64?
        public var hidden: Bool
        public var nextHidden: Bool
        public var slipped: Bool
        /// When it came up, on the app's clock.
        public var cameUpUs: Int64

        public init(kind: NotedSpot.Moment.Kind, due: [ExpectedAttack], lines: [HandCueLine], hands: PracticeHands, passage: NotedSpot.Passage,
                    wentBackToUs: Int64? = nil, hidden: Bool = false, nextHidden: Bool = false, slipped: Bool = false, cameUpUs: Int64) {
            self.kind = kind; self.due = due; self.lines = lines; self.hands = hands; self.passage = passage
            self.wentBackToUs = wentBackToUs; self.hidden = hidden; self.nextHidden = nextHidden; self.slipped = slipped; self.cameUpUs = cameUpUs
        }

        func looksLike(_ o: Shown) -> Bool {
            // Wait for me places the notes at full speed at Start: the same screen before it, whatever the speed chosen.
            var passage = passage
            if kind == .beforeStart, !passage.inTime { passage.tempoPercent = o.passage.tempoPercent }
            return kind == o.kind && due.first?.id == o.due.first?.id && due.count == o.due.count && passage == o.passage && hidden == o.hidden
                && nextHidden == o.nextHidden && slipped == o.slipped && wentBackToUs == o.wentBackToUs && lines == o.lines && hands == o.hands
        }
    }

    public private(set) var all: [Shown] = []
    private var again = false

    public init() { all.reserveCapacity(Self.length + 1) }

    /// The run went back, or a new one began: the same notes shown again are a new moment.
    public mutating func startOver() { again = true }

    /// The screen shows this now. The same thing said again (a key of a chord, a redraw) is not a new moment; the screen
    /// before Start is set several times over, and counts once.
    public mutating func add(_ shown: Shown) {
        guard !shown.due.isEmpty else { return }
        if let last = all.last, last.looksLike(shown), !again || shown.kind == .beforeStart { return }
        if shown.kind != .beforeStart { again = false }
        if all.count == Self.length { all.removeFirst() }
        all.append(shown)
    }

    /// The moments as a note holds them. `names`: each note's name by its id. `chordNumbers`: the fingers the music shows
    /// on chords.
    public func noted(atUs now: Int64, bars: [Measure], names: [String: String], chordNumbers: [String: Int]) -> [NotedSpot.Moment] {
        all.map { s in
            let first = s.due[0]
            return NotedSpot.Moment(
                kind: s.kind, bar: bars.indices.contains(first.measureIndex) ? bars[first.measureIndex].number : "\(first.measureIndex + 1)",
                atUs: s.due.map(\.timeUs).min() ?? 0, inBar: "\(first.onsetInMeasure.n)/\(first.onsetInMeasure.d)",
                notes: NotedSpot.notes(s.due, hands: s.hands, names: names, chordNumbers: chordNumbers),
                lines: s.lines.map { .init(hand: $0.hand, text: $0.sentence) },
                drawn: s.hands.parts.map { .init(hand: $0.hand, tips: $0.tips) },
                agoMs: Int(max(0, now - s.cameUpUs) / 1000), wentBackToUs: s.wentBackToUs, hidden: s.hidden, nextHidden: s.nextHidden, slipped: s.slipped ? true : nil,
                passage: s.passage)
        }
    }
}

extension NotedSpot {
    /// Each key once per hand, low to high, with the finger number shown on it.
    static func notes(_ due: [ExpectedAttack], hands: PracticeHands, names: [String: String], chordNumbers: [String: Int]) -> [Note] {
        var out: [Note] = []
        for a in due.sorted(by: { ($0.hand == .left ? 0 : 1, $0.midi) < ($1.hand == .left ? 0 : 1, $1.midi) })
        where !out.contains(where: { $0.hand == a.hand && $0.midi == a.midi }) {
            let drawn = hands.parts.first { $0.hand == a.hand }?.targets.first { $0.midi == a.midi }
            out.append(Note(hand: a.hand, midi: a.midi, name: names[a.noteId] ?? MIDINote.name(a.midi),
                            finger: drawn != nil ? drawn?.finger : a.finger ?? chordNumbers[a.noteId]))
        }
        return out
    }

    /// The keys pressed in the ten seconds before `now`, oldest first, from the events kept for the recording. In time,
    /// going back starts the run's clock again, so keys from before it have no place on it.
    public static func keys(in events: [PerformanceEvent], startUs: Int64, nowUs: Int64, inTime: Bool) -> [Key] {
        var out: [Key] = []
        for e in events.reversed() {
            if e.type == .seek, inTime { break }
            guard e.type == .noteOn, let midi = e.pitch else { continue }
            let ago = nowUs - startUs - e.timeUs
            if ago > 10_000_000 { break }
            out.append(Key(midi: midi, agoMs: Int(max(0, ago) / 1000)))
        }
        return out.reversed()
    }
}

// MARK: Saving

/// A note as it is saved: what the learner may still change, and the rest packed once into one piece of text. Every save
/// writes the whole progress on the main thread, some between two rounds of Just play, so a hundred notes must cost it
/// next to nothing (`NotedSpotsTests.testWhatAHundredNotesCost`).
public struct KeptSpot: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let date: Date
    public let app: String
    public var about: NotedSpot.About?
    public var words: String
    private let packed: String

    /// Not on the main thread during a run: it writes the whole note out.
    public init(_ spot: NotedSpot) {
        id = spot.id; date = spot.date; app = spot.app; about = spot.about; words = spot.words
        packed = NotedText.pack(spot) ?? ""
    }

    /// The note, with the words as they are now. Damaged, it still has its day and its words.
    public var spot: NotedSpot {
        var spot = NotedText.unpack(packed) ?? NotedSpot(id: id, date: date, app: app)
        spot.about = about; spot.words = words
        return spot
    }
}

extension AppProgress {
    /// The list keeps this many; the oldest leave first.
    public static let notedSpotsLength = 100

    public mutating func keep(_ spots: [KeptSpot]) {
        notedSpots = AppProgress.together(notedSpots, spots)
    }

    /// Both lists in the order they were noted, a note in both as `b` has it.
    static func together(_ a: [KeptSpot], _ b: [KeptSpot]) -> [KeptSpot] {
        let newer = Set(b.map(\.id))
        let all = a.filter { !newer.contains($0.id) } + b
        return Array(all.enumerated().sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }.map(\.element).suffix(notedSpotsLength))
    }
}

// MARK: Finding the song again

extension NotedSpot.Place {
    /// The practice piece this place is in, worked out again: a song, its warm-up, or the drill of one of its hard parts;
    /// and the notes an easier version keeps. Nil for a lesson's exercise, or a song that is no longer there.
    /// Can take a while (hard parts): not on the main thread.
    public func piece(in songs: [SongEntry], familiarChords: Set<String> = [], handSize: HandSize = .average) -> (song: SongEntry, easier: EasierStep?)? {
        guard let base = base(in: songs) else { return nil }
        if base.id == songId {
            guard let easierId else { return (base, nil) }
            return EasierVersions.make(for: base)?.step(easierId).map { (base, $0) }
        }
        if songId == "warmup-\(base.id)" { return (WarmUp.entry(for: base), nil) }
        for familiar in familiarChords.isEmpty ? [[]] : [familiarChords, []] {
            for part in HardParts.plan(for: base, familiarChords: familiar, handSize: handSize).parts {
                if let drill = HardParts.drillEntry(for: part, in: base), drill.id == songId { return (drill, nil) }
            }
        }
        return nil
    }

    /// The song itself, or the one this warm-up or drill was made from: quick, to know whether the spot can be opened.
    public func base(in songs: [SongEntry]) -> SongEntry? {
        songs.first { $0.id == songId }
            ?? ChordSong.songId(of: songId).flatMap { own in songs.first { ChordSong.songId(of: $0.id) == own } }
            ?? songs.first { songId == "warmup-\($0.id)" }
            ?? songs.filter { songId.hasPrefix("hardparts-\($0.id)-") }.max { $0.id.count < $1.id.count }
    }
}

// MARK: Words

extension NotedSpot.Place {
    /// "bar 61", "bars 60–61".
    public var barsText: String { firstBar == lastBar ? "bar \(firstBar)" : "bars \(firstBar)–\(lastBar)" }
    public var handText: String { hand == .both ? "both hands" : hand == .left ? "left hand" : "right hand" }
    public var modeText: String { mode == .wait ? "Wait for me" : "In time at \(tempoPercent)%" }
    /// What was open: "by heart", "just play", or the step's name.
    public var openedText: String? { lesson.map { "lesson \($0)" } ?? (byHeart ? "by heart" : justPlay ? "just play" : stepTitle) }
}

extension NotedSpot {
    /// "Für Elise (complete), bar 61".
    public var heading: String {
        guard let place else { return "A note of your own" }
        return "\(place.title), \(last.map { "bar \($0.bar)" } ?? place.barsText)"
    }

    /// What the learner said, the choice first. Empty when they said nothing.
    public var said: String {
        [about?.title, words.trimmingCharacters(in: .whitespacesAndNewlines)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ": ")
    }

    /// The lines above the keys at the tap, one hand after the other. Empty when there was none.
    public var lineText: String { (last?.lines ?? []).map(\.text).filter { !$0.isEmpty }.joined(separator: " ") }
}

extension NotedSpot.Moment {
    /// "F A D (1 2 5)", with the hand named when both play.
    public var dueText: String {
        let hands = [Hand.left, .right].filter { h in notes.contains { $0.hand == h } }
        return hands.map { h in
            let own = notes.filter { $0.hand == h }
            let fingers = own.contains { $0.finger != nil } ? " (\(own.map { $0.finger.map(String.init) ?? "-" }.joined(separator: " ")))" : ""
            return (hands.count > 1 ? (h == .left ? "left " : "right ") : "") + own.map(\.name).joined(separator: " ") + fingers
        }.joined(separator: ", ")
    }
}

/// The one text the learner copies or sends: a few lines for each note that a person can read, then the same notes in
/// full for `pianotool noted`. The full part is letters and digits in short rows with a check sum for each note, so quotes
/// made curly, lines broken elsewhere or a `>` before each line do no harm, and a note that arrives damaged costs only itself.
public enum NotedText {
    static let begin = "NOTE", end = "END OF NOTE"

    public static func make(_ spots: [NotedSpot], timeZone: TimeZone = .current) -> String {
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_GB"); day.timeZone = timeZone; day.dateFormat = "d MMMM yyyy, HH:mm"
        var out = ["Things noted in Piano Tutor: \(spots.count).", ""]
        for (i, spot) in spots.enumerated() {
            out += readable(spot, number: i + 1, day: day.string(from: spot.date)) + [""]
        }
        out += ["The same notes in full, for the tool that reads them. Please leave this part as it is.", ""]
        for (i, spot) in spots.enumerated() {
            guard let packed = pack(spot) else { continue }
            out.append("\(begin) \(i + 1) \(Replay.hash(bytes: Data(packed.utf8)))")
            var rest = Substring(packed)
            while !rest.isEmpty { out.append(String(rest.prefix(76))); rest = rest.dropFirst(76) }
            out.append(end)
        }
        return out.joined(separator: "\n") + "\n"
    }

    static func readable(_ spot: NotedSpot, number: Int, day: String) -> [String] {
        func oneLine(_ s: String) -> String { s.split(whereSeparator: \.isNewline).joined(separator: " / ") }
        var out: [String] = []
        if let p = spot.place {
            let where_ = [oneLine(spot.heading), p.handText, p.modeText].joined(separator: ", ")
            out.append("\(number). \(where_). Practising \(p.barsText)\(p.openedText.map { ", " + oneLine($0) } ?? "").")
        } else {
            out.append("\(number). A note without a place.")
        }
        out.append("   Noted \(day). App version \(spot.app).")
        if !spot.said.isEmpty { out.append("   You said: \(oneLine(spot.said))") }
        if let now = spot.last {
            out += said(now, "The line said", "Notes due")
            if spot.moments.count > 1 {
                let before = spot.moments[spot.moments.count - 2]
                out += said(before, "Just before, in bar \(before.bar), the line said", "Notes due then")
            }
        }
        if !spot.message.isEmpty { out.append("   The message said: \(oneLine(spot.message))") }
        return out
    }

    private static func said(_ m: NotedSpot.Moment, _ line: String, _ due: String) -> [String] {
        let words = m.lines.map(\.text).filter { !$0.isEmpty }
        return (words.isEmpty ? [] : ["   \(line): \(words.joined(separator: " "))"]) + ["   \(due): \(m.dueText).\(m.hidden ? " They were hidden, to be played by heart." : "")"]
    }

    static func pack(_ spot: NotedSpot) -> String? {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; e.dateEncodingStrategy = .iso8601
        return (try? e.encode(spot))?.base64EncodedString()
    }

    static func unpack(_ packed: String) -> NotedSpot? {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        return Data(base64Encoded: packed).flatMap { try? d.decode(NotedSpot.self, from: $0) }
    }

    public struct Read: Sendable {
        /// Each note with the number it had in the text.
        public var spots: [(number: Int, spot: NotedSpot)] = []
        /// The numbers of the notes that arrived damaged.
        public var damaged: [Int] = []
    }

    public static func read(_ text: String) -> Read {
        var out = Read(), number: Int?, sum = "", packed = ""
        func close() {
            guard let n = number else { return }
            number = nil
            if Replay.hash(bytes: Data(packed.utf8)) == sum, let spot = unpack(packed) {
                out.spots.append((n, spot))
            } else { out.damaged.append(n) }
        }
        for raw in text.split(whereSeparator: \.isNewline) {
            // A quoted or indented paste.
            let row = raw.drop { $0 == ">" || $0 == "|" || $0.isWhitespace }
            let parts = row.split(whereSeparator: \.isWhitespace)
            if parts.count == 3, parts[0] == begin, let n = Int(parts[1]) {
                close()   // the end of the note before got lost
                number = n; sum = String(parts[2]); packed = ""
            } else if row.hasPrefix(end) { close() }
            else if number != nil { packed += row.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "+/=".contains($0)) } }
        }
        close()
        return out
    }
}

extension NotedSpot {
    /// The app's version from its bundled file, which GitHub fills in when it packs a copy of the code (`.gitattributes`).
    /// "unknown" in a copy it did not pack.
    public static func version(_ file: String?) -> String {
        let text = versionLines(file).first ?? ""
        return text.isEmpty || text.contains("$") ? "unknown" : text
    }

    /// When the app's code was finished, from the same file; nil in a copy GitHub did not pack. The file's second line is
    /// the moment in seconds. A file with only the first line has the day, which then stands at noon, so that it is the
    /// same day almost everywhere.
    public static func versionDate(_ file: String?) -> Date? {
        // From December 2025, before which there was no app, to the year 2100: anything else is no day of a version.
        rawVersionDate(file).flatMap { (1_764_547_200...4_102_444_800).contains($0.timeIntervalSince1970) ? $0 : nil }
    }

    private static func rawVersionDate(_ file: String?) -> Date? {
        let lines = versionLines(file)
        if lines.count > 1, let seconds = TimeInterval(lines[1]), seconds > 0 { return Date(timeIntervalSince1970: seconds) }
        guard version(file) != "unknown", let day = lines.first?.split(separator: " ").last else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        let noon = DateComponents(calendar: calendar, year: parts[0], month: parts[1], day: parts[2], hour: 12)
        return noon.isValidDate ? noon.date : nil
    }

    private static func versionLines(_ file: String?) -> [String] {
        (file ?? "").split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Three made-up notes, for the cloud build's pictures of the list.
    public static func madeUp(_ songs: [SongEntry], now: Date = Date()) -> [NotedSpot] {
        func spot(_ id: String, _ first: String, _ last: String, _ hand: HandSelection, speed: Int?, at group: Int, about: About?, words: String, hoursAgo: Double) -> NotedSpot? {
            guard let song = songs.first(where: { $0.id == id }), let a = song.score.measures.firstIndex(where: { $0.number == first }),
                  let z = song.score.measures.firstIndex(where: { $0.number == last }), a <= z else { return nil }
            let numbers = ChordFingers.suggested(for: song.score)
            let (shown, captions, guide) = CaptionAudit(piece: song).prepared(.init(measures: a...z, hand: hand, tempoPercent: speed))
            let passage = Passage(first: a, last: z, hand: hand, tempoPercent: speed ?? 100, inTime: speed != nil)
            var recent = RecentMoments()
            for (i, g) in shown.groups.enumerated().prefix(group + 1) {
                let lines = captions.lines(atUs: g.key, nextAtUs: i + 1 < shown.groups.count ? shown.groups[i + 1].key : nil)
                let hands = PracticeHands(shapes: guide.shapes(atUs: g.key), due: g.value, cues: lines, chordNumbers: numbers)
                recent.add(.init(kind: .playing, due: g.value, lines: lines, hands: hands, passage: passage, cameUpUs: Int64(i) * 1_000_000))
            }
            var place = Place(songId: id, title: song.title, first: a, last: z, firstBar: first, lastBar: last, hand: hand,
                              mode: speed == nil ? .wait : .rhythm, tempoPercent: speed ?? 100)
            place.justPlay = true
            place.scoreHash = Replay.hash(song.score)
            var settings = AppSettings(); settings.handGuide = .full
            return NotedSpot(date: now.addingTimeInterval(-3600 * hoursAgo), place: place,
                             moments: recent.noted(atUs: Int64(group) * 1_000_000 + 600_000, bars: song.score.measures,
                                                   names: Dictionary(song.score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a }), chordNumbers: numbers),
                             message: "Play the keys with a dot.",
                             screen: Screen(width: 1180, height: 820, textSize: "L", hints: PracticePreset.custom.rawValue, shown: settings, hands: .full),
                             app: "unknown", about: about, words: words)
        }
        return [spot("fur-elise-complete", "60", "61", .right, speed: nil, at: 5, about: .line, words: "", hoursAgo: 26),
                spot("minuet-in-g", "1", "4", .both, speed: 80, at: 6, about: .hands, words: "The left hand was drawn too far down.", hoursAgo: 3),
                NotedSpot(date: now.addingTimeInterval(-3600), app: "unknown", words: "On the Songs page I could not find the song I played yesterday.")]
            .compactMap { $0 }
    }
}

// MARK: The same moment in today's app

/// What the app says today at a noted moment, beside what it said then: behind `pianotool noted`.
public final class NotedCheck {
    public struct Now: Sendable {
        public var notes: [NotedSpot.Note]
        public var lines: [NotedSpot.Line]
        public var drawn: [NotedSpot.Drawn]
        /// What `CaptionCheck` finds wrong with the lines of today, and with the noted ones.
        public var faults: [CaptionCheck.Fault]
        public var faultsThen: [CaptionCheck.Fault]
    }

    public let spot: NotedSpot
    public let piece: SongEntry
    /// The song's notes are not the ones it had when the spot was noted.
    public let songChanged: Bool
    private let audit: CaptionAudit
    private let numbers: [String: Int]
    /// Most of a note's moments are in one passage: it is prepared once.
    private var passages: [NotedSpot.Passage: (shown: CaptionAudit.Shown, captions: HandCaptions, guide: HandGuide.Prepared)] = [:]

    /// Nil for a note without a place, or in a piece this app cannot make.
    public init?(_ spot: NotedSpot, songs: [SongEntry]) {
        guard let place = spot.place else { return nil }
        let size = spot.screen?.handSize ?? .average
        guard let found = place.piece(in: songs, handSize: size) else { return nil }
        self.spot = spot
        piece = found.song
        songChanged = !place.scoreHash.isEmpty && place.scoreHash != Replay.hash(found.song.score)
        audit = CaptionAudit(piece: found.song, size: size, kept: found.easier.map { Set($0.keptNoteIds) })
        numbers = ChordFingers.suggested(for: found.song.score, size: size)
    }

    /// Nil when no notes come due at that moment any more.
    public func now(_ m: NotedSpot.Moment) -> Now? {
        let p = m.passage
        guard p.first <= p.last, piece.score.measures.indices.contains(p.first), piece.score.measures.indices.contains(p.last) else { return nil }
        // Before Start the notes are placed at the chosen speed; the audit's Wait for me is at full speed. Only the first
        // notes count there, and they start the passage at any speed.
        let ready = passages[p] ?? audit.prepared(.init(measures: p.first...p.last, hand: p.hand, tempoPercent: p.inTime ? p.tempoPercent : nil))
        passages[p] = ready
        let (shown, captions, guide) = ready
        guard let i = m.kind == .beforeStart ? shown.groups.indices.first : shown.groups.firstIndex(where: { $0.key == m.atUs }) else { return nil }
        let at = shown.groups[i].key, next = i + 1 < shown.groups.count && !m.nextHidden ? shown.groups[i + 1].key : nil
        let lines = m.kind == .beforeStart ? captions.startLines : captions.lines(atUs: at, nextAtUs: next, wentBackTo: m.wentBackToUs, slipped: m.slipped == true)
        let full = PracticeHands(shapes: guide.shapes(atUs: at), due: shown.groups[i].value, cues: lines, chordNumbers: numbers)
        // In a lesson a hand's line and picture may be left out, or the picture have no keys: today's app is asked for the same.
        let lesson = spot.place?.lesson != nil
        let gone = lesson ? Set(full.parts.map(\.hand)).subtracting(m.drawn.map(\.hand)) : []
        func drawn(_ h: PracticeHands) -> [NotedSpot.Drawn] { h.parts.map { .init(hand: $0.hand, tips: $0.tips) } }
        let less: [Set<Hand>] = lesson ? [[], [.left], [.right], [.left, .right]] : [[]]
        let hands = less.map { full.showing(bare: $0, gone: gone) }.first { drawn($0) == m.drawn } ?? full.showing(bare: [], gone: gone)
        let names = Dictionary(piece.score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a })
        let today = lines.filter { !gone.contains($0.hand) }.map { NotedSpot.Line(hand: $0.hand, text: $0.sentence) }
        func faults(_ said: [NotedSpot.Line]) -> [CaptionCheck.Fault] {
            var out: [CaptionCheck.Fault] = []
            for h in shown.hands {
                guard let text = said.first(where: { $0.hand == h.hand })?.text else { continue }
                var moments = h.moments
                moments[i].line = text
                let back = m.wentBackToUs.flatMap { b in shown.groups.firstIndex { $0.key >= b } }
                // As in `CaptionAudit.check`: where the hand begins, or begins again, its line is one that waits for it.
                let first = back.flatMap { b in moments.indices.first { $0 >= b && !moments[$0].notes.isEmpty } }
                let begins = m.kind == .beforeStart || first.map { i <= $0 } == true
                for f in CaptionCheck.check(moments, hand: h.hand, inTime: p.inTime && !begins, wentBackTo: back).faults where f.index == i && !out.contains(f.fault) {
                    out.append(f.fault)
                }
            }
            return out
        }
        return Now(notes: NotedSpot.notes(shown.groups[i].value, hands: hands, names: names, chordNumbers: numbers), lines: today,
                   drawn: drawn(hands), faults: faults(today), faultsThen: faults(m.lines))
    }
}
