import Foundation
import MusicModel

/// The drawing of a suggested hand over the keyboard (Hand guide, Drawn hands), as plain shapes, so it can be tested
/// and previewed without the app. The app turns each shape into a path; `pianotool hand-svg` draws the same shapes.
///
/// The hand is seen from above, as a player sees their own hand, and follows the anatomy of a hand at the keys:
/// - Fingers 2 to 5 come out of the palm at the knuckles, which sit in a gentle arch (middle highest) just in front of
///   the keys. Each finger is curved, so from above it looks shorter than when flat: three segments with creases at
///   the two joints and a nail at the tip, on the key the music's finger number gives. The middle finger reaches
///   furthest in; the little finger is shortest.
/// - The thumb does not grow from the knuckle line. It starts low, at the wrist, inside the ball of the thumb, comes out
///   of the palm about halfway down, and angles out to its key, bending once at its joint. It plays nearer the front
///   of the keys than the fingers, so its tip is lower. It is drawn as its own layer under the palm and fingers, so
///   when it passes under the hand (a scale) it shows going under, and a finger crossing over it shows on top.
/// - The palm is wider than the wrist, with the web of skin between thumb and index finger, and fades out toward the
///   player in the strip below the keys.
/// Advice from the music only: the app cannot see the hands.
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
    /// The thumb, in two parts (to its joint, and from the joint to the tip). Drawn first, as one shape (outline of
    /// both, then fill of both), so the palm and fingers lie over its base.
    public var thumb: [Shape]
    /// The palm and fingers 2 to 5. Overlapping shapes, drawn as one over the thumb: the outline of all, then the fill
    /// of all on top, so the joins inside do not show.
    public var skin: [Shape]
    /// True when the thumb's key is on the fingers' side of the index finger's (the thumb passing under the hand).
    public var thumbUnder: Bool
    /// One nail per finger, thumb first.
    public var nails: [Shape]
    /// Faint lines across the fingers at the joints, over the knuckles, and where the thumb leaves the palm.
    public var creases: [Shape]
    /// Where each finger's number is drawn, thumb first: on the finger, over the key it plays.
    public var numbers: [Point]
    /// Where the "R" or "L" goes, on the back of the hand.
    public var label: Point
    public var fingerWidth: Double
    /// The tip of each finger, thumb first.
    public var tips: [Point]
    /// The knuckle of each finger, thumb first (the thumb's is where it leaves the palm, low on the thumb side).
    public var knuckles: [Point]

    /// Fingertip depth on a white key, as a share of the key's length from its back end, thumb first: the thumb plays
    /// nearest the front edge, the middle finger reaches furthest in.
    static let whiteTip: [Double] = [0.84, 0.66, 0.62, 0.65, 0.72]
    /// The same on a black key (black keys are 62% of the white key's length).
    static let blackTip: [Double] = [0.56, 0.50, 0.46, 0.49, 0.54]
    /// Finger widths at the knuckle and at the tip, as a share of `fingerWidth`, thumb first.
    static let widths: [(base: Double, tip: Double)] = [(1.25, 0.98), (1.0, 0.86), (1.04, 0.9), (0.97, 0.84), (0.84, 0.74)]

    /// - Parameters:
    ///   - positions: each finger's place on the keyboard in white keys (thumb first), as `HandShape.positions`.
    ///   - lowestWhite: the white-key position of the keyboard's left edge.
    ///   - whiteWidth: one white key's width in points.
    ///   - keyHeight: the white keys' length in points; black keys are 62% of it.
    ///   - rest: the strip below the keys where the palm shows.
    public init(hand: Hand, positions: [Double], lowestWhite: Double, whiteWidth w: Double, keyHeight h: Double, rest: Double) {
        self.hand = hand
        let fw = min(max(w * 0.5, 8), 22)
        fingerWidth = fw
        let xs = positions.prefix(5).map { ($0 - lowestWhite) * w }
        let onBlack = positions.prefix(5).map { abs($0 - $0.rounded()) < 0.01 }
        tips = (0..<5).map { Point(xs[$0], h * (onBlack[$0] ? Self.blackTip[$0] : Self.whiteTip[$0])) }
        // The thumb side is the low side for the right hand.
        let d: Double = hand == .right ? 1 : -1
        // Knuckles: a hand's width apart, leaning a third of the way toward the keys the fingertips are on, just in front
        // of the keys in a gentle arch (middle highest). When fingers play black keys the hand moves in a little.
        let blackShare = Double((1...4).filter { onBlack[$0] }.count) / 4
        let knuckleY = h + rest * 0.3 - h * 0.06 * blackShare
        let rise: [Double] = [0, -0.4, -0.6, -0.45, -0.05]
        let spacing = w * 0.86
        let centre = (xs[1] + xs[2] + xs[3] + xs[4]) / 4
        var knuckles: [Point] = [Point(0, 0)]
        for i in 1...4 {
            let natural = d * spacing * (Double(i) - 2.5)
            knuckles.append(Point(centre + natural + 0.35 * ((xs[i] - centre) - natural), knuckleY + rise[i] * fw))
        }
        var skin: [Shape] = []
        var nails: [Shape] = []
        var creases: [Shape] = []
        var numbers: [Point] = Array(repeating: Point(0, 0), count: 5)
        // Numbers sit on the keys at the front edge, where the key's "press this" dot is, below the nail: the fingertip
        // stays in sight and the number is read on the key the finger plays.
        let numberY = h - Self.numberSize(whiteWidth: w) * Self.discScale / 2 - 1
        let index = knuckles[1], little = knuckles[4]
        let bottom = h + rest + fw * 3
        // The thumb: where it leaves the palm (its middle joint, about halfway down the palm on the thumb side), then
        // one bend at its joint, to the tip. Passing under the hand, it leaves the palm under the index finger instead.
        let thumbUnder = d * (tips[0].x - tips[1].x) > -fw * 0.2
        self.thumbUnder = thumbUnder
        // It leaves the palm low on the thumb side, under the index finger, so it lies at a slant toward its key.
        let thumbRoot = thumbUnder
            ? Point(index.x + d * fw * 0.3, knuckleY + fw * 1.1)
            : Point(index.x - d * fw * 0.2, knuckleY + max(rest * 0.62, fw * 1.4))
        let thumbTip = tips[0]
        let along = (thumbTip - thumbRoot).unit
        var away = along.normal
        if away.x * d > 0 { away = away * -1 }
        let thumbJoint = thumbRoot + (thumbTip - thumbRoot) * 0.52 + away * (fw * 0.14)
        let proximal = Self.finger(from: thumbRoot - along * (fw * 0.6), to: thumbJoint + (thumbJoint - thumbRoot).unit * (fw * 0.15),
                                   baseWidth: fw * Self.widths[0].base, tipWidth: fw * 0.98, capped: false)
        let distal = Self.finger(from: thumbJoint - (thumbJoint - thumbRoot).unit * (fw * 0.2), to: thumbTip,
                                 baseWidth: fw * 1.1, tipWidth: fw * Self.widths[0].tip, nailWidth: 0.5)
        thumb = [proximal.outline, distal.outline]
        nails.append(distal.nail)
        creases.append(Self.crease(at: thumbJoint, across: (thumbTip - thumbJoint).unit.normal, half: fw * 0.36,
                                   bulge: (thumbTip - thumbJoint).unit * (fw * 0.1)))
        numbers[0] = distal.at(min(max(distal.t(numberY), 0.3), 0.62))

        // The palm: an arched top just behind the knuckles, the little-finger side running down with a slight bulge,
        // a wrist narrower than the palm, and on the thumb side the ball of the thumb, which covers the thumb's base,
        // and the web of skin from the thumb up to the index finger.
        // The top follows the webs between the fingers (a dip between each pair), so the fingers read as separate.
        // Under each finger the edge rises to the knuckle (hidden by the finger); between fingers it dips to the web.
        let top = Point(index.x - d * fw * 0.8, index.y + fw * 1.6)
        var palm: Shape = [.move(top), .line(Point(index.x, index.y + fw * 0.5))]
        for i in 1...3 {
            let a = knuckles[i], b = knuckles[i + 1]
            let web = Point((a.x + b.x) / 2, (a.y + b.y) / 2 + fw * 1.3)
            palm.append(.quad(web, control: Point(web.x - d * fw * 0.2, web.y - fw * 0.35)))
            palm.append(.quad(Point(b.x, b.y + fw * 0.5), control: Point(web.x + d * fw * 0.2, web.y - fw * 0.35)))
        }
        palm.append(.line(Point(little.x + d * fw * 0.5, little.y + fw * 0.9)))
        palm.append(.quad(Point(little.x + d * fw * 0.3, bottom), control: Point(little.x + d * fw * 0.75, (little.y + bottom) / 2)))
        // The wrist is narrower than the palm.
        let wristThumbSide = Point(index.x + d * fw * 0.35, bottom)
        palm.append(.line(wristThumbSide))
        if thumbUnder {
            // The thumb is under the hand: the palm's thumb side is a plain edge with the ball of the thumb.
            palm.append(.quad(top, control: Point(index.x - d * fw * 1.1, (top.y + bottom) / 2)))
        } else {
            // Out to the ball of the thumb below the thumb, across the thumb's base (a soft crease), then the web of
            // skin, curving in, up to the index finger.
            let lower = away.y > 0 ? away : away * -1
            let outer = thumbRoot + lower * (fw * 0.62) + along * (fw * 0.2)
            let inner = thumbRoot - lower * (fw * 0.58) + along * (fw * 0.15)
            palm.append(.quad(outer, control: Point(outer.x - d * fw * 0.2, (outer.y + bottom) / 2 + fw * 0.2)))
            palm.append(.quad(inner, control: thumbRoot - along * (fw * 0.3)))
            palm.append(.quad(top, control: Point(inner.x + d * fw * 0.45, inner.y - fw * 0.05)))
        }
        palm.append(.close)
        skin.append(palm)

        // Fingers 2 to 5: from inside the palm to a rounded tip, slightly fuller at the middle joint.
        for i in 1...4 {
            let base = knuckles[i] + Point(0, fw * 1.25)
            let finger = Self.finger(from: base, to: tips[i], baseWidth: fw * Self.widths[i].base, tipWidth: fw * Self.widths[i].tip)
            skin.append(finger.outline)
            nails.append(finger.nail)
            creases.append(contentsOf: finger.creases)
            numbers[i] = finger.at(min(max(finger.t(numberY), 0.3), 0.62))
            // The knuckle: a small arc on the back of the hand over the finger's base.
            let k = knuckles[i]
            creases.append([.move(Point(k.x - fw * 0.26, k.y + fw * 0.12)), .quad(Point(k.x + fw * 0.26, k.y + fw * 0.12), control: Point(k.x, k.y - fw * 0.12))])
        }
        knuckles[0] = thumbRoot
        self.knuckles = knuckles
        self.skin = skin
        self.nails = nails
        self.creases = creases
        self.numbers = numbers
        label = Point(centre, min(h + rest - 8, knuckleY + max(fw * 1.3, rest * 0.5)))
    }

    /// The finger numbers' font size for a white-key width (the app and the preview use the same).
    public static func numberSize(whiteWidth w: Double) -> Double { min(18, max(10, w * 0.56)) }
    /// The strip below the keys where the palm shows, in points: shorter on a short screen (an iPad held sideways).
    public static func restHeight(compact: Bool) -> Double { compact ? 36 : 46 }
    /// Where the palm starts to fade toward the player, as a share of the strip below the keys.
    public static let fadeFrom = 0.45

    /// A number's disc, as a multiple of its font size.
    public static let discScale = 1.15

    /// A short curved line across a finger at a joint.
    static func crease(at c: Point, across n: Point, half: Double, bulge: Point) -> Shape {
        [.move(c + n * half), .quad(c - n * half, control: c + bulge)]
    }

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
    static func finger(from base: Point, to tip: Point, baseWidth: Double, tipWidth: Double, capped: Bool = true,
                       nailWidth: Double = 0.62) -> Finger {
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
        let nw = r * nailWidth, nl = r * 0.72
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
