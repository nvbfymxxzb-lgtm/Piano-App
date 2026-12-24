import Foundation
import MusicModel
import TheoryKit

/// A chord the learner typed: a root, a kind and, after a slash, the note for the bass. Its own type, because the
/// theory exercises and the names the app works out from notes loop over every `ChordQuality`
/// (docs/PLAY-FROM-CHORDS.md).
public struct TypedChord: Hashable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case major, minor, power, sixth, minorSixth, seventh, majorSeventh, minorSeventh, sus2, sus4, seventhSus4
        case add9, minorAdd9, ninth, majorNinth, minorNinth, diminished, diminishedSeventh, halfDiminished, augmented

        /// What is written after the root.
        public var suffix: String {
            switch self {
            case .major: return ""
            case .minor: return "m"
            case .power: return "5"
            case .sixth: return "6"
            case .minorSixth: return "m6"
            case .seventh: return "7"
            case .majorSeventh: return "maj7"
            case .minorSeventh: return "m7"
            case .sus2: return "sus2"
            case .sus4: return "sus4"
            case .seventhSus4: return "7sus4"
            case .add9: return "add9"
            case .minorAdd9: return "madd9"
            case .ninth: return "9"
            case .majorNinth: return "maj9"
            case .minorNinth: return "m9"
            case .diminished: return "dim"
            case .diminishedSeventh: return "dim7"
            case .halfDiminished: return "m7♭5"
            case .augmented: return "aug"
            }
        }

        /// The kinds with a button of their own on the page; the rest are under More.
        public static let buttons: [Kind] = [.minor, .seventh, .majorSeventh, .sus4, .add9, .power]

        /// This kind after a tap on one of the buttons: "m" and then "7" make m7, and a second tap takes it off again.
        public func tapped(_ button: Kind) -> Kind {
            let pairs: [(plain: Kind, minor: Kind)] = [(.major, .minor), (.seventh, .minorSeventh), (.sixth, .minorSixth), (.add9, .minorAdd9), (.ninth, .minorNinth)]
            let isMinor = pairs.contains { $0.minor == self }
            switch button {
            case .minor:
                for p in pairs { if p.plain == self { return p.minor }; if p.minor == self { return p.plain } }
                return self == .majorSeventh ? .minorSeventh : self == .majorNinth ? .minorNinth : .minor
            case .seventh:
                switch self {
                case .seventh: return .major
                case .minorSeventh: return .minor
                case .sus4: return .seventhSus4
                case .seventhSus4: return .sus4
                case .diminished: return .diminishedSeventh
                case .diminishedSeventh: return .diminished
                default: return isMinor ? .minorSeventh : .seventh
                }
            case .sus4:
                switch self {
                case .sus4: return .major
                case .seventhSus4: return .seventh
                case .seventh, .minorSeventh: return .seventhSus4
                default: return .sus4
                }
            case .add9: return self == .add9 ? .major : self == .minorAdd9 ? .minor : isMinor ? .minorAdd9 : .add9
            default: return self == button ? .major : button
            }
        }

        /// Whether the button's own part of the name is in this kind, to show it pressed.
        public func has(_ button: Kind) -> Bool {
            switch button {
            case .minor: return [.minor, .minorSeventh, .minorSixth, .minorAdd9, .minorNinth].contains(self)
            case .seventh: return [.seventh, .minorSeventh, .seventhSus4, .diminishedSeventh].contains(self)
            case .sus4: return self == .sus4 || self == .seventhSus4
            case .add9: return self == .add9 || self == .minorAdd9
            default: return self == button
            }
        }

        /// The chord's notes above its root, as letters and semitones, in the order third (or what stands for it),
        /// fifth, sixth or seventh, ninth. A ninth is written as the second: where it sounds is the hand's business.
        var tones: [(letters: Int, semitones: Int)] {
            switch self {
            case .major: return [(2, 4), (4, 7)]
            case .minor: return [(2, 3), (4, 7)]
            case .power: return [(4, 7)]
            case .sixth: return [(2, 4), (4, 7), (5, 9)]
            case .minorSixth: return [(2, 3), (4, 7), (5, 9)]
            case .seventh: return [(2, 4), (4, 7), (6, 10)]
            case .majorSeventh: return [(2, 4), (4, 7), (6, 11)]
            case .minorSeventh: return [(2, 3), (4, 7), (6, 10)]
            case .sus2: return [(1, 2), (4, 7)]
            case .sus4: return [(3, 5), (4, 7)]
            case .seventhSus4: return [(3, 5), (4, 7), (6, 10)]
            case .add9: return [(2, 4), (4, 7), (1, 2)]
            case .minorAdd9: return [(2, 3), (4, 7), (1, 2)]
            case .ninth: return [(2, 4), (4, 7), (6, 10), (1, 2)]
            case .majorNinth: return [(2, 4), (4, 7), (6, 11), (1, 2)]
            case .minorNinth: return [(2, 3), (4, 7), (6, 10), (1, 2)]
            case .diminished: return [(2, 3), (4, 6)]
            case .diminishedSeventh: return [(2, 3), (4, 6), (6, 9)]
            case .halfDiminished: return [(2, 3), (4, 6), (6, 10)]
            case .augmented: return [(2, 4), (4, 8)]
            }
        }

        /// The same chord among the nine the theory pages know, for hints and the warm-up. Nil when there is none.
        var quality: ChordQuality? {
            switch self {
            case .major: return .major
            case .minor: return .minor
            case .seventh: return .dominant7
            case .majorSeventh: return .major7
            case .minorSeventh: return .minor7
            case .diminished: return .diminished
            case .diminishedSeventh: return .diminished7
            case .halfDiminished: return .halfDiminished7
            case .augmented: return .augmented
            default: return nil
            }
        }

        /// The MusicXML kind, and the notes added to it.
        var musicXML: (kind: String, added: [Int]) {
            switch self {
            case .major: return ("major", [])
            case .minor: return ("minor", [])
            case .power: return ("power", [])
            case .sixth: return ("major-sixth", [])
            case .minorSixth: return ("minor-sixth", [])
            case .seventh: return ("dominant", [])
            case .majorSeventh: return ("major-seventh", [])
            case .minorSeventh: return ("minor-seventh", [])
            case .sus2: return ("suspended-second", [])
            case .sus4: return ("suspended-fourth", [])
            case .seventhSus4: return ("suspended-fourth", [7])
            case .add9: return ("major", [9])
            case .minorAdd9: return ("minor", [9])
            case .ninth: return ("dominant-ninth", [])
            case .majorNinth: return ("major-ninth", [])
            case .minorNinth: return ("minor-ninth", [])
            case .diminished: return ("diminished", [])
            case .diminishedSeventh: return ("diminished-seventh", [])
            case .halfDiminished: return ("half-diminished", [])
            case .augmented: return ("augmented", [])
            }
        }
    }

    public var root: NoteName
    public var kind: Kind
    /// The note after the slash, when it is not the root.
    public var bass: NoteName?

    public init(_ root: NoteName, _ kind: Kind = .major, bass: NoteName? = nil) {
        self.root = root; self.kind = kind
        self.bass = bass?.pitchClass == root.pitchClass ? nil : bass
    }

    /// The name as the app writes it: "F♯m7/C♯".
    public var symbol: String { root.description + kind.suffix + (bass.map { "/\($0)" } ?? "") }
    /// The same in plain letters, for saving: "F#m7/C#".
    public var ascii: String { root.ascii + kind.suffix.replacingOccurrences(of: "♭", with: "b") + (bass.map { "/\($0.ascii)" } ?? "") }

    /// The chord's notes from the root up, spelled from it, with a double sharp or flat written as the plain note.
    public var tones: [NoteName] { [root] + kind.tones.map { TypedChord.plain(root.up(letters: $0.letters, semitones: $0.semitones)) } }
    public var pitchClasses: Set<Int> { Set(tones.map(\.pitchClass)) }
    /// The note the left hand plays first. A bass that is one of the chord's own notes is spelled as the chord spells it.
    public var lowest: NoteName {
        guard let bass else { return root }
        return tones.first { $0.pitchClass == bass.pitchClass } ?? TypedChord.plain(bass)
    }

    /// The chord as the theory pages name it: only a kind they know, over one of its own notes.
    public var spec: ChordSpec? {
        guard let q = kind.quality else { return nil }
        guard let bass else { return ChordSpec(root: root.ascii, quality: q) }
        let own = ChordSpec(root: root.ascii, quality: q)
        guard let i = own.tones.firstIndex(where: { $0.pitchClass == bass.pitchClass }) else { return nil }
        return ChordSpec(root: root.ascii, quality: q, inversion: i)
    }

    /// The chord as a label to print above the music.
    public var harmonyLabel: HarmonyLabel {
        let x = kind.musicXML
        return HarmonyLabel(rootStep: root.step, rootAlter: root.alter, kind: x.kind, text: kind.suffix,
                            bassStep: bass?.step, bassAlter: bass?.alter ?? 0, added: x.added)
    }

    static func plain(_ n: NoteName) -> NoteName {
        guard abs(n.alter) > 1 else { return n }
        let p = SpelledPitch.from(midi: 60 + n.pitchClass, preferFlats: n.alter > 0)
        return NoteName(p.step, p.alter)
    }
}

/// What one typed name means.
public enum ChordReading: Hashable, Sendable {
    case chord(TypedChord)
    /// N.C.: no chord, a rest.
    case rest
    /// Not a name the app knows, with what to type instead.
    case unknown(ChordHelp)

    public var chord: TypedChord? { if case .chord(let c) = self { return c }; return nil }
    public var help: ChordHelp? { if case .unknown(let h) = self { return h }; return nil }

    /// Reads a chord name in any of the usual spellings: "F#m7", "Bbmaj7", "C-7", "GΔ", "Dsus", "A/C#", "N.C.".
    /// `anyCase`: a small letter may stand for the root ("em", "g7"), as people type.
    public static func read(_ text: String, anyCase: Bool = false) -> ChordReading {
        var s = plain(text)
        guard !s.isEmpty else { return .unknown(ChordHelp(text: text, message: startHelp, suggestion: nil)) }
        if ["nc", "n.c.", "n.c", "nochord"].contains(s.lowercased()) { return .rest }
        guard let (root, rest) = note(at: s, anyCase: anyCase) else {
            return .unknown(ChordHelp(text: text, message: startHelp, suggestion: nil))
        }
        s = rest
        var bass: NoteName?
        if let slash = s.lastIndex(of: "/") {
            let after = String(s[s.index(after: slash)...])
            if let (b, left) = note(at: after, anyCase: anyCase), left.isEmpty {
                bass = b
                s = String(s[..<slash])
            } else if after != "9" {
                let base = kinds[normal(String(s[..<slash]))].map { TypedChord(root, $0).symbol }
                return .unknown(ChordHelp(text: text, message: "After the slash goes one note for the left hand, such as C/G.", suggestion: base))
            }
        }
        var suffix = normal(s)
        // People type a small o for the ° of a diminished chord. Without a sharp or flat before it, "Go" and "Do" are words.
        if root.alter != 0, suffix == "o" { suffix = "dim" }
        if let kind = kinds[suffix] { return .chord(TypedChord(root, kind, bass: bass)) }
        let near = TypedChord(root, nearest(suffix), bass: bass).symbol
        return .unknown(ChordHelp(text: text, message: "The app does not know \(shown(text)). The nearest one it knows is \(near).", suggestion: near))
    }

    /// Whether a word is a root alone, "C" or "F#", and whether it is only what follows a root, "maj7".
    static func isBareRoot(_ text: String, anyCase: Bool) -> Bool { note(at: plain(text), anyCase: anyCase)?.1.isEmpty ?? false }
    static func isKind(_ text: String) -> Bool { kinds[normal(plain(text))].map { $0 != .major || text.count > 1 } ?? false }

    /// Whether a word on a pasted page is meant as a chord name, known or not: a capital letter from A to G, then only
    /// the signs, numbers and short words chord names are made of. "Am", "Cmaj13" and "G7(♯9)" are; "Add", "Go" and
    /// "Edge" are words.
    static func looksLikeChord(_ text: String) -> Bool {
        if case .unknown = read(text) {} else { return true }
        let s = plain(text)
        guard let (_, rest) = note(at: s, anyCase: false) else { return false }
        var left = Substring(rest.lowercased())
        let pieces = ["major", "maj", "minor", "min", "sus", "add", "dim", "aug", "alt", "omit", "no", "dom", "/", "(", ")", "#", "b", "+", "-", "°", "ø", "Δ".lowercased(), "m",
                      "0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
        while !left.isEmpty {
            if let p = pieces.first(where: { left.hasPrefix($0) }) { left = left.dropFirst(p.count); continue }
            // A bass note at the very end: "G13/B".
            if left.count == 1, rest.dropLast().last == "/", "abcdefg".contains(left) { return true }
            return false
        }
        return rest.contains { $0.isNumber } || rest.contains("/") || rest.count <= 1
    }

    private static let startHelp = "A chord starts with a letter from A to G, such as C, F♯m or B♭7."

    static func shown(_ text: String) -> String {
        String(text.prefix(ChordSheet.longestName)).replacingOccurrences(of: "#", with: "♯")
    }

    /// One spelling for the signs people paste, without spaces.
    private static func plain(_ text: String) -> String {
        var out = ""
        for c in text.prefix(40) {
            switch c {
            case "♯", "＃": out.append("#")
            case "♭": out.append("b")
            case "△", "∆", "▵": out.append("Δ")
            case "º", "˚": out.append("°")
            case "Ø", "∅": out.append("ø")
            case "–", "—", "−": out.append("-")
            case "∕", "⁄", "\\": out.append("/")
            default: if !c.isWhitespace && c != "*" && c != "," { out.append(c) }
            }
        }
        return out
    }

    /// A note name at the start, and what follows it.
    private static func note(at s: String, anyCase: Bool) -> (NoteName, String)? {
        guard let first = s.first, let step = Step(letter: first), first.isASCII, anyCase || first.isUppercase else { return nil }
        var rest = s.dropFirst()
        var alter = 0
        if let c = rest.first, c == "#" || c == "b" {
            alter = c == "#" ? 1 : -1
            rest = rest.dropFirst()
        }
        return (NoteName(step, alter), String(rest))
    }

    /// One spelling for a kind: brackets off, "M" and "Δ" as "maj", "min" and "-" as "m", then small letters.
    private static func normal(_ suffix: String) -> String {
        var s = suffix.filter { $0 != "(" && $0 != ")" && $0 != "." }
        if s == "Δ" { return "maj7" }
        s = s.replacingOccurrences(of: "Δ", with: "maj")
        var out = ""
        let chars = Array(s)
        for (i, c) in chars.enumerated() {
            // A lone capital M is "major"; the M of "Maj" and "Min" is only a capital.
            if c == "M", i + 1 >= chars.count || !"aAiI".contains(chars[i + 1]) { out += "maj" } else { out += c.lowercased() }
        }
        for (from, to) in [("major", "maj"), ("minor", "m"), ("min", "m"), ("dom", ""), ("diminished", "dim"), ("augmented", "aug")] {
            out = out.replacingOccurrences(of: from, with: to)
        }
        // "Cma7" and "Cmi7". "Cmadd9" is a minor chord with a ninth.
        if out.hasPrefix("ma"), out.dropFirst(2).first.map(\.isNumber) ?? true { out = "maj" + out.dropFirst(2) }
        if out.hasPrefix("mi") { out = "m" + out.dropFirst(2) }
        if out.hasPrefix("-") { out = "m" + out.dropFirst() }
        return out
    }

    private static let kinds: [String: TypedChord.Kind] = {
        let names: [TypedChord.Kind: [String]] = [
            .major: ["", "maj"], .minor: ["m"], .power: ["5", "no3"],
            .sixth: ["6", "maj6", "add6"], .minorSixth: ["m6", "madd6"],
            .seventh: ["7"], .majorSeventh: ["maj7", "j7"], .minorSeventh: ["m7"],
            .sus2: ["sus2"], .sus4: ["sus4", "sus", "4"], .seventhSus4: ["7sus4", "7sus", "sus7", "sus47"],
            .add9: ["add9", "add2", "2", "majadd9"], .minorAdd9: ["madd9", "madd2", "m2"],
            .ninth: ["9", "7add9"], .majorNinth: ["maj9", "maj7add9"], .minorNinth: ["m9", "m7add9"],
            .diminished: ["dim", "°", "mb5"], .diminishedSeventh: ["dim7", "°7", "o7"],
            .halfDiminished: ["m7b5", "m7-5", "ø", "ø7", "mb57"], .augmented: ["aug", "+", "#5", "+5", "maj#5"],
        ]
        var out: [String: TypedChord.Kind] = [:]
        for (kind, all) in names { for n in all { out[n] = kind } }
        return out
    }()

    /// The kind to try instead of one the app does not know: the same colour with less added to it.
    private static func nearest(_ suffix: String) -> TypedChord.Kind {
        let s = suffix
        let digits = s.contains { $0.isNumber }
        if s.contains("sus2") { return .sus2 }
        if s.contains("sus") { return s.contains("7") || s.contains("9") || s.contains("1") ? .seventhSus4 : .sus4 }
        if s.contains("dim") || s.contains("°") { return digits ? .diminishedSeventh : .diminished }
        if s.contains("ø") { return .halfDiminished }
        if s.hasPrefix("maj") { return digits ? .majorSeventh : .major }
        if s.hasPrefix("m") { return s.contains("maj") ? .minor : (digits ? .minorSeventh : .minor) }
        if s.contains("aug") || s.hasPrefix("+") { return .augmented }
        if s.hasPrefix("6") { return .sixth }
        if s.hasPrefix("5") { return .power }
        if s.hasPrefix("7") || s.hasPrefix("9") || s.hasPrefix("1") || s.contains("alt") { return .seventh }
        return .major
    }
}

/// Why a box is marked, and a name to type instead.
public struct ChordHelp: Hashable, Sendable {
    /// What was typed.
    public var text: String
    public var message: String
    /// "Cmaj7" for Cmaj13. Nil when nothing is close.
    public var suggestion: String?
}
