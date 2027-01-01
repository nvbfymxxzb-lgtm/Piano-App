import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool captions <song-id> [first bar] [last bar] [left|right] [-in-time[=60]] [-small]`: what each hand's line says at every
/// moment of a passage, beside its notes and fingers and the drawn hand (docs/CAPTION-AUDIT.md). `p7.6#1`: a lesson's exercise.
/// `pianotool captions [-every] [-show=20] [song-id]`: the checker's counts, over whole songs (`-every`: every stretch of
/// 1, 2 and 4 bars, going back to each bar, in time, both hand sizes, warm-ups, drills and easier versions too).
/// `pianotool captions -reasons`: how often each reason for a move is given in levels 1 to 5, and ten examples.
enum Captions {
    static func run(_ args: [String], pack: ContentPack) {
        if args.contains("-reasons") { return reasons(pack.songs) }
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

    /// `captions -reasons`: how often each reason for a move could be said in the songs of levels 1 to 5, and ten of them,
    /// taken as if by chance but the same each time.
    static func reasons(_ songs: [SongEntry]) {
        var all: [(kind: HandWhy.Kind, text: String)] = [], moves = 0, first = 0
        let some = songs.filter { $0.level <= 5 }
        for song in some {
            let shown = CaptionAudit(piece: song).shown(.init(measures: 0...(song.score.measures.count - 1)))
            var said = HandWhy.Said()
            for (i, whys) in shown.whys.enumerated() {
                moves += shown.hands.filter { $0.lines[i].then != nil }.count
                if said.say(whys) != nil { first += 1 }
                for why in whys {
                    let line = shown.hands.first { $0.hand == why.hand }!.moments[i].line
                    all.append((why.kind, "\(song.id), bar \(shown.groups[i].value[0].measureIndex + 1): \(line)\n      \(why.words)"))
                }
            }
        }
        print("\(some.count) songs, levels 1 to 5: \(moves) lines with “Then”, \(all.count) of them with a reason; \(first) said when each song is played once")
        for kind in HandWhy.Kind.allCases { print("  \(kind): \(all.filter { $0.kind == kind }.count)") }
        var x: UInt64 = 86
        for _ in 0..<min(10, all.count) {
            x = x &* 6364136223846793005 &+ 1442695040888963407
            print("  " + all[Int((x >> 33) % UInt64(all.count))].text)
        }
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
