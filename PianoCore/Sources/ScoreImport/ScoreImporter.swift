import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import MusicModel

public struct ImportResult: Sendable {
    public var score: Score
    /// The MusicXML text to draw. For imported files this is the original file.
    public var displayXML: String
    /// Each imported note's `<note>` element in `displayXML`, counted from 0 in document order, so marks can be
    /// added to the drawn file (see `MusicXMLMarks`).
    public var noteElementIndex: [String: Int] = [:]
}

public enum ScoreImportError: Error, Equatable, CustomStringConvertible {
    case tooLarge
    case unsafeContent(String)
    case notMusicXML(String)
    case timewise
    case archive(String)
    case empty
    /// A number in the file is outside what a score can mean (review R5).
    case invalidValue(String)

    public var description: String {
        switch self {
        case .tooLarge: return "The file is larger than the 20 MB limit."
        case .unsafeContent(let why): return "The file was rejected for safety: \(why)."
        case .notMusicXML(let why): return "This is not a MusicXML score the app can read: \(why)."
        case .timewise: return "This file uses the 'timewise' MusicXML layout, which is not supported. Export it as partwise MusicXML."
        case .archive(let why): return "The compressed file could not be opened: \(why)."
        case .empty: return "The score has no notes."
        case .invalidValue(let why): return "The file has a value the app cannot use: \(why)."
        }
    }
}

public enum ScoreImporter {
    public static let maxBytes = 20 * 1024 * 1024
    public static let maxArchiveEntries = 200

    /// Reads a `.musicxml`, `.xml` or `.mxl` file.
    public static func importFile(data: Data, filename: String) throws -> ImportResult {
        guard data.count <= maxBytes else { throw ScoreImportError.tooLarge }
        let bytes = [UInt8](data)
        let isZip = bytes.count > 4 && bytes[0] == 0x50 && bytes[1] == 0x4b
        if isZip || filename.lowercased().hasSuffix(".mxl") {
            let entries: [ZipArchive.Entry]
            do { entries = try ZipArchive.entries(bytes, maxEntries: maxArchiveEntries, maxTotalBytes: maxBytes) }
            catch let f as Inflate.Failure { throw ScoreImportError.archive(f.reason) }
            var rootPath: String? = nil
            if let container = entries.first(where: { $0.name == "META-INF/container.xml" }) {
                let text = String(decoding: container.data, as: UTF8.self)
                if let r = text.range(of: "full-path=\"") {
                    let rest = text[r.upperBound...]
                    if let end = rest.firstIndex(of: "\"") { rootPath = String(rest[..<end]) }
                }
            }
            let entry = entries.first(where: { $0.name == rootPath })
                ?? entries.first(where: { !$0.name.hasPrefix("META-INF") && ($0.name.hasSuffix(".xml") || $0.name.hasSuffix(".musicxml")) })
            guard let entry else { throw ScoreImportError.archive("no score file inside the archive") }
            return try importXML(Data(entry.data), fallbackTitle: title(from: filename))
        }
        return try importXML(data, fallbackTitle: title(from: filename))
    }

    static func title(from filename: String) -> String {
        let base = (filename as NSString).lastPathComponent
        return (base as NSString).deletingPathExtension
    }

    public static func importXML(_ data: Data, fallbackTitle: String = "Untitled") throws -> ImportResult {
        guard data.count <= maxBytes else { throw ScoreImportError.tooLarge }
        let text = String(decoding: data, as: UTF8.self)
        if text.range(of: "<!ENTITY", options: .caseInsensitive) != nil {
            throw ScoreImportError.unsafeContent("it declares XML entities")
        }
        let delegate = MusicXMLParserDelegate()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        let ok = parser.parse()
        if let why = delegate.invalid { throw ScoreImportError.invalidValue(why) }
        if delegate.isTimewise { throw ScoreImportError.timewise }
        guard delegate.sawPartwise else {
            throw ScoreImportError.notMusicXML(ok ? "no <score-partwise> element" : (parser.parserError?.localizedDescription ?? "the XML is malformed"))
        }
        if !ok && delegate.measures.isEmpty { throw ScoreImportError.notMusicXML(parser.parserError?.localizedDescription ?? "the XML is malformed") }
        var score = delegate.finish(fallbackTitle: fallbackTitle)
        guard score.notes.contains(where: { !$0.isGrace }) else { throw ScoreImportError.empty }
        guard score.timingIsSafe() else {
            throw ScoreImportError.invalidValue("its note lengths are too fine, or the piece too long, to time exactly")
        }
        if !ok { score.warnings.append(ScoreWarning(code: "truncated", message: "The file ended unexpectedly; only the readable part was imported.")) }
        return ImportResult(score: score, displayXML: text, noteElementIndex: delegate.noteElementIndex)
    }
}

final class MusicXMLParserDelegate: NSObject, XMLParserDelegate {
    // Limits on numbers read from a file (review R5). Real scores sit far inside them; anything outside is
    // rejected before it reaches fraction arithmetic, so a hostile file returns an error instead of trapping.
    static let maxDivisions: Int64 = 40_320
    /// All note positions share the denominator 4 × lcm(divisions); keep it small enough for exact arithmetic.
    static let maxDivisionsLCM: Int64 = 1_000_000
    static let maxDurationWholeNotes: Int64 = 16
    static let maxMeasures = 10_000
    static let maxNotes = 200_000
    static let tempoRange = 10...600

    /// Why the file was rejected, when it was.
    var invalid: String?
    var divisionsLCM: Int64 = 1

    func reject(_ why: String, _ parser: XMLParser) {
        if invalid == nil { invalid = why }
        parser.abortParsing()
    }

    /// An integer from the file within `range`, or nil (and the file is rejected) when it is not one.
    func integer(_ text: String, _ range: ClosedRange<Int64>, _ what: String, _ parser: XMLParser) -> Int64? {
        guard let v = Int64(text), range.contains(v) else { reject("\(what) \"\(text.prefix(30))\" is outside \(range.lowerBound)…\(range.upperBound)", parser); return nil }
        return v
    }

    /// A tempo in quarter notes per minute from a file value, or nil when it is not finite or not a usable speed.
    static func tempo(_ bpm: Double) -> Int? {
        guard bpm.isFinite, bpm >= Double(tempoRange.lowerBound), bpm <= Double(tempoRange.upperBound) else { return nil }
        return Int(bpm.rounded())
    }

    static func lcm(_ a: Int64, _ b: Int64) -> Int64? {
        let g = Rational.gcd(a, b)
        let (m, overflow) = (a / max(g, 1)).multipliedReportingOverflow(by: b)
        return overflow ? nil : m
    }

    var sawPartwise = false
    var isTimewise = false
    var partIndex = -1
    var partCount = 0
    var title: String?
    var composer: String?

    var measures: [Measure] = []
    var notes: [ScoreNote] = []
    /// `<note>` elements seen so far, and each imported note's element number.
    var noteElements = 0
    var noteElementIndex: [String: Int] = [:]
    var warnings: [ScoreWarning] = []
    var unscored: Set<Int> = []
    var warned: Set<String> = []

    // Running state
    var divisions: Int64 = 1
    var time = TimeSignature(beats: 4, beatType: 4)
    var keyFifths = 0
    var minor = false
    var cursor = Rational.zero
    var maxCursor = Rational.zero
    var lastOnset = Rational.zero
    var voiceMap: [String: Int] = [:]
    var eventCount = 0
    var chordIndex = 0
    var activeEndings: [Int] = []
    var endingsStopAfterMeasure = false
    var octaveShiftActive = false
    var current: Measure?
    var stack: [String] = []
    var text = ""

    // Note state
    var inNote = false
    var nRest = false, nChord = false, nGrace = false, nCue = false, nOrnament = false
    var nStep: Step?, nAlter = 0, nOctave = 4
    var nDuration: Int64 = 0
    var nVoice = "1", nStaff = 1
    var nTieStart = false, nTieStop = false
    var nFinger: Int?
    var nSlurNumbers: [(String, Bool)] = []   // (number, isStart) in file order
    var nStaccato = false, nPhraseEnd = false, nSlurStart = false, nSlurStop = false
    /// Slurs still open on each staff, by slur number.
    var openSlurs: [Int: Set<String>] = [:]
    var dynamicMarks = 0
    var barlineLocation = "right"
    var pendingDuration: Int64 = 0
    var metronomeUnit: String?
    var metronomeDots = 0
    /// Precedence: an explicit <sound tempo> (exact playback speed) wins over a printed metronome mark in the same measure.
    var soundTempoInMeasure = false

    func warn(_ code: String, _ message: String, measure: Int? = nil, once: Bool = true) {
        if once { if warned.contains(code) { return }; warned.insert(code) }
        warnings.append(ScoreWarning(code: code, message: message, measureIndex: measure))
    }

    var parsingThisPart: Bool { partIndex == 0 }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
        stack.append(name)
        text = ""
        switch name {
        case "score-partwise": sawPartwise = true
        case "score-timewise": isTimewise = true; parser.abortParsing()
        case "part":
            partIndex += 1; partCount += 1
            if partIndex == 1 { warn("multiplePart", "The file has more than one part. Only the first part was imported.") }
        default: break
        }
        guard parsingThisPart else { return }
        switch name {
        case "measure":
            let index = measures.count
            var m = Measure(index: index, number: a["number"] ?? "\(index + 1)", length: time.length, time: time, keyFifths: keyFifths, minor: minor)
            m.isPickup = a["implicit"] == "yes" && index == 0
            m.endings = activeEndings
            current = m
            cursor = .zero; maxCursor = .zero; lastOnset = .zero; eventCount = 0
            soundTempoInMeasure = false
        case "note":
            inNote = true
            noteElements += 1
            nRest = false; nChord = false; nGrace = false; nCue = false; nOrnament = false
            nStep = nil; nAlter = 0; nOctave = 4; nDuration = 0; nVoice = "1"; nStaff = 1
            nTieStart = false; nTieStop = false; nFinger = nil
            nStaccato = false; nPhraseEnd = false; nSlurStart = false; nSlurStop = false; nSlurNumbers = []
        case "rest": if inNote { nRest = true }
        case "chord": if inNote { nChord = true }
        case "grace": if inNote { nGrace = true }
        case "cue": if inNote { nCue = true }
        case "tie":
            if inNote { if a["type"] == "start" { nTieStart = true } else if a["type"] == "stop" { nTieStop = true } }
        case "ornaments", "tremolo", "arpeggiate", "glissando", "slide":
            if inNote { nOrnament = true }
        case "staccato", "staccatissimo", "spiccato":
            if inNote { nStaccato = true }
        case "breath-mark", "caesura", "fermata":
            if inNote { nPhraseEnd = true }
        case "slur":
            if inNote, let type = a["type"], type == "start" || type == "stop" {
                nSlurNumbers.append((a["number"] ?? "1", type == "start"))
                if type == "start" { nSlurStart = true } else { nSlurStop = true }
            }
        case "wedge":
            if a["type"] == "crescendo" || a["type"] == "diminuendo" { dynamicMarks += 1 }
        case "p", "pp", "ppp", "mp", "mf", "f", "ff", "fff", "sf", "sfz", "fp", "rf", "rfz", "fz":
            if stack.dropLast().last == "dynamics" { dynamicMarks += 1 }
        case "barline": barlineLocation = a["location"] ?? "right"
        case "repeat":
            if a["direction"] == "forward" { current?.repeatStart = true } else if a["direction"] == "backward" { current?.repeatEnd = true }
        case "ending":
            let numbers = (a["number"] ?? "").split(whereSeparator: { $0 == "," || $0 == " " }).compactMap { Int($0) }
            if a["type"] == "start" {
                activeEndings = numbers
                current?.endings = numbers
            } else {
                endingsStopAfterMeasure = true
            }
        case "metronome":
            metronomeUnit = nil; metronomeDots = 0
        case "beat-unit-dot":
            metronomeDots += 1
        case "sound":
            if let t = a["tempo"], let raw = Double(t) {
                if let bpm = MusicXMLParserDelegate.tempo(raw) { current?.tempoBPM = bpm; soundTempoInMeasure = true }
                else { warn("tempoRange", "A tempo in the file is outside \(MusicXMLParserDelegate.tempoRange.lowerBound)–\(MusicXMLParserDelegate.tempoRange.upperBound) beats per minute and was ignored.", measure: current?.index) }
            }
            for jump in ["dacapo", "segno", "dalsegno", "coda", "tocoda", "fine"] where a[jump] != nil {
                warn("jumps", "The score has jumps (D.C., D.S., Coda or Fine). They are not followed; the music is played straight through.", measure: current?.index)
            }
        case "octave-shift":
            let type = a["type"] ?? ""
            if type == "stop" { octaveShiftActive = false } else {
                octaveShiftActive = true
                if let i = current?.index { unscored.insert(i) }
                warn("octaveShift", "The score uses 8va/8vb marks. Those measures are shown but not graded.", measure: current?.index)
            }
        case "transpose":
            warn("transpose", "The part is for a transposing instrument. Pitches may not match what a piano should play.")
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        defer { stack.removeLast(); text = "" }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = stack.count >= 2 ? stack[stack.count - 2] : ""
        if name == "work-title" || (name == "movement-title" && title == nil) { if !value.isEmpty { title = value } }
        if name == "creator" && composer == nil && !value.isEmpty { composer = value }
        guard parsingThisPart else { return }
        switch name {
        case "divisions":
            guard let v = integer(value, 1...MusicXMLParserDelegate.maxDivisions, "divisions", parser) else { return }
            guard let l = MusicXMLParserDelegate.lcm(divisionsLCM, v), l <= MusicXMLParserDelegate.maxDivisionsLCM else {
                reject("divisions change too often for exact timing (\(v))", parser); return
            }
            divisionsLCM = l
            divisions = v
        case "fifths":
            guard let v = integer(value, -7...7, "key signature", parser) else { return }
            keyFifths = Int(v); if cursor == .zero { current?.keyFifths = Int(v) }
        case "mode": minor = value == "minor"; if cursor == .zero { current?.minor = minor }
        case "beats":
            if parent == "time" {
                guard let v = integer(String(value.split(separator: "+").first ?? ""), 1...64, "beats", parser) else { return }
                time.beats = Int(v)
            }
        case "beat-type":
            if parent == "time" {
                guard let v = integer(value, 1...64, "beat type", parser), [1, 2, 4, 8, 16, 32, 64].contains(v) else {
                    if invalid == nil { reject("beat type \"\(value.prefix(30))\" is not 1, 2, 4, 8, 16, 32 or 64", parser) }
                    return
                }
                time.beatType = Int(v)
                current?.time = time
            }
        case "step": if inNote { nStep = value.first.flatMap { Step(letter: $0) } }
        case "alter":
            // Microtones (fractions) round to the nearest semitone; anything beyond a double sharp or flat is rejected.
            guard inNote else { return }
            guard let d = Double(value), d.isFinite, (-2.0...2.0).contains(d) else { reject("alter \"\(value.prefix(30))\" is outside -2…2", parser); return }
            nAlter = Int(d.rounded())
        case "octave":
            guard inNote, let v = integer(value, 0...9, "octave", parser) else { return }
            nOctave = Int(v)
        case "duration":
            guard let v = integer(value, 0...(divisions * 4 * MusicXMLParserDelegate.maxDurationWholeNotes), "duration", parser) else { return }
            if inNote { nDuration = v } else { pendingDuration = v }
        case "voice": if inNote { nVoice = value }
        case "staff":
            guard inNote, let v = integer(value, 1...9, "staff", parser) else { return }
            nStaff = Int(v)
        case "fingering": if inNote { nFinger = Int(value).flatMap { (1...5).contains($0) ? $0 : nil } }
        case "beat-unit": metronomeUnit = value
        case "per-minute":
            if let bpm = Double(value), bpm > 0, !soundTempoInMeasure {
                // The beat unit as a number of quarter notes, with each dot adding half of the previous value.
                var quarters: Double
                switch metronomeUnit ?? "quarter" {
                case "whole": quarters = 4
                case "half": quarters = 2
                case "eighth": quarters = 0.5
                case "16th": quarters = 0.25
                default: quarters = 1
                }
                var add = quarters / 2
                for _ in 0..<min(metronomeDots, 4) { quarters += add; add /= 2 }
                if let bpm = MusicXMLParserDelegate.tempo(bpm * quarters) { current?.tempoBPM = bpm }
                else { warn("tempoRange", "A tempo mark in the file is outside \(MusicXMLParserDelegate.tempoRange.lowerBound)–\(MusicXMLParserDelegate.tempoRange.upperBound) beats per minute and was ignored.", measure: current?.index) }
            }
        case "backup":
            cursor = cursor - Rational(pendingDuration, 4 * divisions)
            if cursor < .zero { cursor = .zero }
        case "forward":
            cursor += Rational(pendingDuration, 4 * divisions)
            if cursor > maxCursor { maxCursor = cursor }
        case "note":
            inNote = false
            finishNote()
            if notes.count > MusicXMLParserDelegate.maxNotes { reject("more than \(MusicXMLParserDelegate.maxNotes) notes", parser) }
        case "measure":
            finishMeasure()
            if measures.count > MusicXMLParserDelegate.maxMeasures { reject("more than \(MusicXMLParserDelegate.maxMeasures) measures", parser) }
            if let last = measures.last, last.length > Rational(Int64(MusicXMLParserDelegate.maxDurationWholeNotes), 1) * Rational(4) {
                reject("measure \(last.number) is \(last.length) whole notes long", parser)
            }
        default: break
        }
    }

    func finishNote() {
        guard var m = current, !nCue else { return }
        defer { current = m }
        if nGrace {
            unscored.insert(m.index)
            warn("grace", "The score has grace notes. Those measures are shown but not graded.", measure: m.index)
            if let step = nStep, !nRest {
                let pitch = SpelledPitch(step: step, alter: nAlter, octave: nOctave)
                noteElementIndex["m\(m.index).g\(notes.count)"] = noteElements - 1
                notes.append(ScoreNote(id: "m\(m.index).g\(notes.count)", measureIndex: m.index, staff: nStaff, voice: 1, pitch: pitch,
                                       onset: cursor, duration: .zero, isGrace: true, hand: nStaff == 1 ? .right : .left))
            }
            return
        }
        let duration = Rational(nDuration, 4 * divisions)
        let onset: Rational
        if nChord { onset = lastOnset; chordIndex += 1 } else {
            onset = cursor; cursor += duration; lastOnset = onset; chordIndex = 0; eventCount += 1
            if cursor > maxCursor { maxCursor = cursor }
        }
        guard !nRest, let step = nStep else { return }
        if octaveShiftActive { unscored.insert(m.index) }
        if nOrnament {
            unscored.insert(m.index)
            warn("ornament", "The score has ornaments, tremolos or rolled chords. Those measures are shown but not graded.", measure: m.index)
        }
        let voiceKey = "\(nStaff)|\(nVoice)"
        if voiceMap[voiceKey] == nil {
            voiceMap[voiceKey] = voiceMap.keys.filter { $0.hasPrefix("\(nStaff)|") }.count + 1
        }
        let voice = voiceMap[voiceKey]!
        if voice > 2 { warn("voices", "A staff has more than two voices. All notes are imported, but the display may be crowded.") }
        let tie: TieRole? = nTieStart && nTieStop ? .continue : (nTieStart ? .start : (nTieStop ? .stop : nil))
        let pitch = SpelledPitch(step: step, alter: nAlter, octave: nOctave)
        // Slur role: a note that starts a slur (even one that also ends another) leads into the next note joined.
        var open = openSlurs[nStaff] ?? []
        let wasInSlur = !open.isEmpty
        for (number, isStart) in nSlurNumbers { if isStart { open.insert(number) } else { open.remove(number) } }
        openSlurs[nStaff] = open
        let slur: SlurRole? = nSlurStart ? .start : (nSlurStop ? (open.isEmpty ? .end : .inside) : (wasInSlur ? .inside : nil))
        noteElementIndex["m\(m.index).s\(nStaff).v\(voice).e\(eventCount).p\(chordIndex)"] = noteElements - 1
        notes.append(ScoreNote(id: "m\(m.index).s\(nStaff).v\(voice).e\(eventCount).p\(chordIndex)", measureIndex: m.index, staff: nStaff,
                               voice: voice, pitch: pitch, onset: onset, duration: duration, tie: tie,
                               hand: nStaff == 1 ? .right : .left, finger: nFinger,
                               staccato: nStaccato ? true : nil, slur: slur, phraseEnd: nPhraseEnd ? true : nil))
    }

    func finishMeasure() {
        guard var m = current else { return }
        m.time = time
        if maxCursor > .zero { m.length = maxCursor } else { m.length = time.length }
        if m.index == 0 && m.length < time.length { m.isPickup = true }
        // A file can mark a first bar as a pickup (implicit) even when it is a full bar or longer. That is not a pickup:
        // treating it as one gave a negative count-in and stopped the app (audit, 30 November).
        if m.isPickup && m.length >= time.length { m.isPickup = false }
        if !m.isPickup && m.length > time.length * Rational(2, 1) {
            warn("longMeasure", "A measure is much longer than its time signature. The file may be damaged.", measure: m.index)
        }
        measures.append(m)
        current = nil
        if endingsStopAfterMeasure { activeEndings = []; endingsStopAfterMeasure = false }
    }

    /// A hand cannot play a chord wider than a tenth (16 semitones) at once, so a measure that asks for one could never
    /// be played as written (it is usually rolled). Such measures are shown but not graded, like ornaments.
    static let widestPlayableChord = 16

    func flagUnplayableChords() {
        var wide = Set<Int>()
        for (_, group) in Dictionary(grouping: notes.filter { !$0.isGrace }, by: { "\($0.measureIndex)|\($0.staff)|\($0.onset.n)/\($0.onset.d)" }) {
            guard let low = group.map({ $0.midi }).min(), let high = group.map({ $0.midi }).max() else { continue }
            if high - low > MusicXMLParserDelegate.widestPlayableChord { wide.insert(group[0].measureIndex) }
        }
        guard !wide.isEmpty else { return }
        unscored.formUnion(wide)
        warn("wideChord", "Some chords are wider than a hand can stretch (more than a tenth). Those measures are shown but not graded: they are usually rolled.",
             measure: wide.min())
    }

    func finish(fallbackTitle: String) -> Score {
        flagUnplayableChords()
        if partCount > 1 { warn("multiplePart", "The file has more than one part. Only the first part was imported.") }
        if !measures.contains(where: { $0.tempoBPM != nil }) {
            warn("noTempo", "The score gives no tempo. The app uses \(Score.defaultTempoBPM) beats per minute.")
        }
        if measures.contains(where: { $0.endings.contains(where: { $0 > 2 }) }) {
            warn("endings", "The score has third or later endings. Only first and second endings are followed.")
        }
        var score = Score(title: title ?? fallbackTitle, composer: composer ?? "", measures: measures, notes: notes,
                          warnings: warnings, unscoredMeasures: unscored)
        score.dynamicMarkCount = dynamicMarks > 0 ? dynamicMarks : nil
        return score
    }
}
