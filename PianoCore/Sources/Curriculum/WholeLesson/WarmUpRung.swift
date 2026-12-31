import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// The key a warm-up is played in.
public struct WarmUpKey: Hashable, Sendable {
    public let tonic: NoteName
    public let type: ScaleType
    public init(_ tonic: NoteName, _ type: ScaleType) { self.tonic = tonic; self.type = type }
    static func major(_ s: Step) -> WarmUpKey { WarmUpKey(NoteName(s), .major) }

    /// "G major", "A minor".
    public var name: String { "\(tonic) \(type == .major ? "major" : "minor")" }
    var isMinor: Bool { type != .major }
    var fifths: Int { isMinor ? Theory.fifths(minorTonic: tonic) : Theory.fifths(majorTonic: tonic) }

    /// The song's own key, with the seventh note as the song has it (`WarmUp.scaleType`).
    public static func of(_ song: SongEntry) -> WarmUpKey {
        let first = song.score.measures.first
        let fifths = first?.keyFifths ?? 0
        return first?.minor == true ? WarmUpKey(Theory.minorTonic(fifths: fifths), WarmUp.scaleType(for: song)) : WarmUpKey(Theory.majorTonic(fifths: fifths), .major)
    }
}

/// The warm-ups that grow (docs/WHOLE-LESSON.md): eighteen and 6b, in the order music schools use, made here from scales, chords
/// and five-key patterns. Notes, fingers, words and speeds are drafts of our own: no teacher has checked them.
public struct WarmUpRung: Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Hashable, Sendable {
        case fiveKeys, short, fiveAndChord, scale, opposite, chordPlaces, threeScales, louder, twoOctaves, everyKey, twoOpposite, twoTogether
        // From 13 on (docs/technique/SCALE-LESSONS.md, part 7). Progress is saved by these names: add at the end only.
        case twoOctavesFlowing, oppositeFlowing, togetherFlowing, togetherKeys, arpeggio, twoOctavesFaster
        /// 6b, the short form of the arpeggio (docs/technique/RESEARCH-ADDITIONS.md).
        case brokenChord
    }
    /// What the learner reads beside it: 1 to 18, and 6b, which came later and stands between 6 and 7. So the others kept
    /// their numbers, and `WholeLessonProgress.firstRung`, which is saved as a number, its meaning.
    public struct Number: Hashable, Comparable, Sendable, ExpressibleByIntegerLiteral, CustomStringConvertible {
        let main: Int, letter: String
        public init(_ main: Int, _ letter: String = "") { self.main = main; self.letter = letter }
        public init(integerLiteral n: Int) { self.init(n) }
        public static let sixB = Number(6, "b")
        public var description: String { "\(main)\(letter)" }
        /// "3 of 18"; "6b" by itself, because the last one is still number 18.
        public var ofAll: String { letter.isEmpty ? "\(main) of \(WarmUpRung.count)" : description }
        public static func < (a: Number, b: Number) -> Bool { (a.main, a.letter) < (b.main, b.letter) }
    }
    public let kind: Kind
    public var id: String { kind.rawValue }
    public var number: Number { kind == .brokenChord ? .sixB : Number(Kind.allCases.firstIndex(of: kind)! + 1) }

    /// In the order they come: by their numbers, not by the order of their saved names.
    public static let all: [WarmUpRung] = Kind.allCases.map(WarmUpRung.init).sorted { $0.number < $1.number }
    /// The last number, for every "number 3 of …".
    public static let count = 18
    public static func of(_ id: String?) -> WarmUpRung? { all.first { $0.id == id } }

    /// Two of them are touch lessons (docs/TOUCH-LESSONS.md): the name of the lesson (`TouchLesson.Kind`).
    public var touchLesson: String? { kind == .short ? "short" : kind == .louder ? "louder" : nil }

    public var title: String {
        switch kind {
        case .fiveKeys: return "Five keys, joined"
        case .short: return "Short and light"
        case .fiveAndChord: return "Five keys, then their chord"
        case .scale: return "The C major scale"
        case .opposite: return "C major in opposite directions"
        case .chordPlaces: return "One chord in three places"
        case .threeScales: return "Scales in G, F and A minor"
        case .louder: return "Louder and softer"
        case .twoOctaves: return "Two octaves, one hand"
        case .everyKey: return "The scale with every key"
        case .twoOpposite: return "Two octaves in opposite directions"
        case .twoTogether: return "Two octaves, both hands the same way"
        case .twoOctavesFlowing: return "Two octaves, one hand, two keys a beat"
        case .oppositeFlowing: return "Opposite directions, two keys a beat"
        case .togetherFlowing: return "Two octaves, both hands, two keys a beat"
        case .togetherKeys: return "Both hands in G, A minor and D minor"
        case .arpeggio: return "An arpeggio over two octaves, one hand"
        case .brokenChord: return "One chord, one key at a time"
        case .twoOctavesFaster: return "Two octaves, one hand, a little faster"
        }
    }

    /// What to play, in one sentence.
    public func what(in key: WarmUpKey) -> String {
        let each = "first the right hand, then the left"
        switch kind {
        case .fiveKeys: return "Five keys up and down in \(key.name), joined: \(each)."
        case .fiveAndChord: return "Five keys up and down in \(key.name), then their chord: \(each)."
        case .scale, .threeScales: return "The \(key.name) scale, up and down: \(each)."
        case .opposite: return "The \(key.name) scale, both hands: away from each other, and back."
        case .chordPlaces: return "The \(key.name) chord in three places, up and down: \(each)."
        case .twoOctaves: return "The \(key.name) scale over two octaves, up and down: \(each)."
        case .everyKey: return "Every key from C to C, up and down: \(each)."
        case .twoOpposite: return "The \(key.name) scale over two octaves, both hands: away from each other, and back."
        case .twoTogether, .togetherKeys: return "The \(key.name) scale over two octaves, both hands the same way."
        case .twoOctavesFlowing: return "The \(key.name) scale over two octaves, two keys to a beat: \(each)."
        case .oppositeFlowing: return "The \(key.name) scale, both hands, two keys to a beat: away from each other, and back."
        case .togetherFlowing: return "The \(key.name) scale over two octaves, both hands the same way, two keys to a beat."
        case .arpeggio: return "The \(key.name) chord, one key at a time over two octaves, up and down: \(each)."
        case .brokenChord: return "The \(key.name) chord, one key at a time over one octave, up and down: \(each)."
        case .twoOctavesFaster: return "The \(key.name) scale over two octaves, a little faster: \(each)."
        case .short, .louder: return "The touch lesson “\(title)”."
        }
    }

    /// Beats a minute when it is played from memory. One key a beat, or two where `isFlowing`; a chord lasts two beats.
    public var bpm: Int {
        switch kind {
        case .togetherFlowing: return 44
        case .twoOctavesFlowing, .oppositeFlowing: return 52
        case .fiveKeys, .fiveAndChord, .opposite, .chordPlaces, .short, .louder, .arpeggio, .brokenChord: return 60
        case .scale, .threeScales, .twoOctavesFaster: return 66
        case .twoOpposite, .twoTogether: return 72
        case .twoOctaves, .everyKey, .togetherKeys: return 80
        }
    }
    /// Two keys to a beat.
    public var isFlowing: Bool { [.twoOctavesFlowing, .oppositeFlowing, .togetherFlowing, .twoOctavesFaster].contains(kind) }

    /// Days it has to go from memory. Seven and sixteen have three scales, and each has its day.
    public var days: Int { [.threeScales, .togetherKeys].contains(kind) ? 3 : 2 }

    // MARK: The key

    /// Whether this key sits well: the thumb and the little finger on white keys for five keys, and for the scales over
    /// two octaves the usual fingers, which begin with the thumb and the little finger.
    func fits(_ key: WarmUpKey) -> Bool {
        switch kind {
        case .fiveKeys, .fiveAndChord: return key.tonic.alter == 0 && key.tonic.up(letters: 4, semitones: 7).alter == 0
        // All white keys: in its other places the thumb and the little finger take the other notes of the chord too.
        case .chordPlaces, .brokenChord: return key.tonic.alter == 0 && key.tonic.up(letters: 2, semitones: key.isMinor ? 3 : 4).alter == 0 && key.tonic.up(letters: 4, semitones: 7).alter == 0
        case .twoOctaves, .twoTogether, .twoOctavesFlowing, .togetherFlowing, .twoOctavesFaster:
            guard key.tonic.alter == 0, let r = Theory.scaleFingering(tonic: key.tonic, type: key.type, hand: .right), let l = Theory.scaleFingering(tonic: key.tonic, type: key.type, hand: .left) else { return false }
            return r[0] == 1 && l[0] == 5
        case .threeScales: return [WarmUpRung.g, WarmUpRung.f].contains(key) || key.isMinor && key.tonic == NoteName(.a)
        case .togetherKeys: return key == WarmUpRung.g || key.isMinor && [NoteName(.a), NoteName(.d)].contains(key.tonic)
        case .scale, .opposite, .twoOpposite, .everyKey, .short, .louder, .oppositeFlowing, .arpeggio: return false
        }
    }
    private static let c = WarmUpKey.major(.c), g = WarmUpKey.major(.g), f = WarmUpKey.major(.f), d = WarmUpKey.major(.d)
    private static let a = WarmUpKey(NoteName(.a), .harmonicMinor), dMinor = WarmUpKey(NoteName(.d), .harmonicMinor)

    /// Today's key: the song's where it sits well, else C major. Three, seven, fourteen and sixteen go on to a new key each day:
    /// `had` are the keys it went from memory in.
    public func key(for song: SongEntry?, had: [String] = []) -> WarmUpKey {
        let own = song.map(WarmUpKey.of).flatMap { fits($0) ? $0 : nil }
        switch kind {
        // C was the key of the first ones.
        case .fiveAndChord: return pick([own].compactMap { $0 }.filter { $0 != WarmUpRung.c } + [WarmUpRung.g, WarmUpRung.f, WarmUpRung.d], had)
        case .threeScales: return pick([own].compactMap { $0 } + [WarmUpRung.g, WarmUpRung.f, WarmUpRung.a], had)
        case .oppositeFlowing: return pick([WarmUpRung.c, WarmUpRung.g], had)
        case .togetherKeys: return pick([own].compactMap { $0 } + [WarmUpRung.g, WarmUpRung.a, WarmUpRung.dMinor], had)
        default: return own ?? WarmUpRung.c
        }
    }
    /// Every key it can come in with this song, in their order.
    public func keysOffered(_ song: SongEntry?) -> [WarmUpKey] {
        guard touchLesson == nil else { return [] }
        var out: [WarmUpKey] = []
        while case let k = key(for: song, had: out.map(\.name)), !out.contains(k) { out.append(k) }
        return out
    }
    private func pick(_ keys: [WarmUpKey], _ had: [String]) -> WarmUpKey { keys.first { !had.contains($0.name) } ?? keys[0] }

    // MARK: The notes

    /// The warm-up as a small piece. Nil for the two touch lessons, which have their own notes.
    public func entry(in key: WarmUpKey) -> SongEntry? {
        // Lengths are in half beats.
        typealias Struck = (keys: [(pitch: SpelledPitch, finger: Int)], halves: Int)
        func line(_ notes: [SpelledPitch], _ fingers: [Int]) -> [Struck] { zip(notes, fingers).map { ([(pitch: $0, finger: $1)], isFlowing ? 1 : 2) } }
        /// Up and back, the top once; the last note lasts to the end of its bar.
        func there(_ up: [Struck]) -> [Struck] { up + up.reversed().dropFirst() }
        func scale(_ hand: Hand, octaves: Int) -> [Struck] {
            let up = Theory.scalePitches(key.tonic, key.type, from: hand == .right ? 60 : 48, octaves: octaves)
            guard let f = Theory.scaleFingering(tonic: key.tonic, type: key.type == .major ? .major : .naturalMinor, hand: hand) else { return [] }
            // The next octave goes on from the thumb: 1 2 3 1 2 3 4, 1 2 3 …; in the left hand 5 4 3 2 1 3 2, 1 4 3 …
            return there(line(up, octaves == 1 ? f : hand == .right ? f.dropLast() + f : f + [4, 3, 2, 1, 3, 2, 1]))
        }
        /// The chord's three notes, octave after octave; the fingers of lesson p7.6.
        func arpeggio(_ hand: Hand) -> [Struck] {
            let s = Theory.scalePitches(key.tonic, key.type, from: hand == .right ? 60 : 36, octaves: 2)
            return there(line([0, 2, 4, 7, 9, 11, 14].map { s[$0] }, hand == .right ? [1, 2, 3, 1, 2, 3, 5] : [5, 4, 2, 1, 4, 2, 1]))
        }
        /// The same over one octave, with the fingers the London College gives for C major and A minor.
        func broken(_ hand: Hand) -> [Struck] {
            let s = Theory.scalePitches(key.tonic, key.type, from: hand == .right ? 60 : 48)
            return there(line([0, 2, 4, 7].map { s[$0] }, hand == .right ? [1, 2, 3, 5] : [5, 4, 2, 1]))
        }
        /// Away from the middle: the right hand up from C4, the left hand down from C3.
        func away(octaves: Int) -> (right: [Struck], left: [Struck]) {
            let right = scale(.right, octaves: octaves)
            let down = Theory.scalePitches(key.tonic, key.type, from: 48 - 12 * octaves, octaves: octaves).reversed()
            let thumbFirst = octaves == 1 ? [1, 2, 3, 1, 2, 3, 4, 5] : [1, 2, 3, 1, 2, 3, 4, 1, 2, 3, 1, 2, 3, 4, 5]
            return (right, there(line(Array(down), thumbFirst)))
        }
        func five(_ hand: Hand) -> [Struck] {
            let up = Array(Theory.scalePitches(key.tonic, key.type, from: hand == .right ? 60 : 48).prefix(5))
            return there(line(up, hand == .right ? [1, 2, 3, 4, 5] : [5, 4, 3, 2, 1]))
        }
        func chord(_ hand: Hand, place: Int, beats: Int) -> Struck {
            let s = Theory.scalePitches(key.tonic, key.type, from: hand == .right ? 60 : 48, octaves: 2)
            let keys = [[0, 2, 4], [2, 4, 7], [4, 7, 9]][place].map { s[$0] }
            let f = FingeringRules.chordFingers(keys.map(\.midi), hand: hand) ?? (hand == .right ? [1, 3, 5] : [5, 3, 1])
            return (zip(keys, f).map { (pitch: $0, finger: $1) }, beats * 2)
        }
        func every(_ hand: Hand) -> [Struck] {
            let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B", "C"], octave = hand == .right ? 4 : 3
            let up = names.enumerated().compactMap { SpelledPitch("\($1)\($0 == 12 ? octave + 1 : octave)") }
            // The third finger on every black key; the thumb and the second finger where two white keys meet.
            return there(line(up, hand == .right ? [1, 3, 1, 3, 1, 2, 3, 1, 3, 1, 3, 1, 2] : [1, 3, 1, 3, 2, 1, 3, 1, 3, 1, 3, 2, 1]))
        }

        var right: [Struck] = [], left: [Struck] = [], isEach = true
        switch kind {
        case .short, .louder: return nil
        case .fiveKeys: right = five(.right); left = five(.left)
        case .fiveAndChord:
            right = five(.right).dropLast() + [chord(.right, place: 0, beats: 4)]
            left = five(.left).dropLast() + [chord(.left, place: 0, beats: 4)]
        case .scale, .threeScales: right = scale(.right, octaves: 1); left = scale(.left, octaves: 1)
        case .chordPlaces:
            func places(_ h: Hand) -> [Struck] { [0, 1, 2, 1].map { chord(h, place: $0, beats: 2) } + [chord(h, place: 0, beats: 4)] }
            right = places(.right); left = places(.left)
        case .twoOctaves, .twoOctavesFlowing, .twoOctavesFaster: right = scale(.right, octaves: 2); left = scale(.left, octaves: 2)
        case .everyKey: right = every(.right); left = every(.left)
        case .arpeggio: right = arpeggio(.right); left = arpeggio(.left)
        case .brokenChord: right = broken(.right); left = broken(.left)
        case .opposite, .twoOpposite, .oppositeFlowing: (right, left) = away(octaves: kind == .twoOpposite ? 2 : 1); isEach = false
        case .twoTogether, .togetherFlowing, .togetherKeys: right = scale(.right, octaves: 2); left = scale(.left, octaves: 2); isEach = false
        }

        /// In bars of four beats.
        func written(_ notes: [Struck]) -> [String] {
            var bars: [[String]] = [[]], at = 0
            for (i, n) in notes.enumerated() {
                if at == 8 { bars.append([]); at = 0 }
                let halves = i == notes.count - 1 ? 8 - at : n.halves
                let keys = n.keys.map { k -> String in
                    let p = k.pitch
                    return p.step.letter + String(repeating: p.alter > 0 ? "#" : "b", count: abs(p.alter)) + "\(p.octave)/\(k.finger)"
                }
                let length = [1: "e", 2: "q", 3: "q.", 4: "h", 6: "h.", 8: "w"][halves]!
                // One key: "C4:q/1"; a chord: "[C4/1 E4/3 G4/5]:h".
                let one = keys[0].split(separator: "/")
                bars[bars.count - 1].append(keys.count == 1 ? "\(one[0]):\(length)/\(one[1])" : "[\(keys.joined(separator: " "))]:\(length)")
                at += halves
            }
            return bars.map { $0.joined(separator: " ") }
        }
        let r = written(right), l = written(left)
        func rest(_ n: Int) -> [String] { Array(repeating: "r:w", count: n) }
        let source = SongSource(title: title, keyFifths: kind == .everyKey ? 0 : key.fifths, minor: kind != .everyKey && key.isMinor, tempo: bpm,
                                rh: (isEach ? r + rest(l.count) : r).joined(separator: " | "), lh: (isEach ? rest(r.count) + l : l).joined(separator: " | "))
        guard let score = try? TinyNotation.parse(source) else { return nil }
        return SongEntry(id: "rung-\(id)-\(key.tonic.ascii)\(key.isMinor ? "m" : "")", origin: .bundled, level: 1, score: score,
                         intent: MusicalIntent(melody: MusicalIntent.Melody.none, touch: .legato, dynamics: .even))
    }
}
