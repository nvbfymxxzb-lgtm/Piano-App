import Foundation
import MusicModel
import PracticeEngine

/// The hand's way as a picture: a few keys, and over them one line of the way for each place, the first at the top. In each
/// line stands the place's key by its name, over that key, and an arrow leads down to the next. So the shape of the whole way
/// is seen: two to the left, four to the right. Key names and not numbers, because a number on a key is a finger here.
/// Only sizes and places: the app and `pianotool teach -way` draw the same.
public struct TeachRoutePicture: Hashable, Sendable {
    public struct Box: Hashable, Sendable { public var x, y, width, height: Double; public var midi: Int; public var isPlace: Bool
        /// "1", or "1, 3" where two fingers take the key. Under the keys, as in every picture of keys.
        public var fingers = "" }
    public struct Disc: Hashable, Sendable { public var x, y, radius: Double; public var name: String; public var bar: Int }
    public struct Arrow: Hashable, Sendable { public var x1, y1, x2, y2: Double }

    public var width = 0.0, height = 0.0
    /// Under the keys.
    public var fingerRoom = 0.0
    public var whites: [Box] = [], blacks: [Box] = []
    public var discs: [Disc] = []
    public var arrows: [Arrow] = []
    /// Where a place's line meets its key: from under the last disc over that key.
    public var threads: [Arrow] = []
    /// The names of the bars stand left of this.
    public var left = 0.0
    public let hand: Hand

    /// The widest key with which it fits into `room`; nil when it has nothing to show or cannot fit.
    public init?(_ route: TeachRoute, room: Double, line: Double = 34, keyHeight: Double = 64, barRoom: Double = 58, widest: Double = 30, narrowest: Double = 11, fingerLine: Double = 20) {
        let marks = route.marks
        guard let lowest = marks.map(\.key.midi).min(), let highest = marks.map(\.key.midi).max() else { return nil }
        hand = route.hand
        func isBlack(_ m: Int) -> Bool { [1, 3, 6, 8, 10].contains(((m % 12) + 12) % 12) }
        var low = lowest - 2, high = highest + 2
        while isBlack(low) { low -= 1 }
        while isBlack(high) { high += 1 }
        while (low...high).filter({ !isBlack($0) }).count < 8 { low -= 1; while isBlack(low) { low -= 1 }; if (low...high).filter({ !isBlack($0) }).count < 8 { high += 1; while isBlack(high) { high += 1 } } }
        let count = (low...high).filter { !isBlack($0) }.count
        let w = min(widest, (room - barRoom) / Double(count))
        guard w >= narrowest else { return nil }
        left = barRoom
        width = barRoom + Double(count) * w
        let top = Double(marks.count) * line + 4
        height = top + keyHeight + fingerLine
        fingerRoom = fingerLine
        var centre: [Int: Double] = [:], x = barRoom
        let places = Set(marks.map(\.key.midi))
        func fingers(_ m: Int) -> String { Set(marks.filter { $0.key.midi == m }.compactMap(\.key.finger)).sorted().map(String.init).joined(separator: ", ") }
        for m in low...high where !isBlack(m) {
            whites.append(Box(x: x, y: top, width: w, height: keyHeight, midi: m, isPlace: places.contains(m), fingers: fingers(m)))
            centre[m] = x + w / 2
            x += w
        }
        for m in low...high where isBlack(m) {
            let c = centre[m - 1]! + w / 2
            blacks.append(Box(x: c - w * 0.31, y: top, width: w * 0.62, height: keyHeight * 0.6, midi: m, isPlace: places.contains(m), fingers: fingers(m)))
            centre[m] = c
        }
        let radius = line / 2 - 2
        discs = marks.enumerated().map { i, m in Disc(x: centre[m.key.midi]!, y: (Double(i) + 0.5) * line, radius: radius, name: m.key.name, bar: m.bar) }
        for (a, b) in zip(discs, discs.dropFirst()) {
            let dx = b.x - a.x, dy = b.y - a.y, far = (dx * dx + dy * dy).squareRoot()
            // From rim to rim, a little apart; straight down there is hardly any way to go.
            let from = radius + 1, to = radius + 3
            guard far > from + to else { continue }
            arrows.append(Arrow(x1: a.x + dx / far * from, y1: a.y + dy / far * from, x2: b.x - dx / far * to, y2: b.y - dy / far * to))
        }
        for m in places { if let d = discs.last(where: { $0.x == centre[m]! }) { threads.append(Arrow(x1: d.x, y1: d.y + radius, x2: d.x, y2: top)) } }
        threads.sort { $0.x1 < $1.x1 }
    }

    /// "bar 3" beside the first place in it.
    public func isNamed(_ i: Int) -> Bool { i == 0 || discs[i].bar != discs[i - 1].bar }
}

extension TeachRoute {
    /// The picture in words: "D with the thumb, then B with the thumb".
    public var spoken: String { marks.map { "\($0.key.name) with \([1, 5].contains($0.key.finger) ? "the " : "")\(TeachWords.finger($0.key.finger ?? 0))" }.joined(separator: ", then ") }
}
