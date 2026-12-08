import Foundation
import MusicModel

/// The drawing of a suggested hand over the keyboard (Hand guide, Drawn hands), as plain shapes, so it can be tested
/// and previewed without the app. The app turns each shape into a path; `pianotool hand-svg` draws the same shapes.
///
/// The hand is seen from above, as a player sees their own hand: fingertips on the keys the music's finger numbers
/// give, knuckles at the front edge of the keys, and the back of the hand coming toward the player into a short strip
/// below the keys, where it fades out. Proportions follow a real hand (a finger is about two thirds of a white key
/// wide, the middle finger reaches furthest, the thumb is wider and comes from the side, low on the hand), with nails
/// and faint knuckle creases, so it reads as a hand and not as an outline of sticks. Advice from the music only.
public struct HandPicture: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
        static func + (a: Point, b: Point) -> Point { Point(a.x + b.x, a.y + b.y) }
        static func - (a: Point, b: Point) -> Point { Point(a.x - b.x, a.y - b.y) }
        static func * (a: Point, k: Double) -> Point { Point(a.x * k, a.y * k) }
        var length: Double { (x * x + y * y).squareRoot() }
        var unit: Point { let l = max(length, 0.0001); return Point(x / l, y / l) }
        /// Turned a quarter: (x, y) becomes (-y, x).
        var normal: Point { Point(-y, x) }
    }

    public enum Segment: Equatable, Sendable {
        case move(Point)
        case line(Point)
        case quad(Point, control: Point)
        case cubic(Point, control1: Point, control2: Point)
        case close
    }

    /// A closed shape (or, for creases, an open stroke).
    public typealias Shape = [Segment]

    public var hand: Hand
    /// The skin: back of the hand, thumb and fingers. Overlapping shapes; drawn as one (outline of all, then fill of
    /// all on top, so the joins inside do not show).
    public var skin: [Shape]
    /// One nail per finger, thumb first.
    public var nails: [Shape]
    /// Faint lines across the fingers at the joints, and over the knuckles.
    public var creases: [Shape]
    /// Where each finger's number is drawn, thumb first: on the finger, over the key it plays.
    public var numbers: [Point]
    /// Where the "R" or "L" goes, on the back of the hand.
    public var label: Point
    public var fingerWidth: Double
    /// The tip of each finger, thumb first.
    public var tips: [Point]

    /// Fingertip depth on a white key, as a share of the key's length from its back end, thumb first: short fingers
    /// and the thumb play nearer the front edge, the middle finger reaches furthest in.
    static let whiteTip: [Double] = [0.80, 0.68, 0.64, 0.67, 0.74]
    /// The same on a black key (black keys are 62% of the white key's length).
    static let blackTip: [Double] = [0.55, 0.50, 0.46, 0.49, 0.54]
    /// Finger widths at the knuckle and at the tip, as a share of `fingerWidth`, thumb first.
    static let widths: [(base: Double, tip: Double)] = [(1.22, 1.0), (1.0, 0.88), (1.04, 0.92), (0.97, 0.86), (0.84, 0.76)]

    /// - Parameters:
    ///   - positions: each finger's place on the keyboard in white keys (thumb first), as `HandShape.positions`.
    ///   - lowestWhite: the white-key position of the keyboard's left edge.
    ///   - whiteWidth: one white key's width in points.
    ///   - keyHeight: the white keys' length in points; black keys are 62% of it.
    ///   - rest: the strip below the keys where the back of the hand shows.
    public init(hand: Hand, positions: [Double], lowestWhite: Double, whiteWidth w: Double, keyHeight h: Double, rest: Double) {
        self.hand = hand
        let fw = min(max(w * 0.66, 8), 26)
        fingerWidth = fw
        let xs = positions.prefix(5).map { ($0 - lowestWhite) * w }
        let onBlack = positions.prefix(5).map { abs($0 - $0.rounded()) < 0.01 }
        tips = (0..<5).map { Point(xs[$0], h * (onBlack[$0] ? Self.blackTip[$0] : Self.whiteTip[$0])) }
        // The thumb side is the low side for the right hand.
        let d: Double = hand == .right ? 1 : -1
        // Knuckles: a hand's width apart, leaning a third of the way toward the keys the fingertips are on, at the front
        // edge of the keys in a gentle arch (middle highest). When fingers play black keys the hand moves in a little.
        let blackShare = Double((1...4).filter { onBlack[$0] }.count) / 4
        let knuckleY = h + rest * 0.45 - h * 0.10 * blackShare
        let rise: [Double] = [0, -0.035, -0.055, -0.04, -0.005]
        let spacing = w * 0.86
        let centre = (xs[1] + xs[2] + xs[3] + xs[4]) / 4
        var knuckles: [Point] = [Point(0, 0)]
        for i in 1...4 {
            let natural = d * spacing * (Double(i) - 2.5)
            knuckles.append(Point(centre + natural + 0.35 * ((xs[i] - centre) - natural), knuckleY + rise[i] * h))
        }
        var skin: [Shape] = []
        var nails: [Shape] = []
        var creases: [Shape] = []
        var numbers: [Point] = Array(repeating: Point(0, 0), count: 5)
        // Numbers sit on the keys at the front edge, where the key's "press this" dot is, below the nail: the fingertip
        // stays in sight and the number is read on the key the finger plays.
        let numberY = h - Self.numberSize(whiteWidth: w) * Self.discScale / 2 - 1
        let index = knuckles[1], little = knuckles[4]
        // The back of the hand: a curved top just behind the knuckles, the little-finger side running down almost
        // straight, the thumb side bulging at the ball of the thumb, and the wrist past the bottom of the strip.
        let thumbSide = index.x - d * fw * 0.70, littleSide = little.x + d * fw * 0.58
        let bottom = h + rest + fw * 2.5
        var back: Shape = [.move(Point(thumbSide, index.y + fw * 0.25))]
        back.append(.quad(Point(littleSide, little.y + fw * 0.30),
                          control: Point((index.x + little.x) / 2, min(index.y, little.y) - fw * 0.55)))
        back.append(.quad(Point(littleSide - d * fw * 0.20, bottom), control: Point(littleSide + d * fw * 0.12, (little.y + bottom) / 2)))
        back.append(.line(Point(thumbSide - d * fw * 0.55, bottom)))
        back.append(.quad(Point(thumbSide, index.y + fw * 0.25), control: Point(thumbSide - d * fw * 1.05, index.y + fw * 1.4)))
        back.append(.close)
        skin.append(back)
        // Fingers 2 to 5: from inside the back of the hand to a rounded tip, slightly fuller at the middle joint.
        for i in 1...4 {
            let base = knuckles[i] + Point(0, fw * 0.7)
            let finger = Self.finger(from: base, to: tips[i], baseWidth: fw * Self.widths[i].base, tipWidth: fw * Self.widths[i].tip)
            skin.append(finger.outline)
            nails.append(finger.nail)
            creases.append(contentsOf: finger.creases)
            numbers[i] = finger.at(min(max(finger.t(numberY), 0.3), 0.62))
            // A knuckle: a small arc on the back of the hand over each finger's base.
            let k = knuckles[i]
            creases.append([.move(Point(k.x - fw * 0.28, k.y + fw * 0.05)), .quad(Point(k.x + fw * 0.28, k.y + fw * 0.05), control: Point(k.x, k.y - fw * 0.22))])
        }
        // The thumb: from low on the thumb side of the hand, bending once at its joint (bowing away from the fingers),
        // to its tip; seen from above it lies at a slant, wider than the fingers.
        let thumbTip = tips[0]
        let thumbBase = Point(index.x - d * fw * 1.5, h + rest * 1.05)
        let mid = (thumbBase + thumbTip) * 0.5
        let along = (thumbTip - thumbBase).unit
        var away = along.normal
        if away.x * d > 0 { away = away * -1 }
        let joint = mid + away * (fw * 0.22)
        let lower = Self.finger(from: thumbBase, to: joint, baseWidth: fw * 1.45, tipWidth: fw * 1.25, capped: false)
        let upper = Self.finger(from: joint - (joint - thumbBase).unit * (fw * 0.3), to: thumbTip,
                                baseWidth: fw * 1.25, tipWidth: fw * Self.widths[0].tip)
        skin.append(lower.outline)
        skin.append(upper.outline)
        nails.insert(upper.nail, at: 0)
        creases.append(contentsOf: upper.creases.prefix(1))
        numbers[0] = upper.at(min(max(upper.t(numberY), 0.3), 0.58))
        // The web of skin between thumb and index finger, so the thumb grows out of the hand.
        let indexRoot = Point(index.x - d * fw * 0.35, index.y + fw * 0.9)
        skin.append([.move(indexRoot),
                     .quad(joint, control: Point((indexRoot.x + joint.x) / 2 + d * fw * 0.1, (indexRoot.y + joint.y) / 2 + fw * 0.45)),
                     .line(thumbBase), .line(Point(index.x, bottom)), .close])
        self.skin = skin
        self.nails = nails
        self.creases = creases
        self.numbers = numbers
        label = Point(centre, min(h + rest - 8, knuckleY + fw * 1.1))
    }

    /// The finger numbers' font size for a white-key width (the app and the preview use the same).
    public static func numberSize(whiteWidth w: Double) -> Double { min(18, max(10, w * 0.56)) }
    /// A number's disc, as a multiple of its font size.
    public static let discScale = 1.15

    struct Finger {
        var outline: Shape
        var nail: Shape
        var creases: [Shape]
        /// The point on the finger's middle line `t` of the way from the tip to the base.
        var at: (Double) -> Point
        /// The `t` whose point is at height `y`.
        var t: (Double) -> Double
    }

    /// A finger from `base` to `tip` (the very end of the fingertip): straight-ish sides that swell a little at the
    /// middle joint, a round end, a nail just behind the end, and creases at the two joints.
    static func finger(from base: Point, to tip: Point, baseWidth: Double, tipWidth: Double, capped: Bool = true) -> Finger {
        let u = (tip - base).unit, n = u.normal
        let r = tipWidth / 2
        let capCentre = capped ? tip - u * r : tip
        let length = (capCentre - base).length
        let mid = base + u * (length * 0.5)
        let swell = (baseWidth + tipWidth) / 4 * 1.06
        // Quarter-circle handles for a round end.
        let k = 0.5523 * r
        var outline: Shape = [.move(base + n * (baseWidth / 2))]
        outline.append(.quad(capCentre + n * r, control: mid + n * swell))
        if capped {
            outline.append(.cubic(tip, control1: capCentre + n * r + u * k, control2: tip + n * k))
            outline.append(.cubic(capCentre - n * r, control1: tip - n * k, control2: capCentre - n * r + u * k))
        } else {
            outline.append(.line(capCentre - n * r))
        }
        outline.append(.quad(base - n * (baseWidth / 2), control: mid - n * swell))
        outline.append(.close)
        // The nail: a rounded oblong on the end of the finger.
        let nailCentre = tip - u * (r * 0.95)
        let nw = r * 0.62, nl = r * 0.72
        let a = nailCentre + u * nl, b = nailCentre - u * nl
        let nail: Shape = [.move(b + n * nw),
                           .quad(a + n * (nw * 0.9), control: nailCentre + n * (nw * 1.15)),
                           .quad(a - n * (nw * 0.9), control: a + u * (nl * 0.45)),
                           .quad(b - n * nw, control: nailCentre - n * (nw * 1.15)),
                           .quad(b + n * nw, control: b - u * (nl * 0.2)),
                           .close]
        let total = (tip - base).length
        let at: (Double) -> Point = { t in tip - u * (total * t) }
        func crease(_ t: Double) -> Shape {
            let c = at(t)
            let half = (tipWidth + (baseWidth - tipWidth) * t) * 0.28
            return [.move(c + n * half), .quad(c - n * half, control: c + u * (half * 0.35))]
        }
        let rise = base.y - tip.y
        let t: (Double) -> Double = { y in abs(rise) > 0.001 ? (y - tip.y) / rise : 0.5 }
        return Finger(outline: outline, nail: nail, creases: capped ? [crease(0.27), crease(0.68)] : [], at: at, t: t)
    }
}
