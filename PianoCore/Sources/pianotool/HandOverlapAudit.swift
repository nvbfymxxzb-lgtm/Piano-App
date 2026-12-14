import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool hand-overlap [song-id] [white key width] [key height]`: every moment of every song (or one) where the two
/// drawn hands cover the same place or touch, and why, worst songs first. A moment is each time a note starts, with the
/// hands `HandGuide.Prepared.shapes(atUs:)` gives then, drawn as the app draws them (`HandPicture`).
enum HandOverlapAudit {
    enum Cause: String, CaseIterable {
        case music = "m: the music crosses or shares keys"
        case close = "a: notes close"
        case drawing = "b: drawing too wide"
        case position = "c: positions"
        case stale = "d: stale key"
    }

    struct Moment {
        var song: String, bar: Int, timeUs: Int64, overlap: Double, touching: Double, cause: Cause, detail: String
    }

    static func run(_ songs: [SongEntry], whiteWidth w: Double, keyHeight h: Double, verbose: Bool) {
        let rest = HandPicture.restHeight(compact: false)
        let lowest = HandShape.centre(of: 21) - 0.5
        var moments = 0, overlapping: [Moment] = [], touchingOnly = 0
        var perSong: [String: (moments: Int, over: Int, touch: Int, causes: [Cause: Int], worst: Double)] = [:]
        let started = Date()
        var drawn = (plain: 0, plainSeconds: 0.0, room: 0, roomSeconds: 0.0)
        for song in songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            let prepared = HandGuide.Prepared(attacks: attacks)
            var memo: [HandShape: (HandPicture, [[HandPicture.Point]])] = [:]
            func picture(_ s: HandShape) -> (HandPicture, [[HandPicture.Point]]) {
                if let p = memo[s] { return p }
                let clock = Date()
                let p = HandPicture(hand: s.hand, positions: s.positions, lowestWhite: lowest, whiteWidth: w, keyHeight: h, rest: rest,
                                    resting: s.resting, room: s.room)
                let took = Date().timeIntervalSince(clock)
                if s.room == nil { drawn.plain += 1; drawn.plainSeconds += took } else { drawn.room += 1; drawn.roomSeconds += took }
                let r = (p, HandOverlap.polygons(p))
                memo[s] = r
                return r
            }
            var entry = perSong[song.id] ?? (0, 0, 0, [:], 0)
            for t in Array(Set(attacks.map(\.timeUs))).sorted() {
                let shapes = prepared.shapes(atUs: t)
                guard let r = shapes.first(where: { $0.hand == .right }), let l = shapes.first(where: { $0.hand == .left }) else { continue }
                moments += 1
                entry.moments += 1
                let result = HandOverlap.measure(picture(r).1, picture(l).1, bottom: h + rest)
                guard result.touching > 0 else { continue }
                if result.overlap <= 0 { touchingOnly += 1; entry.touch += 1; continue }
                let sounding = attacks.filter { $0.timeUs <= t && $0.timeUs + max($0.durationUs, 1) > t }
                let (cause, detail) = classify(r, l, sounding: sounding)
                let bar = (attacks.first { $0.timeUs == t }?.measureIndex ?? 0) + 1
                overlapping.append(Moment(song: song.id, bar: bar, timeUs: t, overlap: result.overlap, touching: result.touching, cause: cause, detail: detail))
                entry.over += 1
                entry.causes[cause, default: 0] += 1
                entry.worst = max(entry.worst, result.overlap)
            }
            perSong[song.id] = entry
        }
        print(String(format: "moments with both hands: %d; overlapping: %d; touching only (under 1.5 pt apart): %d; %.1f s",
                     moments, overlapping.count, touchingOnly, Date().timeIntervalSince(started)))
        print(String(format: "pictures: %d without the other hand near, %.2f ms each; %d with it (room), %.2f ms each",
                     drawn.plain, drawn.plainSeconds * 1000 / Double(max(drawn.plain, 1)), drawn.room, drawn.roomSeconds * 1000 / Double(max(drawn.room, 1))))
        var totals: [Cause: Int] = [:]
        for m in overlapping { totals[m.cause, default: 0] += 1 }
        print("by cause: " + Cause.allCases.map { "\($0.rawValue) \(totals[$0] ?? 0)" }.joined(separator: ", "))
        let sizes = overlapping.map(\.overlap).sorted()
        if !sizes.isEmpty {
            print(String(format: "overlap area pt²: median %.0f, 90%% %.0f, max %.0f", sizes[sizes.count / 2], sizes[sizes.count * 9 / 10], sizes.last!))
        }
        for (id, e) in perSong.filter({ $0.value.over + $0.value.touch > 0 }).sorted(by: { ($0.value.over, $0.value.worst) > ($1.value.over, $1.value.worst) }) {
            print(String(format: "%@: %d of %d moments overlap (worst %.0f pt²), %d touch; ", id, e.over, e.moments, e.worst, e.touch)
                  + Cause.allCases.compactMap { c in e.causes[c].map { "\(c.rawValue) \($0)" } }.joined(separator: ", "))
            if verbose {
                for m in overlapping.filter({ $0.song == id }).sorted(by: { $0.overlap > $1.overlap }).prefix(6) {
                    print(String(format: "    bar %d  %.0f pt²  %@  %@", m.bar, m.overlap, m.cause.rawValue, m.detail))
                }
            }
        }
    }

    /// Why two hands overlap at a moment. Positions on the white-key scale; the right hand's rise from the thumb, the
    /// left hand's fall.
    static func classify(_ r: HandShape, _ l: HandShape, sounding: [ExpectedAttack]) -> (HandOverlapAudit.Cause, String) {
        let rAll = r.positions.min()!, lAll = l.positions.max()!
        let rPlay = (0..<5).filter { r.keys[$0] != nil }.map { r.positions[$0] }.min() ?? rAll
        let lPlay = (0..<5).filter { l.keys[$0] != nil }.map { l.positions[$0] }.max() ?? lAll
        // The notes sounding now: do the hands themselves cross, or come within a white key of each other?
        let rNow = sounding.filter { $0.hand == .right }.map { HandShape.centre(of: $0.midi) }.min()
        let lNow = sounding.filter { $0.hand == .left }.map { HandShape.centre(of: $0.midi) }.max()
        let names = { (s: HandShape) in (0..<5).map { s.keys[$0].map { MIDINote.name($0) } ?? "·" }.joined(separator: " ") }
        let detail = String(format: "R %@ | L %@ | gap %.1f keys (playing %.1f)", names(r), names(l), rAll - lAll, rPlay - lPlay)
        if let rNow, let lNow, rNow - lNow < HandShape.handGap - 0.01 {
            return (.music, String(format: "sounding %.1f keys apart: ", rNow - lNow) + detail)
        }
        if rPlay - lPlay < 0 { return (.position, "crossed: " + detail) }
        if rAll - lAll < min(1.0, rPlay - lPlay - 0.25) { return (.position, "filled-in finger on the other hand's side: " + detail) }
        // The nearest keys each hand shows: is the note sounding now?
        let rNear = (0..<5).filter { r.keys[$0] != nil }.min { r.positions[$0] < r.positions[$1] }.flatMap { r.keys[$0] }
        let lNear = (0..<5).filter { l.keys[$0] != nil }.max { l.positions[$0] < l.positions[$1] }.flatMap { l.keys[$0] }
        let soundingR = Set(sounding.filter { $0.hand == .right }.map(\.midi)), soundingL = Set(sounding.filter { $0.hand == .left }.map(\.midi))
        if rPlay - lPlay < 1.5 {
            let staleR = rNear.map { !soundingR.contains($0) } ?? false, staleL = lNear.map { !soundingL.contains($0) } ?? false
            if staleR || staleL { return (.stale, (staleR ? "R near key not sounding; " : "") + (staleL ? "L near key not sounding; " : "") + detail) }
            return (.close, detail)
        }
        return (.drawing, detail)
    }
}
