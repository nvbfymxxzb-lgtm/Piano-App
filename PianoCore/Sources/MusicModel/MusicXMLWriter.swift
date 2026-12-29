import Foundation

/// A chord name to print above the music.
public struct HarmonyLabel: Hashable, Sendable {
    public var rootStep: Step
    public var rootAlter: Int
    public var kind: String          // MusicXML kind value, such as "major" or "minor-seventh"
    public var text: String          // what to print after the root, such as "m7"
    public var bassStep: Step?
    public var bassAlter: Int
    /// Notes added to the kind, as MusicXML `<degree>`s: 9 for an added ninth. Empty for every chord named by its kind alone.
    public var added: [Int]
    public init(rootStep: Step, rootAlter: Int, kind: String, text: String, bassStep: Step? = nil, bassAlter: Int = 0, added: [Int] = []) {
        self.rootStep = rootStep; self.rootAlter = rootAlter; self.kind = kind; self.text = text
        self.bassStep = bassStep; self.bassAlter = bassAlter; self.added = added
    }
}

/// Writes a score as MusicXML so the notation view can draw it.
public enum MusicXMLWriter {
    static let divisions: Int64 = 96   // per quarter note

    static let noteTypes: [(Rational, String, Int, Bool)] = [
        (Rational(3, 2), "whole", 1, false), (Rational(1, 1), "whole", 0, false),
        (Rational(3, 4), "half", 1, false), (Rational(1, 2), "half", 0, false),
        (Rational(3, 8), "quarter", 1, false), (Rational(1, 4), "quarter", 0, false),
        (Rational(3, 16), "eighth", 1, false), (Rational(1, 8), "eighth", 0, false),
        (Rational(3, 32), "16th", 1, false), (Rational(1, 16), "16th", 0, false),
        (Rational(1, 32), "32nd", 0, false),
        (Rational(1, 3), "half", 0, true), (Rational(1, 6), "quarter", 0, true),
        (Rational(1, 12), "eighth", 0, true), (Rational(1, 24), "16th", 0, true),
    ]

    static func typeXML(_ duration: Rational) -> String {
        guard let t = noteTypes.first(where: { $0.0 == duration }) else { return "" }
        var s = "<type>\(t.1)</type>" + String(repeating: "<dot/>", count: t.2)
        if t.3 { s += "<time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>" }
        return s
    }

    static func units(_ duration: Rational) -> Int64 { (duration * Rational(4 * divisions, 1)).rounded }

    /// Splits a silent gap into rest lengths that can be drawn.
    static func restPieces(_ gap: Rational) -> [Rational] {
        var remaining = gap
        var pieces: [Rational] = []
        let plain = noteTypes.filter { !$0.3 }.map { $0.0 }.sorted(by: >)
        let all = noteTypes.map { $0.0 }.sorted(by: >)
        var guardCount = 0
        while remaining > .zero && guardCount < 64 {
            guardCount += 1
            if let p = plain.first(where: { $0 <= remaining && (remaining - $0).d % 3 != 0 || $0 == remaining }) ?? all.first(where: { $0 <= remaining }) {
                pieces.append(p); remaining = remaining - p
            } else {
                pieces.append(remaining); remaining = .zero
            }
        }
        return pieces
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }

    /// Where a voice's drawn slurs start and stop. A slur cut by the edge of an excerpt has only one of its ends here:
    /// it is left out, so every start written has its stop.
    static func slurEnds(_ voiceNotes: [ScoreNote]) -> [ScorePosition: String] {
        var ends: [ScorePosition: String] = [:]
        var start: ScorePosition? = nil
        for n in voiceNotes.filter({ $0.drawsMarks == true }).sorted(by: { ($0.measureIndex, $0.onset) < ($1.measureIndex, $1.onset) }) {
            let at = ScorePosition(measureIndex: n.measureIndex, onset: n.onset)
            if n.slur == .start { start = at } else if n.slur == .end, let from = start { ends[from] = "start"; ends[at] = "stop"; start = nil }
        }
        return ends
    }

    /// `clef` ("treble" or "bass") fixes the clef of a single staff; otherwise it follows the lowest note.
    /// One chord name, printed above the upper staff at the current position.
    public static func harmonyElement(_ h: HarmonyLabel) -> String {
        var x = "<harmony placement=\"above\"><root><root-step>\(h.rootStep.letter)</root-step>"
        if h.rootAlter != 0 { x += "<root-alter>\(h.rootAlter)</root-alter>" }
        x += "</root><kind text=\"\(escape(h.text))\">\(h.kind)</kind>"
        if let b = h.bassStep {
            x += "<bass><bass-step>\(b.letter)</bass-step>"
            if h.bassAlter != 0 { x += "<bass-alter>\(h.bassAlter)</bass-alter>" }
            x += "</bass>"
        }
        for d in h.added {
            x += "<degree><degree-value>\(d)</degree-value><degree-alter>0</degree-alter><degree-type>add</degree-type></degree>"
        }
        return x + "<staff>1</staff></harmony>"
    }

    public static func write(_ score: Score, showFingering: Bool = true, singleStaff: Bool = false, showTempo: Bool = true,
                             harmonies: [ScorePosition: HarmonyLabel] = [:], clef: String? = nil) -> String {
        var x = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<score-partwise version=\"4.0\">\n"
        x += "<work><work-title>\(escape(score.title))</work-title></work>\n"
        if !score.composer.isEmpty {
            x += "<identification><creator type=\"composer\">\(escape(score.composer))</creator></identification>\n"
        }
        x += "<part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list>\n<part id=\"P1\">\n"
        let byMeasure = Dictionary(grouping: score.notes, by: { $0.measureIndex })
        let staves = singleStaff ? [1] : [1, 2]
        var previous: Measure? = nil
        // By the voice number each is written under, which is also the slur's number (1, 2, 5 or 6; MusicXML allows six).
        func voiceNumber(_ n: ScoreNote) -> Int { singleStaff ? n.voice : (n.staff - 1) * 4 + n.voice }
        let slurs = Dictionary(grouping: score.notes.filter { $0.drawsMarks == true }, by: voiceNumber).mapValues(slurEnds)

        for m in score.measures {
            x += "<measure number=\"\(escape(m.number))\"\(m.isPickup ? " implicit=\"yes\"" : "")>\n"
            var attributes = ""
            if previous == nil { attributes += "<divisions>\(divisions)</divisions>" }
            if previous == nil || previous!.keyFifths != m.keyFifths || previous!.minor != m.minor {
                attributes += "<key><fifths>\(m.keyFifths)</fifths><mode>\(m.minor ? "minor" : "major")</mode></key>"
            }
            if previous == nil || previous!.time != m.time {
                attributes += "<time><beats>\(m.time.beats)</beats><beat-type>\(m.time.beatType)</beat-type></time>"
            }
            if previous == nil {
                if singleStaff {
                    let low = score.notes.map { $0.midi }.min() ?? 60
                    let bass = clef.map { $0 == "bass" } ?? (low < 55)
                    attributes += bass ? "<clef><sign>F</sign><line>4</line></clef>" : "<clef><sign>G</sign><line>2</line></clef>"
                } else {
                    attributes += "<staves>2</staves><clef number=\"1\"><sign>G</sign><line>2</line></clef><clef number=\"2\"><sign>F</sign><line>4</line></clef>"
                }
            }
            if !attributes.isEmpty { x += "<attributes>\(attributes)</attributes>\n" }
            if let bpm = m.tempoBPM, showTempo {
                let mark = score.tempoMark(atMeasure: m.index)
                x += "<direction placement=\"above\"><direction-type><metronome><beat-unit>quarter</beat-unit>\(mark.dotted ? "<beat-unit-dot/>" : "")<per-minute>\(mark.perMinute)</per-minute></metronome></direction-type><staff>1</staff><sound tempo=\"\(bpm)\"/></direction>\n"
            }
            if m.repeatStart || !m.endings.isEmpty {
                x += "<barline location=\"left\">"
                if m.repeatStart { x += "<bar-style>heavy-light</bar-style>" }
                if !m.endings.isEmpty { x += "<ending number=\"\(m.endings.map(String.init).joined(separator: ","))\" type=\"start\"/>" }
                if m.repeatStart { x += "<repeat direction=\"forward\"/>" }
                x += "</barline>\n"
            }

            let notes = byMeasure[m.index] ?? []
            var wroteVoice = false
            for staff in staves {
                let staffNotes = singleStaff ? notes : notes.filter { $0.staff == staff }
                var voices = Array(Set(staffNotes.map { $0.voice })).sorted()
                if voices.isEmpty { voices = [1] }
                for voice in voices {
                    if wroteVoice { x += "<backup><duration>\(units(m.length))</duration></backup>\n" }
                    wroteVoice = true
                    let xmlVoice = (staff - 1) * 4 + voice
                    let voiceNotes = staffNotes.filter { $0.voice == voice && !$0.isGrace }
                    if voiceNotes.isEmpty {
                        x += "<note><rest measure=\"yes\"/><duration>\(units(m.length))</duration><voice>\(xmlVoice)</voice><staff>\(staff)</staff></note>\n"
                        continue
                    }
                    var cursor = Rational.zero
                    let onsets = Array(Set(voiceNotes.map { $0.onset })).sorted()
                    func rest(_ gap: Rational) {
                        for piece in restPieces(gap) {
                            x += "<note><rest/><duration>\(units(piece))</duration><voice>\(xmlVoice)</voice>\(typeXML(piece))<staff>\(staff)</staff></note>\n"
                        }
                    }
                    // A whole triplet group (three notes or chords of one triplet length, nothing else between) is
                    // marked as one: a "3" over it and, for eighths and shorter, one beam. Without this the drawing
                    // beamed triplet eighths in twos, so they read as plain eighths.
                    func tripletPlace(_ onset: Rational, _ d: Rational) -> Int? {
                        guard noteTypes.contains(where: { $0.0 == d && $0.3 }) else { return nil }
                        let span = d * Rational(3, 1)
                        let q = onset / span
                        let first = Rational(q.n / q.d, 1) * span          // onsets are never negative
                        let at = (onset - first) / d
                        guard at.d == 1 else { return nil }
                        for k in 0..<3 {
                            let here = voiceNotes.filter { $0.onset == first + d * Rational(k, 1) }
                            if here.isEmpty || here.contains(where: { $0.duration != d }) { return nil }
                        }
                        let inside = voiceNotes.filter { $0.onset > first && $0.onset < first + span }
                        if inside.contains(where: { (($0.onset - first) / d).d != 1 }) { return nil }
                        return Int(at.n)
                    }
                    // The short notes that fill one of 6/8's two beats share a beam, as printed music has them: three plain
                    // eighths, or a dotted eighth, a sixteenth and an eighth (Greensleeves). The drawing's own beaming
                    // goes by twos and left them as loose flags. The other ways to fill a beat are left to the drawing.
                    // Returns the note's `<beam>`s; the sixteenth's short second beam points back to its dotted eighth.
                    func compoundBeams(_ onset: Rational) -> String? {
                        guard m.time.beatType == 8, m.time.beats % 3 == 0, !m.isPickup else { return nil }
                        let beat = Rational(3, 8), q = onset / beat
                        let first = Rational(q.n / q.d, 1) * beat          // onsets are never negative
                        let within = voiceNotes.filter { $0.onset >= first && $0.onset < first + beat }
                        let eighth = Rational(1, 8), dotted = Rational(3, 16), sixteenth = Rational(1, 16)
                        for lengths in [[eighth, eighth, eighth], [dotted, sixteenth, eighth]] {
                            let starts = [first, first + lengths[0], first + lengths[0] + lengths[1]]
                            guard let at = starts.firstIndex(of: onset), Set(within.map { $0.onset }) == Set(starts),
                                  within.allSatisfy({ n in starts.firstIndex(of: n.onset).map { lengths[$0] } == n.duration }) else { continue }
                            return "<beam number=\"1\">\(["begin", "continue", "end"][at])</beam>"
                                + (lengths[at] == sixteenth ? "<beam number=\"2\">backward hook</beam>" : "")
                        }
                        return nil
                    }
                    for onset in onsets {
                        if onset > cursor { rest(onset - cursor) }
                        let chord = voiceNotes.filter { $0.onset == onset }.sorted { $0.midi < $1.midi }
                        let place = chord.first.flatMap { tripletPlace(onset, $0.duration) }
                        let compound = place == nil ? compoundBeams(onset) : nil
                        for (i, n) in chord.enumerated() {
                            x += "<note>"
                            if i > 0 { x += "<chord/>" }
                            x += "<pitch><step>\(n.pitch.step.letter)</step>"
                            if n.pitch.alter != 0 { x += "<alter>\(n.pitch.alter)</alter>" }
                            x += "<octave>\(n.pitch.octave)</octave></pitch><duration>\(units(n.duration))</duration>"
                            if n.tie == .stop || n.tie == .continue { x += "<tie type=\"stop\"/>" }
                            if n.tie == .start || n.tie == .continue { x += "<tie type=\"start\"/>" }
                            x += "<voice>\(xmlVoice)</voice>\(typeXML(n.duration))<staff>\(singleStaff ? 1 : n.staff)</staff>"
                            if i == 0, let at = n.duration <= Rational(1, 12) ? place : nil {
                                x += "<beam number=\"1\">\(at == 0 ? "begin" : at == 2 ? "end" : "continue")</beam>"
                            } else if i == 0, let compound {
                                x += compound
                            }
                            var notations = ""
                            if i == 0, let place, place != 1 { notations += "<tuplet type=\"\(place == 0 ? "start" : "stop")\" bracket=\"no\"/>" }
                            if n.tie == .stop || n.tie == .continue { notations += "<tied type=\"stop\"/>" }
                            if n.tie == .start || n.tie == .continue { notations += "<tied type=\"start\"/>" }
                            if i == 0, let end = slurs[xmlVoice]?[ScorePosition(measureIndex: m.index, onset: onset)] {
                                notations += "<slur type=\"\(end)\" number=\"\(xmlVoice)\"/>"
                            }
                            if i == 0, n.staccato == true, n.drawsMarks == true { notations += "<articulations><staccato/></articulations>" }
                            if showFingering, let f = n.finger { notations += "<technical><fingering>\(f)</fingering></technical>" }
                            if !notations.isEmpty { x += "<notations>\(notations)</notations>" }
                            x += "</note>\n"
                        }
                        cursor = onset + (chord.map { $0.duration }.min() ?? .zero)
                    }
                    if cursor < m.length { rest(m.length - cursor) }
                }
            }
            // Chord names: step back to the start of the measure and walk forward to each label.
            let labels = harmonies.filter { $0.key.measureIndex == m.index }.sorted { $0.key.onset < $1.key.onset }
            if !labels.isEmpty {
                x += "<backup><duration>\(units(m.length))</duration></backup>\n"
                var cursor = Rational.zero
                for (pos, h) in labels where pos.onset < m.length {
                    if pos.onset > cursor { x += "<forward><duration>\(units(pos.onset - cursor))</duration></forward>\n"; cursor = pos.onset }
                    x += harmonyElement(h) + "\n"
                }
                if cursor < m.length { x += "<forward><duration>\(units(m.length - cursor))</duration></forward>\n" }
            }
            if m.repeatEnd || !m.endings.isEmpty {
                x += "<barline location=\"right\">"
                if m.repeatEnd { x += "<bar-style>light-heavy</bar-style>" }
                if !m.endings.isEmpty { x += "<ending number=\"\(m.endings.map(String.init).joined(separator: ","))\" type=\"stop\"/>" }
                if m.repeatEnd { x += "<repeat direction=\"backward\"/>" }
                x += "</barline>\n"
            }
            x += "</measure>\n"
            previous = m
        }
        x += "</part>\n</score-partwise>\n"
        return x
    }
}
