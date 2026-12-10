import Foundation
import MusicModel
import PracticeEngine

/// `pianotool hand-svg <file.svg>`: the drawn hands over a keyboard, layered as the app draws them, to look at the
/// hand drawing without an iPad. Three keyboards: five-finger positions, a chord with black keys, a wide stretch.
enum HandPreview {
    static func svg(whiteWidth w: Double = 32, keyHeight h: Double = 112) -> String {
        let rest = HandPicture.restHeight(compact: false), low = 48, high = 84
        let examples: [[(Hand, [Int])]] = [
            [(.left, [55, 53, 52, 50, 48]), (.right, [60, 62, 64, 65, 67])],     // C position, both hands
            [(.left, [62, 61, 59, 57, 55]), (.right, [62, 66, 69, 71, 74])],     // D major: F sharp and C sharp
            [(.left, [60, 55, 52, 50, 48]), (.right, [64, 67, 70, 72, 76])],     // spread and a black key
            [(.left, [55, 59, 57, 53, 52]), (.right, [65, 62, 64, 67, 69])],     // thumbs passing under the hand (scales)
        ]
        let lowestWhite = HandShape.centre(of: low) - 0.5
        let whites = (low...high).filter { !isBlack($0) }
        let width = Double(whites.count) * w
        let rowHeight = h + rest + 24
        var out = "<svg xmlns='http://www.w3.org/2000/svg' width='\(Int(width + 20))' height='\(Int(rowHeight * Double(examples.count) + 20))' font-family='-apple-system, Helvetica, Arial'>\n"
        out += "<rect width='100%' height='100%' fill='#f2f2f7'/>\n"
        for (row, hands) in examples.enumerated() {
            let oy = 10 + Double(row) * rowHeight
            out += "<g transform='translate(10,\(oy))'>\n<clipPath id='c\(row)'><rect width='\(width)' height='\(h + rest)'/></clipPath>\n"
            for (i, _) in whites.enumerated() {
                out += "<rect x='\(Double(i) * w)' y='0' width='\(w - 1)' height='\(h)' rx='3' fill='white' stroke='#888'/>\n"
            }
            for (i, n) in whites.enumerated() where isBlack(n + 1) && n + 1 <= high {
                out += "<rect x='\(Double(i + 1) * w - w * 0.31)' y='0' width='\(w * 0.62)' height='\(h * 0.62)' rx='3' fill='black'/>\n"
            }
            out += "<g clip-path='url(#c\(row))'>\n"
            for (hand, keys) in hands {
                let positions = keys.map { HandShape.centre(of: $0) }
                let pic = HandPicture(hand: hand, positions: positions, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest)
                out += draw(pic, whiteWidth: w, keysHeight: h, rest: rest, id: "\(row)\(hand.rawValue)", pressing: [2])
            }
            out += "</g></g>\n"
        }
        return out + "</svg>\n"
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
