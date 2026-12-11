import MusicModel

/// "New in this piece" drills: for each skill a piece needs that the learner is still learning, a short spot of the piece
/// itself that shows it, to practise before the piece. Worked out from the notes; nothing here is checked by a teacher.
/// A skill the notes cannot show (pedalling, dynamics, posture) gets no spot and keeps only its lesson.
public struct PieceDrill: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// Play these bars in Wait for me, with this hand.
        case play(hand: HandSelection)
        /// Tap the rhythm of these bars on any key, as this hand plays it.
        case tapRhythm(hand: HandSelection)
        /// The warm-up in the piece's key (its scale, then its chords).
        case warmUp
    }

    public var skillId: String
    public var kind: Kind
    /// Measure indices, first and last (inclusive). For `.warmUp` the piece's first measure.
    public var first: Int
    public var last: Int
    /// One sentence: why this spot.
    public var reason: String

    public init(skillId: String, kind: Kind, first: Int, last: Int, reason: String) {
        self.skillId = skillId; self.kind = kind; self.first = first; self.last = last; self.reason = reason
    }
}

public enum PieceDrills {
    /// The spot for one skill in this score, or nil when the notes do not show it.
    public static func drill(for skillId: String, in score: Score) -> PieceDrill? {
        drill(for: skillId, finder: Finder(score: score))
    }

    private static func drill(for skillId: String, finder: Finder) -> PieceDrill? {
        switch skillId {
        case "p.blockChords": return finder.firstChord()
        case "m.triads": return finder.firstTriad()
        case "p.inversions": return finder.firstInversion()
        case "p.brokenChords", "p.arpeggios": return finder.firstBrokenChord(skillId: skillId)
        case "p.legato": return finder.firstLegato()
        case "p.scales": return finder.firstScaleRun()
        case "p.handIndependence": return finder.firstIndependentBar()
        case "m.rhythm": return finder.trickiestRhythm()
        case "m.compoundMeter": return finder.firstCompoundBar()
        case "m.seventhChords": return finder.firstSeventhChord()
        case "m.majorKeys", "m.minorKeys":
            return PieceDrill(skillId: skillId, kind: .warmUp, first: 0, last: 0, reason: "The scale and chords of the piece's key.")
        default: return nil
        }
    }

    /// The spots for every skill the song names, worked out in one pass over the notes. Skills with no spot are left out.
    public static func all(for song: SongEntry) -> [String: PieceDrill] {
        var out: [String: PieceDrill] = [:]
        let finder = Finder(score: song.score)
        for id in song.skillIds where out[id] == nil {
            if let d = drill(for: id, finder: finder) { out[id] = d }
        }
        return out
    }

    /// Why a skill has no spot, in one sentence.
    public static func noSpotText(_ skillId: String) -> String {
        switch skillId {
        case "p.pedal": return "No practice spot: the app cannot see pedal marks in this piece."
        case "p.dynamics": return "No practice spot: the app does not check loudness, so use the lesson."
        default: return "No practice spot in this piece: the lesson covers it."
        }
    }

    /// Bar numbers as printed, for a spot: "bar 9" or "bars 9–10".
    public static func barsText(_ drill: PieceDrill, in score: Score) -> String {
        let a = score.measures[drill.first].number, b = score.measures[drill.last].number
        return drill.first == drill.last ? "bar \(a)" : "bars \(a)–\(b)"
    }
}

/// Notes struck together in one hand at one moment.
private struct Strike {
    let measure: Int
    let onset: Rational
    let hand: Hand
    let midis: [Int]
}

private struct Finder {
    let score: Score
    let strikes: [Strike]

    init(score: Score) {
        self.score = score
        var groups: [String: (Int, Rational, Hand, [Int])] = [:]
        var order: [String] = []
        for n in score.notes where n.isAttack {
            let key = "\(n.measureIndex)|\(n.onset)|\(n.hand.rawValue)"
            if groups[key] == nil { groups[key] = (n.measureIndex, n.onset, n.hand, []); order.append(key) }
            groups[key]!.3.append(n.midi)
        }
        strikes = order.compactMap { groups[$0] }
            .map { Strike(measure: $0.0, onset: $0.1, hand: $0.2, midis: $0.3.sorted()) }
            .sorted { ($0.measure, $0.onset) < ($1.measure, $1.onset) }
    }

    private func spot(_ skillId: String, _ kind: PieceDrill.Kind, at measure: Int, bars: Int = 2, _ reason: String) -> PieceDrill {
        let last = min(measure + bars - 1, score.measures.count - 1)
        return PieceDrill(skillId: skillId, kind: kind, first: measure, last: last, reason: reason)
    }

    /// Both hands when both play in these bars, else the one that does (an introduction for the left hand alone).
    private func handsPlaying(_ first: Int, _ last: Int) -> HandSelection {
        let hands = Set(strikes.filter { (first...last).contains($0.measure) }.map(\.hand))
        return hands.count == 1 ? selection(hands.first!) : .both
    }

    private func handWord(_ h: Hand) -> String { h == .right ? "right hand" : "left hand" }
    private func selection(_ h: Hand) -> HandSelection { h == .right ? .right : .left }

    /// Pitch classes of a chord, and its root when the notes make a triad or seventh chord.
    private func root(of pcs: Set<Int>) -> (root: Int, seventh: Bool)? {
        for r in pcs.sorted() {
            let rel = Set(pcs.map { ($0 - r + 12) % 12 })
            let triad = rel.contains(7) && (rel.contains(3) || rel.contains(4))
            let extra = rel.subtracting([0, 3, 4, 7])
            if triad && extra.isEmpty && rel.count == 3 { return (r, false) }
            if triad && rel.count == 4 && (extra == [10] || extra == [11]) { return (r, true) }
        }
        return nil
    }

    /// The first chord of three or more notes; failing that, the first two notes struck together that are not an octave
    /// (a rock piece's power chords, a two-note left hand).
    func firstChord() -> PieceDrill? {
        let s = strikes.first(where: { Set($0.midis.map { $0 % 12 }).count >= 3 })
            ?? strikes.first(where: { Set($0.midis.map { $0 % 12 }).count == 2 })
        guard let s else { return nil }
        return spot("p.blockChords", .play(hand: selection(s.hand)), at: s.measure, "The first chord, in the \(handWord(s.hand)).")
    }

    /// A triad struck together, or else played one note at a time.
    func firstTriad() -> PieceDrill? {
        if let s = strikes.first(where: { s in root(of: Set(s.midis.map { $0 % 12 })).map { !$0.seventh } == true }) {
            return spot("m.triads", .play(hand: selection(s.hand)), at: s.measure, "The first triad, in the \(handWord(s.hand)): three notes a third apart.")
        }
        return firstBrokenChord(skillId: "m.triads")
    }

    func firstInversion() -> PieceDrill? {
        for s in strikes where s.midis.count >= 3 {
            let pcs = Set(s.midis.map { $0 % 12 })
            if let r = root(of: pcs), !r.seventh, s.midis[0] % 12 != r.root {
                return spot("p.inversions", .play(hand: selection(s.hand)), at: s.measure,
                            "The first chord with a note other than its root at the bottom, in the \(handWord(s.hand)).")
            }
        }
        return nil
    }

    /// Three or more single notes in a row in one hand that spell one triad or seventh chord.
    func firstBrokenChord(skillId: String) -> PieceDrill? {
        for hand in [Hand.left, .right] {
            let line = strikes.filter { $0.hand == hand }
            var i = 0
            while i + 2 < line.count {
                let run = line[i...(i + 2)]
                if run.allSatisfy({ $0.midis.count == 1 }), run.last!.measure - run.first!.measure <= 1 {
                    let notes = run.map { $0.midis[0] }
                    let pcs = Set(notes.map { $0 % 12 })
                    let span = notes.max()! - notes.min()!
                    if pcs.count == 3, root(of: pcs) != nil, span >= 5,
                       skillId != "p.arpeggios" || span > 12 {
                        return spot(skillId, .play(hand: selection(hand)), at: run.first!.measure,
                                    "A chord played one note at a time, in the \(handWord(hand)).")
                    }
                }
                i += 1
            }
        }
        return nil
    }

    func firstLegato() -> PieceDrill? {
        if let n = score.notes.first(where: { $0.slur == .start && $0.isAttack }) {
            let end = score.notes.first { $0.slur == .end && $0.hand == n.hand && $0.measureIndex >= n.measureIndex }?.measureIndex ?? n.measureIndex
            return spot("p.legato", .play(hand: selection(n.hand)), at: n.measureIndex, bars: max(1, min(2, end - n.measureIndex + 1)),
                        "The first slur, in the \(handWord(n.hand)): join its notes.")
        }
        // No slurs: the first four neighbouring notes in a row in one hand, not marked short.
        let reason: (Hand) -> String = { "Neighbouring notes in the \(self.handWord($0)): join them smoothly." }
        return run(skillId: "p.legato", length: 4, sameDirection: false, reason: reason)
            ?? run(skillId: "p.legato", length: 3, sameDirection: false, reason: reason)
    }

    func firstScaleRun() -> PieceDrill? {
        run(skillId: "p.scales", length: 5, sameDirection: true, reason: { "A run of scale notes in the \(self.handWord($0)): keep the fingering." })
    }

    private func run(skillId: String, length: Int, sameDirection: Bool, reason: (Hand) -> String) -> PieceDrill? {
        let short = Set(score.notes.filter { $0.staccato == true }.map { "\($0.measureIndex)|\($0.onset)|\($0.hand.rawValue)" })
        var best: (Strike, Hand)?
        for hand in [Hand.right, .left] {
            let line = strikes.filter { $0.hand == hand }
            var i = 0
            while i + length - 1 < line.count {
                let r = Array(line[i..<(i + length)])
                let ok = r.allSatisfy { $0.midis.count == 1 && !short.contains("\($0.measure)|\($0.onset)|\(hand.rawValue)") }
                    && r.last!.measure - r.first!.measure <= 1
                if ok {
                    let steps = zip(r, r.dropFirst()).map { $1.midis[0] - $0.midis[0] }
                    let neighbours = steps.allSatisfy { (1...2).contains(abs($0)) }
                    let oneWay = steps.allSatisfy { $0 > 0 } || steps.allSatisfy { $0 < 0 }
                    if neighbours && (!sameDirection || oneWay) {
                        if best == nil || (r[0].measure, r[0].onset) < (best!.0.measure, best!.0.onset) { best = (r[0], hand) }
                        break
                    }
                }
                i += 1
            }
        }
        guard let (s, hand) = best else { return nil }
        return spot(skillId, .play(hand: selection(hand)), at: s.measure, reason(hand))
    }

    func firstIndependentBar() -> PieceDrill? {
        for m in score.measures {
            let r = Set(strikes.filter { $0.measure == m.index && $0.hand == .right }.map(\.onset))
            let l = Set(strikes.filter { $0.measure == m.index && $0.hand == .left }.map(\.onset))
            if !r.isEmpty, !l.isEmpty, r != l, r.count >= 2 || l.count >= 2 {
                return spot("p.handIndependence", .play(hand: .both), at: m.index, "The first bar where the hands play different rhythms.")
            }
        }
        return nil
    }

    /// The bar whose rhythm has the most kinds of note length and off-beat starts.
    func trickiestRhythm() -> PieceDrill? {
        var best: (Int, Int)?
        // Only the first 16 bars: the part learned first, so tapping it helps at once (owner, 11 December).
        for m in score.measures.prefix(16) where !m.isPickup {
            let mine = strikes.filter { $0.measure == m.index && $0.hand == .right }
            guard mine.count >= 2 else { continue }
            let lengths = Set(score.notes.filter { $0.measureIndex == m.index && $0.hand == .right && $0.isAttack }.map(\.duration))
            let beat = m.time.beatLength
            let offBeat = mine.filter { o in
                let q = Rational(o.onset.n * beat.d, o.onset.d * beat.n)
                return q.d != 1
            }.count
            let score = lengths.count * 2 + offBeat
            if best == nil || score > best!.1 { best = (m.index, score) }
        }
        guard let (m, _) = best else { return nil }
        return spot("m.rhythm", .tapRhythm(hand: .right), at: m, bars: 1, "The trickiest rhythm in the first bars: tap it before you play it.")
    }

    func firstCompoundBar() -> PieceDrill? {
        guard let m = score.measures.first(where: { $0.time.beatType == 8 && $0.time.beats % 3 == 0 && $0.time.beats >= 6 && !$0.isPickup }) else { return nil }
        return spot("m.compoundMeter", .tapRhythm(hand: .right), at: m.index, "Tap the rhythm, feeling the beat in groups of three eighth notes.")
    }

    func firstSeventhChord() -> PieceDrill? {
        var byMoment: [String: (Int, Set<Int>)] = [:]
        var order: [String] = []
        for s in strikes {
            let key = "\(s.measure)|\(s.onset)"
            if byMoment[key] == nil { byMoment[key] = (s.measure, []); order.append(key) }
            byMoment[key]!.1.formUnion(s.midis.map { $0 % 12 })
        }
        for key in order {
            let (m, pcs) = byMoment[key]!
            if let r = root(of: pcs), r.seventh {
                return spot("m.seventhChords", .play(hand: handsPlaying(m, m + 1)), at: m, "The first seventh chord: four different notes.")
            }
        }
        // A seventh chord spread over a bar (bass, then the rest; or broken, as in a prelude): every note of the bar.
        for m in score.measures {
            let pcs = Set(strikes.filter { $0.measure == m.index }.flatMap { $0.midis.map { $0 % 12 } })
            if let r = root(of: pcs), r.seventh {
                return spot("m.seventhChords", .play(hand: handsPlaying(m.index, m.index)), at: m.index, bars: 1, "A seventh chord spread over the bar: four different notes.")
            }
        }
        return nil
    }
}
