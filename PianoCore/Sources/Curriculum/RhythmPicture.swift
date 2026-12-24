import Foundation
import MusicModel
import PracticeEngine

/// A rhythm exercise drawn on one line: its notes and rests, a dot for every tap, the count ("1 and 2 and"), and after a
/// run what happened to each tap. Worked out here as plain shapes, which the app paints as they are, so the drawing can
/// be tested and looked at without an iPad. It covers what the exercises use: quarter notes, pairs of eighth notes,
/// quarter rests and ties, in 4/4.
public struct RhythmPicture: Hashable, Sendable {
    /// A tap after a run: on time, early or late by some time, or never tapped.
    public struct Mark: Hashable, Sendable {
        public enum Kind: String, Hashable, Sendable { case onTime, early, late, missed }
        public let kind: Kind
        public init(_ kind: Kind) { self.kind = kind }
    }

    public struct Look: Hashable, Sendable {
        /// The tap dots and the count under the notes.
        public var counts = true
        /// One bar under the other, where two do not fit side by side.
        public var stacked = false
        /// Only this bar, without the time signature (the small picture on the Theory page).
        public var onlyBar: Int?
        public var scale = 1.0
        public init(counts: Bool = true, stacked: Bool = false, onlyBar: Int? = nil, scale: Double = 1) {
            self.counts = counts; self.stacked = stacked; self.onlyBar = onlyBar; self.scale = scale
        }
    }

    /// Its own type: `CGPoint` is not `Hashable` everywhere the core is built.
    public struct Point: Hashable, Sendable {
        public let x: Double, y: Double
        public init(x: Double, y: Double) { self.x = x; self.y = y }
    }

    public enum Ink: Hashable, Sendable { case ink, quiet, faint, correct, timing, white }

    public enum Shape: Hashable, Sendable {
        case line([Point], width: Double, ink: Ink)
        case fill([Point], ink: Ink)
        /// A note head: an ellipse leaning up to the right.
        case head(Point, width: Double, height: Double)
        case disc(Point, radius: Double, ink: Ink)
        case ring(Point, radius: Double, width: Double, ink: Ink, dashed: Bool)
        /// Centred on the point, across and down.
        case text(String, Point, size: Double, bold: Bool, serif: Bool, ink: Ink)
    }

    struct Note: Hashable, Sendable { let eighth: Int; let eighths: Int; let taps: Bool }
    /// Each bar's notes, in eighths from its start.
    let bars: [[Note]]

    public init(score: Score) {
        bars = score.measures.map { m in
            score.notes.filter { $0.measureIndex == m.index && $0.hand == .right }.sorted { $0.onset < $1.onset }.map {
                Note(eighth: Int(($0.onset.doubleValue * 8).rounded()), eighths: max(1, Int(($0.duration.doubleValue * 8).rounded())), taps: $0.isAttack)
            }
        }
    }

    public var tapCount: Int { bars.joined().filter(\.taps).count }

    /// What happened to each tap of a graded run, in order; nil for a run that was not graded. `taps` is the timeline the
    /// run was graded against (`RhythmOnly.timeline`). Extra taps have no place in the picture: the card names them.
    public static func marks(report: AttemptReport, taps: PassageTimeline) -> [Mark]? {
        guard report.result.isGraded else { return nil }
        var kinds: [String: Mark.Kind] = [:]
        for e in report.evaluations {
            guard let id = e.expectedId else { continue }
            switch e.classification {
            case .onTime, .hit: kinds[id] = .onTime
            case .early: kinds[id] = .early
            case .late: kinds[id] = .late
            default: kinds[id] = .missed
            }
        }
        return taps.attacks.map { Mark(kinds[$0.id] ?? .missed) }
    }

    /// The height the drawing needs.
    public func height(_ look: Look) -> Double { (look.counts ? 172 : 80) * look.scale * Double(look.stacked ? bars.count : 1) }

    public func shapes(width: Double, look: Look = Look(), marks: [Mark]? = nil) -> [Shape] {
        let s = look.scale
        let shown = look.onlyBar.map { [$0] } ?? Array(bars.indices)
        let signature = look.onlyBar == nil
        let left = (signature ? 48 : 6) * s, lineHeight = height(look) / Double(look.stacked ? bars.count : 1)
        let barWidth = (width - left - 8 * s) / Double(look.stacked ? 1 : max(1, shown.count))
        let inset = (barWidth > 260 * s ? 26 : 18) * s, step = (barWidth - inset - 4 * s) / 8
        let saysAnd = bars.joined().contains { $0.eighths == 1 }
        var out: [Shape] = [], tap = 0

        for (i, b) in shown.enumerated() where bars.indices.contains(b) {
            let row = look.stacked ? i : 0, column = look.stacked ? 0 : i
            let y = Double(row) * lineHeight + (look.counts ? 58 : 50) * s
            let x0 = left + Double(column) * barWidth
            func x(_ eighth: Int) -> Double { x0 + inset + (Double(eighth) + 0.18) * step }
            func p(_ px: Double, _ py: Double) -> Point { Point(x: px, y: py) }

            // The line, the time signature at the start of each row, and the bar line.
            if column == 0 {
                out.append(.line([p((signature ? 36 : 2) * s, y), p(left + (look.stacked ? 1 : Double(shown.count)) * barWidth, y)], width: 1.4 * s, ink: .ink))
                if signature {
                    out.append(.text("4", p(20 * s, y - 12 * s), size: 27 * s, bold: true, serif: true, ink: .ink))
                    out.append(.text("4", p(20 * s, y + 12 * s), size: 27 * s, bold: true, serif: true, ink: .ink))
                }
            }
            out.append(.line([p(x0 + barWidth, y - 20 * s), p(x0 + barWidth, y + 20 * s)], width: 1.6 * s, ink: .ink))

            // Notes, with a beam over two eighth notes of one beat, and a curve from a note to the one tied to it.
            // The heads are a little smaller where eighth notes stand close, so two never run into each other.
            let notes = bars[b], r = min(8.5 * s, max(6 * s, step * 0.5)), top = y - 42 * s
            for (j, note) in notes.enumerated() {
                let nx = x(note.eighth), stem = nx + r * 0.9
                out.append(.head(p(nx, y), width: 2 * r, height: 1.44 * r))
                out.append(.line([p(stem, y - 2 * s), p(stem, top)], width: 2 * s, ink: .ink))
                if note.eighths == 1, note.eighth % 2 == 0, j + 1 < notes.count, notes[j + 1].eighths == 1, notes[j + 1].eighth == note.eighth + 1 {
                    let end = x(notes[j + 1].eighth) + r * 0.9
                    out.append(.line([p(stem - s, top + 3 * s), p(end + s, top + 3 * s)], width: 6 * s, ink: .ink))
                }
                if !note.taps, j > 0 {
                    let a = x(notes[j - 1].eighth) + 3 * s, c = nx - 3 * s, up = y + 11 * s
                    func curve(_ low: Double) -> [Point] {
                        (0...12).map { k in
                            let t = Double(k) / 12
                            return p(a + (c - a) * t, up + 2 * t * (1 - t) * low)
                        }
                    }
                    out.append(.fill(curve(12 * s) + curve(7.5 * s).reversed(), ink: .ink))
                }
            }
            for beat in 0..<4 where !notes.contains(where: { $0.eighth <= beat * 2 && $0.eighth + $0.eighths > beat * 2 }) {
                out.append(.fill(Self.rest(at: p(x(beat * 2), y), scale: 1.15 * s), ink: .ink))
            }

            guard look.counts else { continue }
            // Under each place in the count: a dot to tap, a ring to stay silent, or how the tap went; then the count.
            // A word next to another word goes a little lower, so "late" and "no tap" never run together.
            let dots = y + 42 * s, count = y + 68 * s
            var lastWord = (eighth: -2, low: false)
            for eighth in 0..<8 where eighth % 2 == 0 || saysAnd {
                let isTap = notes.contains { $0.eighth == eighth && $0.taps }, onBeat = eighth % 2 == 0, cx = x(eighth)
                var mark: Mark.Kind?
                if isTap {
                    if let marks, marks.indices.contains(tap) { mark = marks[tap].kind }
                    tap += 1
                }
                switch mark {
                case nil where isTap: out.append(.disc(p(cx, dots), radius: 8.5 * s, ink: .ink))
                case nil: if onBeat { out.append(.ring(p(cx, dots), radius: 7.5 * s, width: 1.8 * s, ink: .faint, dashed: false)) }
                case .onTime?:
                    out.append(.disc(p(cx, dots), radius: 10.5 * s, ink: .correct))
                    out.append(.line([p(cx - 4.5 * s, dots + 0.3 * s), p(cx - 1.3 * s, dots + 3.5 * s), p(cx + 4.7 * s, dots - 3 * s)], width: 2.2 * s, ink: .white))
                case .missed?: out.append(.ring(p(cx, dots), radius: 9.5 * s, width: 2.5 * s, ink: .timing, dashed: true))
                case .early?, .late?:
                    let aside = min(0.26 * step, 10 * s) * (mark == .early ? -1 : 1)
                    out.append(.ring(p(cx, dots), radius: 9.5 * s, width: 1.5 * s, ink: .faint, dashed: false))
                    out.append(.disc(p(cx + aside, dots), radius: 9 * s, ink: .timing))
                }
                out.append(.text(onBeat ? "\(eighth / 2 + 1)" : "and", p(cx, count), size: (onBeat ? 17 : 14) * s, bold: isTap, serif: false, ink: isTap ? .ink : .quiet))
                if let mark, mark != .onTime {
                    lastWord = (eighth, eighth - lastWord.eighth == 1 && !lastWord.low)
                    out.append(.text(mark == .missed ? "no tap" : mark.rawValue, p(cx, count + (lastWord.low ? 36 : 21) * s), size: 14 * s, bold: true, serif: false, ink: .timing))
                }
            }
        }
        return out
    }

    /// A quarter rest, about 28 points high at scale 1, its middle on the line.
    private static func rest(at o: Point, scale: Double) -> [Point] {
        func curve(_ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double), _ d: (Double, Double)) -> [(Double, Double)] {
            (1...8).map { k in
                let t = Double(k) / 8, u = 1 - t
                let w = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                return (w.0 * a.0 + w.1 * b.0 + w.2 * c.0 + w.3 * d.0, w.0 * a.1 + w.1 * b.1 + w.2 * c.1 + w.3 * d.1)
            }
        }
        var q: [(Double, Double)] = [(-4, -17), (5, -6)]
        q += curve((5, -6), (1, -1), (1, 2), (7, 9))
        q += curve((7, 9), (1, 6), (-4, 8), (0, 16))
        q += curve((0, 16), (-10, 10), (-8, 2), (0, 4))
        q += [(-6, -4)]
        q += curve((-6, -4), (-1, -8), (-1, -12), (-4, -17))
        return q.map { Point(x: o.x + $0.0 * scale, y: o.y + $0.1 * scale) }
    }

    /// The picture in words, for VoiceOver: "4 4 time. Bar 1: quarter note, two eighth notes, …". After a run, also what
    /// happened to the taps that were not on time.
    public func spoken(marks: [Mark]? = nil) -> String {
        var said = ["4 4 time."]
        for (b, notes) in bars.enumerated() {
            var words: [String] = [], eighth = 0
            while eighth < 8 {
                guard let j = notes.firstIndex(where: { $0.eighth == eighth }) else {
                    words.append("quarter rest"); eighth += 2; continue
                }
                let note = notes[j], next = j + 1 < notes.count ? notes[j + 1] : nil
                if note.eighths == 1, eighth % 2 == 0, let next, next.eighths == 1, next.eighth == eighth + 1, next.taps {
                    words.append("two eighth notes"); eighth += 2; continue
                }
                words.append((note.eighths == 1 ? "eighth note" : "quarter note") + (note.taps ? "" : " held from the note before"))
                eighth += note.eighths
            }
            said.append("Bar \(b + 1): \(words.joined(separator: ", ")).")
        }
        if let marks {
            let off = marks.filter { $0.kind != .onTime }.count
            said.append(off == 0 ? "Every tap on time." : "\(marks.count - off) of \(marks.count) taps on time.")
        } else {
            said.append("\(tapCount) taps.")
        }
        return said.joined(separator: " ")
    }
}
