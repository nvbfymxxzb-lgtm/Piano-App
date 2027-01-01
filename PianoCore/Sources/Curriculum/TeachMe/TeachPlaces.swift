import MusicModel
import PracticeEngine

// How a hand gets along the keys in a song (docs/TEACH-ME.md, "How the hands move"): each place it has, and each move
// out of it. What is a move, of which kind, how far and on which finger it lands comes from the lines above the keys and
// the drawn hand (`HandCaptions`, `HandPlaces`), so that a card never says anything else than they do. What is worth
// remembering about it is `TeachMovesFinder`.

/// How a hand came to where it is.
public enum TeachHow: Hashable, Sendable {
    /// Its first notes, or its first after a rest of a bar or more.
    case begins
    /// The whole hand goes along. `keys`: how many white keys, when the line above the keys counts them.
    case moves(keys: Int?, right: Bool)
    case thumbUnder(after: Int)
    case crossOver(finger: Int)
    /// The thumb's place is another and the lines above the keys call it no move: the hand opens, closes or turns a little.
    case shifts(right: Bool)
    /// The thumb keeps its place and the fingers take other keys.
    case reaches
    /// It goes on as it is.
    case stays

    var isPass: Bool { switch self { case .thumbUnder, .crossOver: return true; default: return false } }
}

/// What one hand strikes at one moment, and how it got there.
struct TeachMoment: Hashable, Sendable {
    var bar: Int
    var onset: Rational
    /// Low to high.
    var keys: [TeachKey]
    var how: TeachHow
    /// The key under the thumb of the drawn hand.
    var thumb: Int
    var timeUs: Int64
    /// When the hand's last note before this began, when its sound ended, and this one's own end.
    var beforeUs: Int64
    var silentUs: Int64
    var endUs: Int64
}

extension TeachHand {
    /// Every moment of both hands. `score`: with the music's own numbers; `numbers`: the app's for chords.
    static func moments(_ song: SongEntry, score: Score, handSize: HandSize) -> [Hand: [TeachMoment]] {
        let timeline = score.timeline(passage: score.wholePassage), numbers = ChordFingers.suggested(for: score, size: handSize)
        // The lines do not call the same move again within a few seconds, and here each one counts: with every time
        // stretched there is no "within a few seconds". Nothing else there goes by the clock.
        let slow: Int64 = 1000
        let attacks = timeline.attacks.map { a in var a = a; a.timeUs *= slow; a.durationUs *= slow; return a }
        guard !attacks.isEmpty else { return [:] }
        var names: [String: String] = [:], notes: [String: ScoreNote] = [:]
        for n in score.notes { names[n.id] = n.pitch.name; notes[n.id] = n }
        let guide = HandGuide.Prepared(attacks: attacks, handSize: handSize, chordNumbers: numbers)
        // Level 3: every change of place is one.
        let places = HandPlaces(attacks: attacks, handSize: handSize, names: names, guide: guide, level: 3, preferFlats: score.prefersFlats)
        let captions = HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: 3, preferFlats: score.prefersFlats, barStartsUs: timeline.measureStartsUs.map { $0 * slow })
        var out: [Hand: [TeachMoment]] = [:]
        for hand in [Hand.left, .right] {
            var mine: [TeachMoment] = [], silent: Int64 = 0
            for (t, group) in ExpectedAttack.groupedByTime(attacks.filter { $0.hand == hand }) {
                guard let line = captions.lines(atUs: t, nextAtUs: nil).first(where: { $0.hand == hand }), let now = line.now else { continue }
                var keys: [Int: TeachKey] = [:]
                for a in group {
                    guard let n = notes[a.noteId] else { continue }
                    let f = a.finger ?? numbers[a.noteId]
                    if keys[a.midi] == nil || keys[a.midi]?.finger == nil { keys[a.midi] = TeachKey(pitch: n.pitch, finger: f) }
                }
                let low = keys.sorted { $0.key < $1.key }.map(\.value), thumb = line.place.thumbMidi, last = mine.last
                let bar = group[0].measureIndex
                var how: TeachHow
                switch now.verb {
                case .stay: how = .stays
                case .move(let n, let way): how = .moves(keys: n, right: way > 0)
                case .thumbUnder(let f): how = .thumbUnder(after: f)
                case .crossOver(let f): how = .crossOver(finger: f)
                case .position, .keys, .jumps, .quickMoves:
                    how = last.map { $0.thumb == thumb ? .reaches : .shifts(right: thumb > $0.thumb) } ?? .begins
                }
                // A rest of a bar or more: as the lines have it, the place is named again in full.
                if last == nil { how = .begins }
                let end = group.map { $0.timeUs + $0.durationUs }.max()! / slow
                mine.append(TeachMoment(bar: bar, onset: group[0].onsetInMeasure, keys: low, how: how, thumb: thumb, timeUs: t / slow, beforeUs: last?.timeUs ?? 0, silentUs: silent, endUs: end))
                silent = max(silent, end)
            }
            out[hand] = mine
        }
        return out
    }
}

extension TeachPlan {
    /// Each hand's places and how it gets to them, for `pianotool teach <song> -places`.
    public static func places(_ song: SongEntry, handSize: HandSize = .average) -> String {
        let all = TeachHand.moments(song, score: song.score, handSize: handSize), words = TeachWords(score: song.score)
        let maker = TeachMaker(song, handSize: handSize), moves = TeachMovesFinder(score: song.score, moments: all, finder: maker.finder)
        var out = "\(song.title) [\(song.id)], level \(song.level)\n"
        for r in PieceOutline.make(song).parts.map(\.measures) {
            out += "\(words.bars(r))\n"
            for h in [Hand.left, .right] {
                var line = "  \(h == .left ? "L" : "R")"
                for m in (all[h] ?? []) where r.contains(m.bar) {
                    let keys = m.keys.map { "\($0.pitch.description)\($0.finger.map { "/\($0)" } ?? "")" }.joined(separator: "+")
                    let thumb = MIDINote.name(m.thumb)
                    switch m.how {
                    case .stays: line += " \(keys)"
                    case .reaches: line += " ~\(keys)"
                    case .begins: line += " [\(words.name(m.bar)): thumb \(thumb)] \(keys)"
                    case .shifts(let right): line += "\n     [\(words.name(m.bar)): shifts \(right ? "→" : "←") thumb \(thumb)] \(keys)"
                    case .moves(let n, let right): line += "\n     [\(words.name(m.bar)): MOVES \(n.map(String.init) ?? "?")\(right ? "→" : "←") thumb \(thumb)\(m.timeUs > m.silentUs + 30_000 ? " rest" : "")] \(keys)"
                    case .thumbUnder(let f): line += "\n     [\(words.name(m.bar)): UNDER \(f) thumb \(thumb)] \(keys)"
                    case .crossOver(let f): line += "\n     [\(words.name(m.bar)): OVER \(f) thumb \(thumb)] \(keys)"
                    }
                }
                out += line + "\n"
                if let route = moves.route(h, r) { out += "     ➜ \(words.line(route) ?? "– (\(route.changes) changes)")\n" }
            }
        }
        return out
    }
}
