import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool captions <song-id> [first bar] [last bar] [left|right] [-in-time[=60]] [-small]`: what each hand's line says at every
/// moment of a passage, beside its notes and fingers and the drawn hand (docs/CAPTION-AUDIT.md). `p7.6#1`: a lesson's exercise.
/// `pianotool captions [-every] [-show=20] [song-id]`: the checker's counts, over whole songs (`-every`: every stretch of
/// 1, 2 and 4 bars, going back to each bar, in time, both hand sizes, warm-ups, drills and easier versions too).
enum Captions {
    static func run(_ args: [String], pack: ContentPack) {
        let plain = args.filter { !$0.hasPrefix("-") }
        let tempo = args.first { $0.hasPrefix("-in-time") }.map { Int($0.dropFirst(9)) ?? 100 }
        if let song = pack.songs.first(where: { $0.id == plain.first }) ?? plain.first.flatMap(exercise), !args.contains(where: { $0 == "-every" || $0.hasPrefix("-show") }) {
            lines(song, plain, tempo, args.contains("-small") ? .smaller : .average)
        } else {
            counts(pack.songs.filter { plain.isEmpty || plain.contains($0.id) }, lessons: plain.isEmpty ? pack.lessons : [], every: args.contains("-every"),
                   show: args.first { $0.hasPrefix("-show=") }.flatMap { Int($0.dropFirst(6)) } ?? 0)
        }
    }

    static func lines(_ song: SongEntry, _ args: [String], _ tempo: Int?, _ size: HandSize) {
        let bars = song.score.measures
        func index(_ k: Int) -> Int? { args.count > k ? bars.firstIndex { $0.number == args[k] } : nil }
        let first = index(1) ?? 0, last = max(first, index(2) ?? (args.count > 1 && index(1) != nil && args.count < 3 ? first : bars.count - 1))
        let hand: HandSelection = args.contains("right") ? .right : args.contains("left") ? .left : .both
        let shown = CaptionAudit(piece: song, size: size).shown(.init(measures: first...last, hand: hand, tempoPercent: tempo))
        print("\(song.title), level \(song.level), bars \(bars[first].number)–\(bars[last].number)" + (tempo.map { ", in time at \($0)%" } ?? ""))
        var said = HandWhy.Said(), arrows: [HandMove] = []
        for i in 0...shown.groups.count {
            if i < shown.groups.count {
                for a in shown.arrows[i] where !arrows.contains(a) {
                    print("  arrow \(a.direction < 0 ? "←" : "→") in the music, \(a.hand == .left ? "left" : "right") hand, at \(a.matchKey)")
                }
                arrows = shown.arrows[i]
                if tempo == nil, let why = said.say(shown.whys[i]) { print("  message: \(why.words)") }
            }
            for h in shown.hands {
                let m = h.moments[i], side = h.hand == .left ? "L" : "R"
                if i < shown.groups.count {
                    let tips = m.tips.map { $0.map(key).joined(separator: " ") } ?? "no picture"
                    print("bar \(m.bar)  \(side)  \(m.words)   [\(tips)]")
                } else { print("after the last note  \(side)") }
                print("        \(m.line.isEmpty ? "(empty)" : m.line)")
            }
        }
    }

    /// The key a drawn fingertip is on.
    private static func key(_ tip: Double) -> String {
        MIDINote.name((21...108).min { abs(HandShape.centre(of: $0) - tip) < abs(HandShape.centre(of: $1) - tip) }!)
    }

    static func counts(_ songs: [SongEntry], lessons: [Lesson], every: Bool, show: Int) {
        var jobs = CaptionSweep.whole(songs) + CaptionSweep.inTime(songs, 100) + CaptionSweep.inTime(songs, 60)
        if every {
            jobs += CaptionSweep.handSizes(songs) + CaptionSweep.goingBack(songs) + CaptionSweep.nextHidden(songs) + CaptionSweep.stretches(songs)
                + CaptionSweep.stretches(songs, tempoPercent: 100) + CaptionSweep.stretches(songs, tempoPercent: 60) + CaptionSweep.madeFrom(songs)
                + CaptionSweep.pieces("Lessons", lessons.flatMap(\.blocks).compactMap(\.inlineSong))
                + CaptionSweep.pieces("Songs from chords, every way", CaptionSweep.fromChords)
        }
        for (kind, c) in CaptionSweep.run(jobs) {
            print("\(kind): \(c.played) moments, \(c.faulty) with a fault; the hand has to move at \(c.changes); true distances \(c.distances); “stay” at \(c.stays) of \(c.couldStay)"
                  + (c.whys > 0 ? "; reasons \(c.whys)" : ""))
            for f in CaptionCheck.Fault.allCases {
                guard let n = c.faults[f] else { continue }
                print(String(format: "%8d  ", n) + f.rawValue)
                let all = c.examples.filter { $0.fault == f }.map(\.text).sorted()
                for k in Swift.stride(from: 0, to: all.count, by: max(1, all.count / max(1, show))).prefix(show) { print("            " + all[k]) }
            }
        }
    }
}
