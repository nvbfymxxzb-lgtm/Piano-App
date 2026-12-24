import Foundation
import MusicModel
import TheoryKit

/// What the learner typed on "A song from its chords": the name, the parts with a box for each chord, their order, and
/// how the song goes. A value, so Undo is a list of earlier ones. The music is made from it by `ChordMusic`.
public struct ChordSheet: Codable, Hashable, Sendable {
    /// How the bars are counted.
    public enum Beats: String, Codable, CaseIterable, Hashable, Sendable {
        case four = "4/4", three = "3/4", six = "6/8"

        public var title: String {
            switch self {
            case .four: return "4 to a bar"
            case .three: return "3 to a bar"
            case .six: return "6/8"
            }
        }
        var length: Rational { self == .four ? Rational(1, 1) : Rational(3, 4) }
        /// Counted beats in a bar: a slow rock ballad in 6/8 has two big ones.
        public var count: Int { self == .four ? 4 : self == .three ? 3 : 2 }
        /// The score's speed is in quarter notes a minute; in 6/8 the learner taps dotted quarters.
        func quarterNotes(_ perMinute: Int) -> Int {
            self == .six ? Int((Double(perMinute) * 1.5).rounded()) : perMinute
        }
    }

    /// One chord and how long it lasts.
    public struct Box: Hashable, Sendable {
        /// The name as typed, at most `longestName` letters.
        public var text: String
        /// In quarters of a bar: 2 is half a bar, 4 a bar, 8 two bars. 1 and 3 come only from a pasted page's bar lines.
        public var length: Int
        public init(_ text: String, length: Int = 4) {
            // Letters, numbers and the signs chord names use. A space or a colon would split it when it is saved.
            let kept = text.unicodeScalars.filter { $0.properties.isAlphabetic || $0.properties.numericType != nil || "#♯♭/+-°ºøΔ△().,'?!*&".unicodeScalars.contains($0) }
            self.text = kept.isEmpty ? "?" : String(String.UnicodeScalarView(kept.prefix(ChordSheet.longestName)))
            self.length = ChordSheet.lengths.contains(length) ? length : 4
        }
        public var reading: ChordReading { ChordReading.read(text, anyCase: true) }
        /// The name on the box: the app's spelling of a chord it knows, else what was typed.
        public var shown: String {
            switch reading {
            case .chord(let c): return c.symbol
            case .rest: return "N.C."
            case .unknown: return text
            }
        }
    }

    public struct Part: Hashable, Identifiable, Sendable {
        public var id: String
        public var name: String
        public var boxes: [Box]
        public init(id: String, name: String, boxes: [Box] = []) {
            self.id = id; self.name = String(name.prefix(ChordSheet.longestPartName)); self.boxes = boxes
        }
    }

    public var name: String
    public var parts: [Part]
    /// The parts as they are played, by id.
    public var order: [String]
    public var beats: Beats
    /// Counted beats a minute.
    public var speed: Int
    /// The key the learner chose. Nil: worked out from the chords.
    public var chosenKey: ChordKey?
    /// How far "Move all the chords" has moved them from what was typed, in semitones.
    public var moved: Int
    /// The capo a pasted page named: the recording sounds this many semitones above the chords as typed. 0 for none.
    public var capo: Int
    /// How it is played. Nil until chosen: the app picks one for the learner's level.
    public var way: ChordWay?

    public init(name: String = "", parts: [Part] = [Part(id: "1", name: "Verse")], order: [String] = ["1"], beats: Beats = .four,
                speed: Int = 80, chosenKey: ChordKey? = nil, moved: Int = 0, capo: Int = 0, way: ChordWay? = nil) {
        self.name = name; self.parts = parts; self.order = order; self.beats = beats; self.speed = speed
        self.chosenKey = chosenKey; self.moved = moved; self.capo = capo; self.way = way
    }

    // MARK: Limits

    static let lengths = [1, 2, 3, 4, 8]
    static let longestName = 12, longestPartName = 24, longestTitle = 60
    /// Bars in the whole song. A longer one draws slowly, and few songs are longer.
    public static let mostBars = 200
    public static let mostParts = 16
    public static let speeds = 30...220
    public static let moves = -6...6

    // MARK: Reading it

    public func part(_ id: String) -> Part? { parts.first { $0.id == id } }
    public func bars(of part: Part) -> Int { ChordSheet.pack(part.boxes, beats: beats).count }
    /// Bars in the whole song, in its order.
    public var barCount: Int {
        let each = Dictionary(parts.map { ($0.id, bars(of: $0)) }, uniquingKeysWith: { a, _ in a })
        return order.reduce(0) { $0 + (each[$1] ?? 0) }
    }
    public var seconds: Double { Double(barCount * beats.count) * 60 / Double(max(speed, 1)) }
    /// Every chord played, in order, once for each time its box comes.
    var played: [TypedChord] { order.compactMap(part).flatMap(\.boxes).compactMap(\.reading.chord) }
    public var hasUnknown: Bool { order.compactMap(part).contains { $0.boxes.contains { $0.reading.help != nil } } }
    public var isEmpty: Bool { parts.allSatisfy(\.boxes.isEmpty) }

    /// What stops the song from being played, in one line, or nil when it is ready.
    public var problem: String? {
        if isEmpty { return "Put in the first chords." }
        if order.compactMap(part).allSatisfy({ $0.boxes.isEmpty }) { return "Put a part with chords in the order." }
        let marked = order.reduce(into: Set<String>()) { $0.insert($1) }.compactMap(part).flatMap(\.boxes).filter { $0.reading.help != nil }.count
        if marked > 0 { return marked == 1 ? "One box holds a chord the app does not know. Change it first." : "\(marked) boxes hold chords the app does not know. Change them first." }
        if played.isEmpty { return "Put in at least one chord." }
        if barCount > ChordSheet.mostBars { return "This is \(barCount) bars. The app takes up to \(ChordSheet.mostBars): take a part out of the order, or join some bars." }
        return nil
    }

    /// The semitones between these chords and the recording, if the chords as typed (with the page's capo) are the
    /// recording's: above it when positive.
    /// Counted the shorter way round: an octave apart is the same chords.
    public var fromRecording: Int {
        let by = ((moved - capo) % 12 + 12) % 12
        return by > 6 ? by - 12 : by
    }

    // MARK: Boxes to bars

    public struct Slot: Hashable, Sendable {
        /// Which of the part's boxes.
        public var box: Int
        /// In eighth notes from the start of the bar.
        public var start: Int
        public var length: Int
    }

    /// The part's bars, each with the boxes in it. The second bar of a chord that lasts two names the same box again.
    public func layout(of part: Part) -> [[Slot]] { ChordSheet.pack(part.boxes, beats: beats) }

    /// The bars the boxes fill. A box of a bar or more starts a new bar; shorter ones share one. A bar left short is
    /// filled by its last chord, so the bars always add up whatever is typed. Three beats divide two and one.
    static func pack(_ boxes: [Box], beats: Beats) -> [[Slot]] {
        let full = beats == .four ? 8 : 6
        var bars: [[Slot]] = []
        var open: [Slot] = []
        var at = 0
        func close() {
            guard !open.isEmpty else { return }
            open[open.count - 1].length = full - open[open.count - 1].start
            bars.append(open); open = []; at = 0
        }
        for (i, box) in boxes.enumerated() {
            if box.length >= 4 {
                close()
                for _ in 0..<(box.length / 4) { bars.append([Slot(box: i, start: 0, length: full)]) }
                continue
            }
            let eighths: Int
            switch beats {
            case .four: eighths = box.length * 2
            case .three: eighths = box.length == 1 ? 2 : box.length == 2 && at == 0 ? 4 : box.length == 2 ? 2 : 6
            case .six: eighths = 3
            }
            if at + eighths > full { close() }
            open.append(Slot(box: i, start: at, length: eighths))
            at += eighths
            if at >= full { close() }
        }
        close()
        return bars
    }

    /// Said when the music spells a chord otherwise than it was typed: A♯ in F major is written B♭. Nil when it never does.
    public var respelling: String? {
        let key = key
        for c in played {
            let written = key.spelled(c)
            guard written != c else { continue }
            let (typed, now) = written.root != c.root ? (c.root, written.root) : (c.bass ?? c.root, written.bass ?? written.root)
            return "In \(key.name) the music writes \(typed) as \(now): the same key on the piano."
        }
        return nil
    }

    /// How far the chords are moved from what was typed, in words.
    public var movedText: String {
        moved == 0 ? "As you typed them" : "\(abs(moved)) semitone\(abs(moved) == 1 ? "" : "s") \(moved > 0 ? "up" : "down")"
    }

    /// Said when the part no longer fits the recording: which way, and by how much.
    public var recordingText: String? {
        let by = fromRecording
        guard by != 0 else { return nil }
        return "The recording is \(abs(by)) semitone\(abs(by) == 1 ? "" : "s") \(by > 0 ? "lower" : "higher") than this, if you typed its chords, so it will not sound right played along."
    }

    // MARK: Changing it

    /// A name for a part that no other part has: "Verse", then "Verse 2".
    public func freeName(_ wanted: String, except id: String? = nil) -> String {
        let base = String(wanted.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ChordSheet.longestPartName))
        let taken = Set(parts.filter { $0.id != id }.map { $0.name.lowercased() })
        let start = base.isEmpty ? "Part" : base
        if !taken.contains(start.lowercased()) { return start }
        let stem = ChordSheet.stem(start)
        return (2...99).lazy.map { "\(stem) \($0)" }.first { !taken.contains($0.lowercased()) } ?? start
    }

    /// "Verse 2" without its number.
    static func stem(_ name: String) -> String {
        let words = name.split(separator: " ")
        guard words.count > 1, let last = words.last, Int(last) != nil else { return name }
        return words.dropLast().joined(separator: " ")
    }

    /// The parts most songs are made of, for the next one added.
    static let usualNames = ["Verse", "Chorus", "Bridge", "Intro", "Ending"]

    /// Adds a part, with the next usual name, at the end of the order. Returns its id.
    @discardableResult
    public mutating func addPart(named name: String? = nil, boxes: [Box] = []) -> String? {
        guard parts.count < ChordSheet.mostParts else { return nil }
        let used = Set(parts.map { $0.name.lowercased() })
        let next = ChordSheet.usualNames.first { !used.contains($0.lowercased()) } ?? "Part"
        let id = String((parts.compactMap { Int($0.id) }.max() ?? 0) + 1)
        parts.append(Part(id: id, name: freeName(name ?? next), boxes: boxes))
        order.append(id)
        return id
    }

    public mutating func removePart(_ id: String) {
        parts.removeAll { $0.id == id }
        order.removeAll { $0 == id }
        if parts.isEmpty { parts = [Part(id: "1", name: "Verse")]; order = ["1"] }
    }

    /// Moves every chord by some semitones and spells the names for the key it lands in. A marked box stays as typed.
    public mutating func move(by semitones: Int) {
        let to = min(max(moved + semitones, ChordSheet.moves.lowerBound), ChordSheet.moves.upperBound)
        let by = to - moved
        guard by != 0 else { return }
        let from = key, target = from.moved(by: by)
        for p in parts.indices {
            for b in parts[p].boxes.indices {
                guard case .chord(let c) = parts[p].boxes[b].reading else { continue }
                parts[p].boxes[b].text = target.spelled(from.move(c, to: target)).ascii
            }
        }
        if chosenKey != nil { chosenKey = target }
        moved = to
    }

    /// The key: the chosen one, else the one the chords fit best.
    public var key: ChordKey { chosenKey ?? 
        ChordKey.find(played.isEmpty ? parts.flatMap(\.boxes).compactMap(\.reading.chord) : played,
                      starts: order.compactMap(part).compactMap { $0.boxes.lazy.compactMap(\.reading.chord).first })
    }

    /// Moves the chords to where the recording sounds, by the page's capo: up by it, or down to the same chords when that is nearer.
    public mutating func moveToCapo() { move(by: (capo > 6 ? capo - 12 : capo) - moved) }

    /// "Fill in an example": a made-up song, so that every step of the page can be seen at once.
    public static let example = ChordSheet(
        name: "Paper Lanterns",
        parts: [Part(id: "1", name: "Verse", boxes: ["G", "D/F#", "Em", "C", "G", "D/F#", "Cadd9", "D"].map { Box($0) }),
                Part(id: "2", name: "Chorus", boxes: ["C", "G", "Am7", "Dsus4"].map { Box($0) }
                     + [Box("C"), Box("G"), Box("Am7", length: 2), Box("D", length: 2), Box("G")])],
        order: ["1", "2", "1", "2"], beats: .four, speed: 76)

    // MARK: Saving

    /// The boxes are saved as one line, "G D/F# Am7:2 D:2", so a song is small and can be read in the file.
    enum CodingKeys: String, CodingKey { case name, parts, order, beats, speed, key, moved, capo, way }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = String(try c.decode(String.self, forKey: .name).prefix(ChordSheet.longestTitle))
        parts = try c.decode([Part].self, forKey: .parts)
        order = try c.decode([String].self, forKey: .order)
        beats = try c.decode(Beats.self, forKey: .beats)
        speed = min(max(try c.decode(Int.self, forKey: .speed), ChordSheet.speeds.lowerBound), ChordSheet.speeds.upperBound)
        chosenKey = try c.decodeIfPresent(ChordKey.self, forKey: .key)
        moved = try c.decodeIfPresent(Int.self, forKey: .moved) ?? 0
        capo = try c.decodeIfPresent(Int.self, forKey: .capo) ?? 0
        way = try c.decodeIfPresent(ChordWay.self, forKey: .way)
        let ids = Set(parts.map(\.id))
        guard !parts.isEmpty, ids.count == parts.count, order.allSatisfy(ids.contains) else {
            throw DecodingError.dataCorruptedError(forKey: .order, in: c, debugDescription: "the order names a part that is not there")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(parts, forKey: .parts)
        try c.encode(order, forKey: .order)
        try c.encode(beats, forKey: .beats)
        try c.encode(speed, forKey: .speed)
        try c.encodeIfPresent(chosenKey, forKey: .key)
        if moved != 0 { try c.encode(moved, forKey: .moved) }
        if capo != 0 { try c.encode(capo, forKey: .capo) }
        try c.encodeIfPresent(way, forKey: .way)
    }
}

extension ChordSheet.Part: Codable {
    enum CodingKeys: String, CodingKey { case id, name, chords }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let line = try c.decode(String.self, forKey: .chords)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(String.self, forKey: .name),
                  boxes: line.split(separator: " ").map { word in
                      let halves = word.split(separator: ":", maxSplits: 1)
                      return ChordSheet.Box(String(halves[0]), length: halves.count > 1 ? Int(halves[1]) ?? 4 : 4)
                  })
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(boxes.map { $0.length == 4 ? $0.text : "\($0.text):\($0.length)" }.joined(separator: " "), forKey: .chords)
    }
}

/// The key a song is written in: how many sharps or flats, major or minor.
public struct ChordKey: Codable, Hashable, Sendable {
    public var fifths: Int
    public var minor: Bool
    public init(fifths: Int, minor: Bool = false) { self.fifths = min(max(fifths, -7), 7); self.minor = minor }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(fifths: try c.decode(Int.self, forKey: .fifths), minor: try c.decode(Bool.self, forKey: .minor))
    }

    public var name: String { Theory.keyName(fifths: fifths, minor: minor) }
    var tonic: NoteName { minor ? Theory.minorTonic(fifths: fifths) : Theory.majorTonic(fifths: fifths) }
    /// The seven notes of its signature.
    var notes: [NoteName] { Array(Theory.scale(Theory.majorTonic(fifths: fifths), .major).prefix(7)) }

    /// Every key to choose from, C major first, then up through the notes.
    public static func all(minor: Bool) -> [ChordKey] {
        let majors = [0, -5, 2, -3, 4, -1, 6, 1, -4, 3, -2, 5], minors = [-3, 4, -1, -6, 1, -4, 3, -2, 5, 0, -5, 2]
        return (minor ? minors : majors).map { ChordKey(fifths: $0, minor: minor) }
    }

    /// The chords the key's own notes make, up the scale, as buttons: in C major C, Dm, Em, F, G, Am, and B♭, which songs
    /// borrow. In a minor key, the major chord on the fifth note too.
    public var usualChords: [TypedChord] {
        let n = notes
        // The scale's degrees counted from the relative major, so a minor key shows its own chords in its own order.
        func major(_ i: Int) -> TypedChord { TypedChord(n[i], .major) }
        func small(_ i: Int) -> TypedChord { TypedChord(n[i], .minor) }
        if minor { return [small(5), major(0), small(1), small(2), TypedChord(n[2], .major), major(3), major(4)] }
        return [major(0), small(1), small(2), major(3), major(4), small(5), TypedChord(TypedChord.plain(n[0].up(letters: 6, semitones: 10)), .major)]
    }

    /// The twelve notes from C up, each with the name this key gives it: a sharp or a flat.
    public var everyNote: [NoteName] {
        (0..<12).map { pitch in
            notes.first { $0.pitchClass == pitch } ?? { let p = SpelledPitch.from(midi: 60 + pitch, preferFlats: fifths < 0); return NoteName(p.step, p.alter) }()
        }
    }

    // MARK: Spelling

    /// The chord's root and bass spelled as the key writes them: A♯ in F major is the B♭ of its signature. A note
    /// outside the key keeps the name typed for it unless the other one needs fewer sharps and flats.
    public func spelled(_ chord: TypedChord) -> TypedChord {
        func other(_ n: NoteName) -> NoteName {
            let p = SpelledPitch.from(midi: 60 + n.pitchClass, preferFlats: n.alter > 0)
            return NoteName(p.step, p.alter)
        }
        let own = Set(notes)
        var c = chord
        let alt = other(c.root)
        if alt != c.root, !own.contains(c.root) {
            func signs(_ root: NoteName) -> Int { TypedChord(root, c.kind).kind.tones.reduce(abs(root.alter)) { $0 + abs(root.up(letters: $1.letters, semitones: $1.semitones).alter) } }
            if own.contains(alt) || signs(alt) < signs(c.root) { c.root = alt }
        }
        if let b = c.bass {
            let fromChord = c.tones.first { $0.pitchClass == b.pitchClass }
            c.bass = fromChord ?? (own.contains(b) || !own.contains(other(b)) ? b : other(b))
        }
        return c
    }

    /// The key some semitones away, with the fewer sharps or flats.
    func moved(by semitones: Int) -> ChordKey {
        guard semitones % 12 != 0 else { return self }
        let target = ((tonic.pitchClass + semitones) % 12 + 12) % 12
        return ChordKey.candidates(minor: minor).filter { $0.tonic.pitchClass == target }.min { (abs($0.fifths), -$0.fifths) < (abs($1.fifths), -$1.fifths) } ?? self
    }

    /// The chord as far from the new key's first note as it was from this one's.
    func move(_ chord: TypedChord, to key: ChordKey) -> TypedChord {
        func moved(_ n: NoteName) -> NoteName {
            let letters = (n.step.rawValue - tonic.step.rawValue + 7) % 7
            let semitones = (n.pitchClass - tonic.pitchClass + 12) % 12
            return TypedChord.plain(key.tonic.up(letters: letters, semitones: semitones))
        }
        return TypedChord(moved(chord.root), chord.kind, bass: chord.bass.map(moved))
    }

    // MARK: Working it out

    static func candidates(minor: Bool) -> [ChordKey] { (-7...7).map { ChordKey(fifths: $0, minor: minor) } }

    /// The key the chords fit best: how many of them belong to it, how strongly each points to it, and whether the
    /// song and its parts start at home, and the song ends there. That is what tells E minor from G major, which share
    /// their chords. Rock songs borrow the major chord a step below home (B♭ in C), so that one
    /// counts for the key too. C major when there is nothing to go by.
    static func find(_ chords: [TypedChord], starts: [TypedChord] = []) -> ChordKey {
        guard let first = chords.first, let last = chords.last else { return ChordKey(fifths: 0) }
        // Semitones above home → how strongly a chord there says "this key", by whether its third is minor.
        let inMajor: [Int: (major: Double, minor: Double)] = [0: (3, -2), 5: (2, 0.3), 7: (2, 0), 9: (-0.5, 1.6), 2: (-0.3, 1.2), 4: (-0.4, 1.0), 10: (1, -1), 11: (-1, -0.5), 8: (0.2, -1), 3: (0.2, -1)]
        let inMinor: [Int: (major: Double, minor: Double)] = [0: (-1, 3), 5: (0.6, 1.8), 7: (1.6, 1.2), 8: (1.7, -1), 10: (1.8, -1), 3: (1.7, -1), 2: (0, 0.2)]
        var count: [TypedChord: Double] = [:]
        for c in chords { count[TypedChord(c.root, c.kind), default: 0] += 1 }
        let total = Double(chords.count)
        func score(_ key: ChordKey) -> Double {
            let home = key.tonic.pitchClass
            let table = key.minor ? inMinor : inMajor
            var sum = 0.0
            for (c, n) in count {
                let up = (c.root.pitchClass - home + 12) % 12
                let own = table[up] ?? (-1.5, -1.5)
                let isMinor = c.kind.tones.contains { $0.letters == 2 && $0.semitones == 3 }
                let hasThird = c.kind.tones.contains { $0.letters == 2 }
                sum += n * (hasThird ? (isMinor ? own.minor : own.major) : max(own.major, own.minor))
            }
            func atHome(_ c: TypedChord) -> Bool {
                c.root.pitchClass == home && (c.kind.tones.first?.semitones != (key.minor ? 4 : 3))
            }
            let homeStarts = starts.isEmpty ? 0 : Double(starts.filter(atHome).count) / Double(starts.count)
            return sum / total + (atHome(first) ? 0.8 : 0) + (atHome(last) ? 0.9 : 0) + 0.7 * homeStarts
        }
        // Of the two ways to write one key (F♯ or G♭), the one that agrees with the names typed, then fewer signs.
        func disagree(_ key: ChordKey) -> Int {
            let own = Set(key.notes)
            return count.keys.filter { $0.root.alter != 0 && !own.contains($0.root) && own.map(\.pitchClass).contains($0.root.pitchClass) }.count
        }
        let all = candidates(minor: false) + candidates(minor: true)
        let scored = all.map { ($0, score($0)) }
        let best = scored.map(\.1).max() ?? 0
        return scored.filter { $0.1 > best - 1e-9 }.map(\.0).min {
            // More than six signs only when there is no other way to write it.
            let a = (max(abs($0.fifths) - 6, 0), disagree($0), abs($0.fifths), $0.fifths), b = (max(abs($1.fifths) - 6, 0), disagree($1), abs($1.fifths), $1.fifths)
            return a < b
        } ?? ChordKey(fifths: 0)
    }
}
