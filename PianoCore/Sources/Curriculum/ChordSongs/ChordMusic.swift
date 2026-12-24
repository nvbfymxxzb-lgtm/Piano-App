import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// The two-hand part the app makes from a sheet of chords: rules only, so the same boxes always give the same notes.
/// Automated drafts; no teacher has checked them (docs/PLAY-FROM-CHORDS.md).
public enum ChordMusic {
    /// Nil when the sheet is not ready to be played (`ChordSheet.problem`).
    public static func make(_ sheet: ChordSheet, way: ChordWay) -> ChordNotes? {
        guard sheet.problem == nil else { return nil }
        let key = sheet.key
        var parts: [Made] = []
        var index: [String: Int] = [:]
        for id in sheet.order where index[id] == nil {
            guard let part = sheet.part(id), !part.boxes.isEmpty else { continue }
            index[id] = parts.count
            parts.append(ChordMusic.part(part, beats: sheet.beats, way: way, key: key))
        }
        let order = sheet.order.compactMap { index[$0] }
        // The last bar is held, whatever the pattern was doing.
        var ending: ChordNotes.Bar?
        if let last = order.last {
            let held = ChordMusic.bar(slots: parts[last].lastSlots, beats: sheet.beats, way: .held, octave: way != .held && way != .rootAndFifth)
            if held != parts[last].bars.last { ending = held }
        }
        return ChordNotes(way: way, beats: sheet.beats, key: key, tempo: sheet.beats.quarterNotes(sheet.speed), parts: parts.map(\.part),
                          order: order, ending: ending)
    }

    /// The hands for one chord: the right hand's keys low to high, and the left hand's bass, the note between, and the
    /// octave above the bass.
    struct Hands: Hashable {
        var right: [SpelledPitch]
        var bass: SpelledPitch, middle: SpelledPitch?, octave: SpelledPitch
    }

    struct Playing { var hands: Hands?; var start: Int; var length: Int }

    private struct Made { var part: ChordNotes.Part; var lastSlots: [Playing]; var bars: [ChordNotes.Bar] { part.bars } }

    private static func part(_ part: ChordSheet.Part, beats: ChordSheet.Beats, way: ChordWay, key: ChordKey) -> Made {
        let chords: [TypedChord?] = part.boxes.map { $0.reading.chord.map(key.spelled) }
        let packed = ChordSheet.pack(part.boxes, beats: beats)
        let shapes = voicings(packed.flatMap { $0.map { chords[$0.box] } })
        var bars: [ChordNotes.Bar] = [], names: [ChordNotes.Name] = []
        var last: [Playing] = []
        var sounding: Int?
        for (b, slots) in packed.enumerated() {
            last = slots.map { s in Playing(hands: chords[s.box].flatMap { shapes[$0] }, start: s.start, length: s.length) }
            bars.append(bar(slots: last, beats: beats, way: way))
            for s in slots where sounding != s.box {
                sounding = s.box
                names.append(ChordNotes.Name(bar: b, eighth: s.start, chord: chords[s.box]))
            }
        }
        return Made(part: ChordNotes.Part(name: part.name, bars: bars, names: names), lastSlots: last)
    }

    // MARK: Where the hands go

    /// The left hand's three keys for a chord. The bass is the typed one, C2 to B2. The note between is a fifth above
    /// it where the chord has one, else the chord's root or fifth within the hand, else another of its notes: always
    /// five to nine semitones up, wide enough to sound clear that low, and in reach of a smaller hand's index finger.
    static func leftHand(_ chord: TypedChord) -> (bass: SpelledPitch, middle: SpelledPitch?, octave: SpelledPitch) {
        let low = chord.lowest
        let bass = pitch(low, atOrAbove: 36)
        let above = chord.tones.enumerated().compactMap { i, n -> (rank: Int, up: Int, note: NoteName)? in
            let up = (n.pitchClass - low.pitchClass + 12) % 12
            guard (5...9).contains(up) else { return nil }
            let fifth = chord.kind.tones.firstIndex { $0.letters == 4 }.map { $0 + 1 }
            let third = 48 <= bass.midi + up
            return (up == 7 ? 0 : i == 0 || i == fifth ? 1 : third ? 2 : 3, up, n)
        }.filter { $0.rank < 3 }.min { ($0.rank, abs($0.up - 7), $0.up) < ($1.rank, abs($1.up - 7), $1.up) }
        return (bass, above.map { pitch($0.note, atOrAbove: bass.midi) }, SpelledPitch(step: bass.step, alter: bass.alter, octave: bass.octave + 1))
    }

    /// The notes the right hand plays, three at most: all of a plain chord; of a bigger one, what gives it its colour,
    /// with the note the left hand already has left out, then the fifth, then the root.
    static func rightNotes(_ chord: TypedChord) -> [NoteName] {
        var tones = chord.tones
        let fifth = chord.kind.tones.firstIndex { $0.letters == 4 }.map { tones[$0 + 1] }
        if tones.count > 3 { tones.removeAll { $0.pitchClass == chord.lowest.pitchClass } }
        if tones.count > 3 { tones.removeAll { $0 == fifth } }
        if tones.count > 3 { tones.removeAll { $0 == chord.root } }
        return tones
    }

    /// Every way to hold those notes close together with the lowest from G3 to G4, clear of the left hand's octave.
    static func rightShapes(_ chord: TypedChord) -> [[SpelledPitch]] {
        let notes = rightNotes(chord), top = leftHand(chord).octave.midi
        var out: [[SpelledPitch]] = []
        for first in notes.indices {
            for low in 55...67 where low % 12 == notes[first].pitchClass && low > top {
                var shape = [pitch(notes[first], atOrAbove: low)]
                let rest = (notes[(first + 1)...] + notes[..<first]).map { pitch($0, atOrAbove: low) }.sorted { $0.midi < $1.midi }
                shape += rest
                out.append(shape)
            }
        }
        return out
    }

    /// The right hand's fingers, where the general rule's are not the usual ones: a suspended fourth from its root
    /// (D G A) takes 1 4 5, so that only one finger moves when it settles (4 to 3 for D F♯ A). A whole step with a minor
    /// third on top (D E G, for Cadd9) takes 1 2 4, so that the thumb stays on the lowest key, as in the chords around
    /// it. Nil leaves it to the rule.
    static func usualFingers(_ keys: [Int]) -> [Int]? {
        switch keys.dropFirst().map({ $0 - keys[0] }) {
        case [5, 7]: return [1, 4, 5]
        case [2, 5]: return [1, 2, 4]
        default: return nil
        }
    }

    private static func pitch(_ name: NoteName, atOrAbove low: Int) -> SpelledPitch {
        let midi = low + ((name.pitchClass - low) % 12 + 12) % 12
        return SpelledPitch(step: name.step, alter: name.alter, octave: Int((Double(midi - name.alter) / 12).rounded(.down)) - 1)
    }

    /// One position for each chord of a part, the same every time it comes back, so there is one shape to learn. They
    /// are chosen together: the hand moves as little as it can from each chord to the next over the whole part (and
    /// back to its start, as parts come round again), stays near middle C, and avoids notes squeezed side by side.
    static func voicings(_ playing: [TypedChord?]) -> [TypedChord: Hands] {
        var order: [TypedChord] = [], indexOf: [TypedChord: Int] = [:]
        for case let c? in playing where indexOf[c] == nil { indexOf[c] = order.count; order.append(c) }
        let shapes = order.map(rightShapes)
        guard !order.isEmpty else { return [:] }
        // How often each chord follows each other one. A rest between them gives the hand time, so it counts for less.
        var moves: [[Int: Double]] = Array(repeating: [:], count: order.count)
        var last: Int?, rested = false
        func meet(_ a: Int, _ b: Int, _ w: Double) { if a != b { moves[a][b, default: 0] += w; moves[b][a, default: 0] += w } }
        for c in playing {
            guard let c, let i = indexOf[c] else { rested = true; continue }
            if let l = last { meet(l, i, rested ? 0.5 : 1) }
            last = i; rested = false
        }
        if let l = last { meet(l, 0, 0.5) }
        let count = Double(max(playing.count, 1))

        // The keys of each position and what it costs by itself, worked out once: they are asked for thousands of times.
        let keys = shapes.map { $0.map { $0.map(\.midi) } }
        let own: [[Double]] = keys.map { $0.map { s in
            let low = s[0], high = s[s.count - 1]
            var cost = Double(max(0, 59 - low)) * 0.8 + Double(max(0, low - 64)) * 1.2 + Double(max(0, high - low - 9)) * 0.8
            for (a, b) in zip(s, s.dropFirst()) where b - a == 1 { cost += 6 }
            return cost
        } }
        let neighbours = moves.map { $0.sorted { $0.key < $1.key } }
        let weight = max(1, count / Double(order.count))
        func distance(_ a: [Int], _ b: [Int]) -> Double {
            if a.count == b.count {
                var sum = 0
                for i in a.indices { sum += abs(a[i] - b[i]) }
                return Double(sum)
            }
            return 1.5 * Double(abs(a[0] - b[0]) + abs(a[a.count - 1] - b[b.count - 1]))
        }
        func cost(_ i: Int, _ s: Int, _ picks: [Int]) -> Double {
            var c = own[i][s] * weight
            for (j, w) in neighbours[i] { c += w * distance(keys[i][s], keys[j][picks[j]]) }
            return c
        }
        // From each position of the first chord, settle the others one at a time until nothing improves; keep the best.
        var best: (cost: Double, picks: [Int])?
        for start in shapes[0].indices {
            var picks = [start]
            for i in order.indices.dropFirst() {
                let before = keys[i - 1][picks[i - 1]]
                let costs = keys[i].indices.map { own[i][$0] + distance(before, keys[i][$0]) }
                picks.append(costs.indices.min { (costs[$0], $0) < (costs[$1], $1) }!)
            }
            for _ in 0..<12 {
                var changed = false
                for i in order.indices {
                    let now = cost(i, picks[i], picks)
                    if let better = shapes[i].indices.map({ (cost(i, $0, picks), $0) }).min(by: { $0 < $1 }), better.0 < now - 1e-9 { picks[i] = better.1; changed = true }
                }
                if !changed { break }
            }
            var total = 0.0
            for i in order.indices {
                total += own[i][picks[i]] * weight
                for (j, w) in neighbours[i] where j > i { total += w * distance(keys[i][picks[i]], keys[j][picks[j]]) }
            }
            if best.map({ total < $0.cost - 1e-9 }) ?? true { best = (total, picks) }
        }
        var out: [TypedChord: Hands] = [:]
        for (i, c) in order.enumerated() {
            let left = leftHand(c)
            out[c] = Hands(right: shapes[i][best!.picks[i]], bass: left.bass, middle: left.middle, octave: left.octave)
        }
        return out
    }

    // MARK: Writing a bar

    /// One bar in the app's compact notation, each hand on its own.
    static func bar(slots: [Playing], beats: ChordSheet.Beats, way: ChordWay, octave: Bool = false) -> ChordNotes.Bar {
        let pattern = way.pattern(beats)
        var right: [(length: Int, text: String)] = [], left: [(length: Int, text: String)] = []
        func note(_ p: SpelledPitch, _ finger: Int?) -> (name: String, finger: String) {
            (NoteName(p.step, p.alter).ascii + "\(p.octave)", finger.map { "/\($0)" } ?? "")
        }
        func add(_ keys: [(SpelledPitch, Int?)], _ length: Int, to hand: inout [(length: Int, text: String)]) {
            if keys.count == 1 {
                let n = note(keys[0].0, keys[0].1)
                hand.append((length, n.name + "§" + n.finger))
            } else {
                hand.append((length, "[" + keys.map { let n = note($0.0, $0.1); return n.name + n.finger }.joined(separator: " ") + "]§"))
            }
        }
        for slot in slots {
            guard let h = slot.hands else {
                right.append((slot.length, "r§")); left.append((slot.length, "r§"))
                continue
            }
            // A power chord has two notes; rolled, the low one comes back an octave up.
            let rolled = h.right.count == 2 ? h.right + [SpelledPitch(step: h.right[0].step, alter: h.right[0].alter, octave: h.right[0].octave + 1)] : h.right
            let usual = usualFingers(h.right.map(\.midi))
            let fingers = usual ?? FingeringRules.chordFingers(rolled.map(\.midi), hand: .right, size: .smaller) ?? [1, 3, 5]
            // One beat is too short to roll three notes: the chord is struck, so that none of it is lost.
            let short = way == .rollingRight && slot.length < 3
            for hit in short ? [ChordWay.Hit(at: 0, length: slot.length, note: .chord)] : pattern.right where hit.at < slot.length {
                let length = min(hit.length, slot.length - hit.at)
                switch hit.note {
                case .chord: add(h.right.enumerated().map { ($0.element, usual?[$0.offset]) }, length, to: &right)
                case .low: add([(rolled[0], fingers[0])], length, to: &right)
                case .middle: add([(rolled[1], fingers[1])], length, to: &right)
                case .high: add([(rolled[2], fingers[2])], length, to: &right)
                }
            }
            for hit in pattern.left where hit.at < slot.length {
                let length = min(hit.length, slot.length - hit.at)
                switch hit.note {
                case .bass:
                    // Eight low notes a bar tire the little finger: the third takes them.
                    add(octave ? [(h.bass, nil), (h.octave, nil)] : [(h.bass, way == .driving ? 3 : 5)], length, to: &left)
                case .both: add([(h.bass, nil), (h.octave, nil)], length, to: &left)
                case .octave: add([(h.octave, 1)], length, to: &left)
                case .middle:
                    // With no note between, the octave stands in: with the thumb, as the octave is.
                    // The thumb takes it too where the octave is not reached and the hand would have to stretch.
                    let top = pattern.left.contains { $0.note == .octave && $0.at < slot.length }
                    if let m = h.middle { add([(m, way == .rootAndFifth || (!top && m.midi - h.bass.midi > 7) ? 1 : 2)], length, to: &left) } else { add([(h.octave, 1)], length, to: &left) }
                }
            }
        }
        /// A length is written only where it changes, as the notation carries it on.
        func written(_ hand: [(length: Int, text: String)]) -> String {
            var before = 0
            return hand.map { n in
                defer { before = n.length }
                return n.text.replacingOccurrences(of: "§", with: n.length == before ? "" : ":" + (codes[n.length] ?? "w"))
            }.joined(separator: " ")
        }
        return ChordNotes.Bar(right: written(right), left: written(left))
    }

    private static let codes = [1: "e", 2: "q", 3: "q.", 4: "h", 6: "h.", 8: "w"]
}
