import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool hand-svg <file.svg>`: the drawn hands over a keyboard, layered as the app draws them, to look at the
/// hand drawing without an iPad. Three keyboards: five-finger positions, a chord with black keys, a wide stretch.
enum HandPreview {
    static func svg(whiteWidth w: Double = 32, keyHeight h: Double = 112) -> String {
        let examples: [[(Hand, [Int])]] = [
            [(.left, [55, 53, 52, 50, 48]), (.right, [60, 62, 64, 65, 67])],     // C position, both hands
            [(.left, [62, 61, 59, 57, 55]), (.right, [62, 66, 69, 71, 74])],     // D major: F sharp and C sharp
            [(.left, [60, 55, 52, 50, 48]), (.right, [64, 67, 70, 72, 76])],     // spread and a black key
            [(.left, [55, 59, 57, 53, 52]), (.right, [65, 62, 64, 67, 69])],     // thumbs passing under the hand (scales)
        ]
        return svg(rows: examples.map { $0.map { ($0.0, $0.1.map { HandShape.centre(of: $0) }, [2], nil) } },
                   low: 48, high: 84, whiteWidth: w, keyHeight: h, title: nil)
    }

    /// Rows of hands over a keyboard from `low` to `high` (white keys at both ends); in each hand the fingers in
    /// `pressing` are drawn pressing.
    static func svg(rows: [[(Hand, [Double], Set<Int>, Double?)]], low: Int, high: Int, whiteWidth w: Double, keyHeight h: Double, title: String?,
                    asked: [[(Int, Hand)]] = []) -> String {
        let rest = HandPicture.restHeight(compact: false)
        let lowestWhite = HandShape.centre(of: low) - 0.5
        let whites = (low...high).filter { !isBlack($0) }
        let width = Double(whites.count) * w
        let rowHeight = h + rest + 24
        let top = title == nil ? 10.0 : 34.0
        var out = "<svg xmlns='http://www.w3.org/2000/svg' width='\(Int(width + 20))' height='\(Int(rowHeight * Double(rows.count) + top + 10))' font-family='-apple-system, Helvetica, Arial'>\n"
        out += "<rect width='100%' height='100%' fill='#f2f2f7'/>\n"
        if let title { out += "<text x='10' y='22' font-size='15' font-weight='700' fill='#333'>\(title)</text>\n" }
        for (row, hands) in rows.enumerated() {
            let oy = top + Double(row) * rowHeight
            out += "<g transform='translate(10,\(oy))'>\n<clipPath id='c\(row)'><rect width='\(width)' height='\(h + rest)'/></clipPath>\n"
            for (i, _) in whites.enumerated() {
                out += "<rect x='\(Double(i) * w)' y='0' width='\(w - 1)' height='\(h)' rx='3' fill='white' stroke='#888'/>\n"
            }
            for (i, n) in whites.enumerated() where isBlack(n + 1) && n + 1 <= high {
                out += "<rect x='\(Double(i + 1) * w - w * 0.31)' y='0' width='\(w * 0.62)' height='\(h * 0.62)' rx='3' fill='black'/>\n"
            }
            out += "<g clip-path='url(#c\(row))'>\n"
            for (hand, positions, pressing, room) in hands {
                // Fingers not pressing rest at the white keys' depth, as in the app (`HandShape.resting`), in the song rows.
                let resting = title == nil ? Set<Int>() : Set(1...5).subtracting(pressing)
                let pic = HandPicture(hand: hand, positions: positions, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest,
                                      resting: resting, room: room)
                out += draw(pic, whiteWidth: w, keysHeight: h, rest: rest, id: "\(row)\(hand.rawValue)", pressing: pressing)
            }
            out += "</g>\n"
            // The keys asked for at that moment, a dot in the hand's colour at the back of the key, as the app marks them.
            if row < asked.count {
                for (midi, hand) in asked[row] {
                    let centre = (HandShape.centre(of: midi) - lowestWhite) * w
                    out += String(format: "<circle cx='%.1f' cy='%.1f' r='%.1f' fill='%@' stroke='white' stroke-width='1.5'/>", centre, 12.0, w * 0.2, colours(hand).ink)
                }
            }
            out += "</g>\n"
        }
        return out + "</svg>\n"
    }

    /// The hands a song's bars `first...last` (counted from 1) show, as the practice screen works them out: one row per
    /// change of either hand, each hand as `HandGuide` places it, filled-in fingers included.
    static func songSVG(_ song: SongEntry, bars: ClosedRange<Int>, whiteWidth w: Double = 32, keyHeight h: Double = 112) -> String {
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
        let prepared = HandGuide.Prepared(attacks: attacks)
        let times = Array(Set(attacks.filter { bars.contains($0.measureIndex + 1) }.map(\.timeUs))).sorted()
        // One row per change of either hand or of the keys asked for.
        var rows: [[HandShape]] = [], asked: [[(Int, Hand)]] = []
        var lastAsked: [Int] = []
        for t in times {
            let shapes = prepared.shapes(atUs: t)
            let now = attacks.filter { $0.timeUs == t }.sorted { $0.midi < $1.midi }
            let keys = now.map { $0.midi * ($0.hand == .right ? 1 : -1) }
            if (rows.last != shapes || keys != lastAsked), !shapes.isEmpty {
                rows.append(shapes)
                asked.append(now.map { ($0.midi, $0.hand) })
                lastAsked = keys
            }
        }
        let midis = attacks.filter { bars.contains($0.measureIndex + 1) }.map(\.midi)
        guard let lowest = midis.min(), let highest = midis.max() else { return "<svg xmlns='http://www.w3.org/2000/svg'/>\n" }
        // From a C or F a few keys below to a few keys above, so the whole hand shows.
        var low = lowest - 5, high = highest + 5
        while isBlack(low) { low -= 1 }
        while isBlack(high) { high += 1 }
        let drawn: [[(Hand, [Double], Set<Int>, Double?)]] = rows.map { shapes in
            shapes.map { shape in
                let playing = Set((1...5).filter { shape.keys[$0 - 1] != nil })
                return (shape.hand, shape.positions, playing, shape.room)
            }
        }
        return svg(rows: drawn,
                   low: low, high: high, whiteWidth: w, keyHeight: h, title: "\(song.title), bars \(bars.lowerBound)–\(bars.upperBound)", asked: asked)
    }

    static func isBlack(_ n: Int) -> Bool { [1, 3, 6, 8, 10].contains(((n % 12) + 12) % 12) }

    static func colours(_ hand: Hand) -> (ink: String, light: String, deep: String) {
        hand == .right ? ("#5c45c7", "#e9e5fa", "#cfc6f2") : ("#c76b14", "#fbeadb", "#f1cfae")
    }

    static func path(_ s: HandPicture.Shape) -> String {
        func p(_ q: HandPicture.Point) -> String { String(format: "%.1f %.1f", q.x, q.y) }
        return s.map { seg -> String in
            switch seg {
            case .move(let a): return "M\(p(a))"
            case .line(let a): return "L\(p(a))"
            case .quad(let a, let c): return "Q\(p(c)) \(p(a))"
            case .cubic(let a, let c1, let c2): return "C\(p(c1)) \(p(c2)) \(p(a))"
            case .close: return "Z"
            }
        }.joined(separator: " ")
    }

    /// The app's layering: the outline of every skin shape, then their fill on top (so the joins inside do not show),
    /// then nails, creases and the finger numbers, the back of the hand fading out toward the player.
    static func draw(_ pic: HandPicture, whiteWidth: Double, keysHeight h: Double, rest: Double, id: String, pressing: Set<Int>) -> String {
        let c = colours(pic.hand)
        var out = "<defs><linearGradient id='g\(id)' x1='0' y1='0' x2='0' y2='\(h + rest)' gradientUnits='userSpaceOnUse'>"
        out += "<stop offset='0' stop-color='\(c.light)'/><stop offset='\(h / (h + rest))' stop-color='\(c.light)'/><stop offset='1' stop-color='\(c.deep)'/></linearGradient>"
        out += "<linearGradient id='f\(id)' x1='0' y1='0' x2='0' y2='\(h + rest)' gradientUnits='userSpaceOnUse'><stop offset='0' stop-color='white'/><stop offset='\((h + rest * HandPicture.fadeFrom) / (h + rest))' stop-color='white'/><stop offset='1' stop-color='white' stop-opacity='0.15'/></linearGradient>"
        out += "<mask id='m\(id)'><rect x='-100' y='-10' width='5000' height='\(h + rest + 20)' fill='url(#f\(id))'/></mask></defs>\n"
        out += "<g mask='url(#m\(id))'>\n"
        // The thumb and hand as one shape, or the thumb first when it passes under the hand (`layers`).
        for part in pic.layers {
            for s in part { out += "<path d='\(path(s))' fill='none' stroke='\(c.ink)' stroke-opacity='0.55' stroke-width='2.2' stroke-linejoin='round'/>\n" }
            for s in part { out += "<path d='\(path(s))' fill='url(#g\(id))'/>\n" }
        }
        for s in pic.creases { out += "<path d='\(path(s))' fill='none' stroke='\(c.ink)' stroke-opacity='0.28' stroke-width='1.2' stroke-linecap='round'/>\n" }
        for s in pic.nails { out += "<path d='\(path(s))' fill='white' fill-opacity='0.75' stroke='\(c.ink)' stroke-opacity='0.35' stroke-width='1'/>\n" }
        out += "</g>\n"
        let size = HandPicture.numberSize(whiteWidth: whiteWidth)
        for i in 0..<5 {
            let q = pic.numbers[i], on = pressing.contains(i + 1)
            out += String(format: "<circle cx='%.1f' cy='%.1f' r='%.1f' fill='%@' stroke='%@' stroke-width='1.5'/>", q.x, q.y, size * HandPicture.discScale / 2, on ? c.ink : "white", c.ink)
            out += String(format: "<text x='%.1f' y='%.1f' font-size='%.1f' font-weight='800' text-anchor='middle' dominant-baseline='central' fill='%@'>%d</text>\n", q.x, q.y, size, on ? "white" : c.ink, i + 1)
        }
        out += String(format: "<text x='%.1f' y='%.1f' font-size='12' font-weight='800' text-anchor='middle' dominant-baseline='central' fill='%@'>%@</text>\n", pic.label.x, pic.label.y, c.ink, pic.hand == .right ? "R" : "L")
        return out
    }
}
