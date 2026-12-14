import Foundation
import MusicModel

/// The drawing of a suggested hand over the keyboard (Hand guide, Drawn hands), as plain shapes, so it can be tested
/// and previewed without the app. The app turns each shape into a path; `pianotool hand-svg` draws the same shapes.
///
/// The hand is built from measured adult hands (`Anatomy`; sources in docs/FINGERING.md, "The drawn hands") and posed
/// only in ways a real hand can be, then seen from the bench: the keyboard is drawn shorter than it is wide, as the
/// player sees it at a slant, and the hand is shortened the same way (`slant`), so a hand that fits the keys in life
/// fits the drawn keys too. Widths and distances across the keyboard are true to scale.
/// - Every finger has a fixed length. It reaches its key by curling (it looks shorter from above) or straightening,
///   never by growing. The fingers fan out no further than a hand can spread them, and never cross.
/// - The knuckles are a fixed distance apart, in a gentle arch (middle furthest forward, little finger furthest back).
///   To reach the keys the whole hand moves, turns a little, or spreads slightly (`Body.solve`), as a real hand does.
/// - The thumb is built like a thumb: its long bone (inside the ball of the thumb) starts at the wrist and swings out
///   from the palm; past its knuckle it has only two segments, shorter than a finger and thicker, and points forward
///   and a little in toward the fingers, playing on the side of its tip, nearer the front of the keys than the
///   fingers. It is one shape with the hand, except when it passes under the hand (a scale): then it is drawn first,
///   so it shows going under (`layers`).
/// - The palm is widest at the knuckles, with the ball of the thumb on one side, the web of skin from the thumb to the
///   index finger, and a narrower wrist; it fades out toward the player in the strip below the keys.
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
        func dot(_ b: Point) -> Double { x * b.x + y * b.y }
        func cross(_ b: Point) -> Double { x * b.y - y * b.x }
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
    /// The shapes in the order they are drawn, each group as one: the outline of every shape in it, then every shape
    /// filled on top, so only the group's outer edge shows. The thumb is one with the hand, unless it passes under the
    /// hand: then it is drawn first, on its own, so the palm's edge shows over it.
    public var layers: [[Shape]] { thumbUnder ? [thumb, skin] : [thumb + skin] }
    /// One nail per finger, thumb first.
    public var nails: [Shape]
    /// Faint lines across the fingers at the joints, over the knuckles, and where the thumb leaves the palm.
    public var creases: [Shape]
    /// Where each finger's number is drawn, thumb first: on the finger, over the key it plays.
    public var numbers: [Point]
    /// Where the "R" or "L" goes, on the back of the hand.
    public var label: Point
    /// The index finger's width where it leaves the palm, in points.
    public var fingerWidth: Double
    /// The tip of each finger, thumb first.
    public var tips: [Point]
    /// The knuckle of each finger, thumb first (the thumb's is its knuckle at the edge of the palm, low on the thumb
    /// side, where its two segments start).
    public var knuckles: [Point]
    /// The thumb's joint, where it bends (`thumb(from:joint:tip:widths:outward:)`).
    var thumbJoint: Point
    /// What a real hand could not do in this pose, if anything (a finger longer than it is, spread past a hand's
    /// reach, fingers crossing). The tests check it is empty for every pose the songs' finger numbers give.
    var strain: [String]

    /// Fingertip depth on a white key, as a share of the key's length from its back end, thumb first: the thumb plays
    /// nearest the front edge, the middle finger reaches furthest in. This is for a hand that also plays a black key:
    /// the whole hand moves in toward the fallboard, so its white-key fingers play between the black keys.
    static let whiteTip: [Double] = [0.8, 0.58, 0.55, 0.58, 0.64]
    /// The same for a hand that plays only white keys: it stays out on the wide part of the keys, in front of the
    /// black keys (which end at 0.62), about 15 mm nearer the player than `whiteTip`.
    static let whiteTipInFront: [Double] = [0.8, 0.68, 0.65, 0.68, 0.74]
    /// The same on a black key (black keys are 62% of the white key's length).
    static let blackTip: [Double] = [0.5, 0.44, 0.41, 0.43, 0.48]
    /// Where along its key the thumb can play (shares of the key's length from the back): it lies on its side and
    /// reaches as far as it does, usually nearer the front than the fingers.
    static let whiteThumb = 0.63...0.9, blackThumb = 0.25...0.56

    /// A measured adult hand, in millimetres, thumb first where a list has five entries. Sources and how each number
    /// was chosen: docs/FINGERING.md, "The drawn hands".
    enum Anatomy {
        /// A white key's width.
        static let keyMM = 23.5
        /// The drawn hand's size against the measured hand (between the women's and men's averages).
        static let size = 0.95
        /// From each digit's knuckle (the joint where it leaves the hand) to the end of the tip, straight: digit
        /// lengths from the crease, 49.5, 63.9, 70.7, 65.5 and 53.3 mm, plus the knuckle behind the crease (16 mm for
        /// the fingers, 10 for the thumb). The thumb is about three quarters of the index finger.
        static let length: [Double] = [59, 80, 87, 81, 69]
        /// Widths where the digit leaves the hand, at its first joint, and at the tip, as seen from above. The thumb is
        /// about a quarter thicker round than the index finger, but it plays lying on its side, so from above it shows
        /// its depth, not its full width: a little wider than the index finger, widest where it joins the ball of the
        /// thumb.
        static let width: [(base: Double, joint: Double, tip: Double)] =
            [(22, 19.5, 18), (19, 16.5, 15), (19.5, 17, 15.5), (18.5, 16, 14.5), (16.5, 14, 13)]
        /// The finger joints along each finger, as a share of its straight length from the knuckle: the long segment
        /// first, then two short ones (about 2.6 : 1.3 : 1).
        static let joints: [(first: Double, second: Double)] = [(0.55, 0.55), (0.52, 0.79), (0.52, 0.80), (0.52, 0.80), (0.50, 0.78)]
        /// Centre to centre of neighbouring knuckles (a hand about 82 mm across).
        static let knuckleSpacing = 20.5
        /// How far forward each knuckle sits from the index knuckle: the middle furthest, the little finger well back.
        static let arch: [Double] = [0, 0, 4, 2, -9]
        /// The thumb's long bone: where it starts (at the wrist, out from the index finger's line and behind its
        /// knuckle, seen from above: the palm slopes down from the knuckles to the wrist) and its length to the
        /// thumb's knuckle.
        static let thumbBaseOut = 12.0, thumbBaseBack = 58.0, thumbBone = 46.0
        /// The palm's length from the knuckles to the wrist, and the wrist's edges against the index and little knuckles.
        static let palm = 98.0, wristThumbSide = 4.0, wristLittleSide = 2.0
    }

    /// What a hand can do, in degrees and as shares of a digit's length. Sources: docs/FINGERING.md, "The drawn hands".
    enum Limits {
        /// How far each finger can swing sideways from the hand's line at its knuckle: about 20 to 30 degrees, the
        /// index and little fingers furthest.
        static let swing: [Double] = [0, 28, 22, 24, 34]
        /// How far apart neighbours can spread (index-middle, middle-ring, ring-little), and how far they may lean
        /// together (curled fingers point toward each other a little) before they would cross. Measured active
        /// spreads are about 20 to 30 degrees a pair; these are a little wider, so the positions pianists hold in
        /// ordinary playing (a third between neighbouring fingers, a sixth from index to little finger) are in reach.
        static let spread: [Double] = [28, 26, 34], together = -18.0
        /// A finger's length seen from above: well curled (under half) to straight (playing flat).
        static let reach = 0.4...1.0
        /// The thumb from its knuckle: it bends at both joints, but plays nearly straight.
        static let thumbReach = 0.72...1.0, thumbReachUnder = 0.55...0.95
        /// The thumb's long bone swings out from the palm (in line with the hand is 0 degrees); tucked under the palm
        /// (a scale) it comes across under the hand instead.
        static let thumbBoneAngle = 12.0...62.0, thumbBoneAngleUnder = -20.0...35.0
        /// The thumb past its knuckle, against its long bone: it can bend in toward the fingers, hardly out.
        static let thumbBend = -55.0...12.0, thumbBendUnder = -100.0...0.0
        /// The whole hand: how far it turns from square to the keys, and how much the knuckles spread or squeeze.
        static let turn = 16.0, knuckleSpread = 0.92...1.15
    }

    /// How much shorter than life the hand is drawn from front to back: the slant at which the player sees the
    /// keyboard (a white key is 6.4 times as long as it is wide, drawn about 3.5 times), the hand drawn 1.4 times
    /// longer than that so the fingers keep a natural length. Across the keyboard the hand is true to scale.
    static func slant(whiteWidth w: Double, keyHeight h: Double) -> Double {
        return min(max(1.4 * h / w / (150 / Anatomy.keyMM), 0.55), 0.95)
    }

    /// - Parameters:
    ///   - positions: each finger's place on the keyboard in white keys (thumb first), as `HandShape.positions`.
    ///   - lowestWhite: the white-key position of the keyboard's left edge.
    ///   - whiteWidth: one white key's width in points.
    ///   - keyHeight: the white keys' length in points; black keys are 62% of it.
    ///   - rest: the strip below the keys where the palm shows.
    ///   - resting: the fingers (1 to 5) that play nothing here. They rest at the white keys' depth wherever their place
    ///     falls, also over a black key's place: evenly spread between the playing fingers (`HandShape`), one can land
    ///     there without playing it. They do not decide where the hand goes, and the hand never strains for them: it
    ///     is placed by the fingers that play, and a resting finger it cannot hold at its place comfortably relaxes
    ///     as near to it as the hand allows (`Body`).
    ///   - room: the line between this hand and the other one, on the white-key scale, when the other hand is near
    ///     (`HandShape.room`): the hand is posed to keep its thumb, the ball of the thumb and the palm on its own side of
    ///     it, turning a little and tucking the thumb in, as real hands side by side do, so the two pictures never lie
    ///     on top of each other.
    public init(hand: Hand, positions: [Double], lowestWhite: Double, whiteWidth w: Double, keyHeight h: Double, rest: Double,
                resting: Set<Int> = [], room: Double? = nil) {
        self.hand = hand
        // Away from the thumb is +x for the right hand.
        let d: Double = hand == .right ? 1 : -1
        let mm = w / Anatomy.keyMM * Anatomy.size
        let c = Self.slant(whiteWidth: w, keyHeight: h)
        // Real space: x as drawn, y stretched back to the keys' true length (0 at the white keys' front edge).
        func screen(_ p: Point) -> Point { Point(p.x, h + p.y * c) }
        func real(_ p: Point) -> Point { Point(p.x, (p.y - h) / c) }
        // The line between the hands on screen, when the other hand is near (`room`). Every point of every shape is held
        // to this hand's side of it, control points included, so the curves stay on that side too: where the pose alone
        // leaves the edge of a palm or thumb over the line, the two hands meet along it, as hands side by side touch.
        let wall = room.map { ($0 - lowestWhite) * w + d * Self.roomGap }
        func kept(_ p: Point) -> Point {
            guard let wall, d * (wall - p.x) > 0 else { return p }
            return Point(wall, p.y)
        }
        func drawn(_ s: Shape) -> Shape {
            s.map {
                switch $0 {
                case .move(let p): return .move(kept(screen(p)))
                case .line(let p): return .line(kept(screen(p)))
                case .quad(let p, let k): return .quad(kept(screen(p)), control: kept(screen(k)))
                case .cubic(let p, let a, let b): return .cubic(kept(screen(p)), control1: kept(screen(a)), control2: kept(screen(b)))
                case .close: return .close
                }
            }
        }

        let xs = positions.prefix(5).map { ($0 - lowestWhite) * w }
        let onBlack = positions.prefix(5).map { abs($0 - $0.rounded()) < 0.01 }
            .enumerated().map { $0.element && !resting.contains($0.offset + 1) }
        let widths = Anatomy.width.map { (base: $0.base * mm, joint: $0.joint * mm, tip: $0.tip * mm) }
        fingerWidth = widths[1].base
        let thumbUnder = d * (xs[0] - xs[1]) > -widths[1].base * 0.2
        self.thumbUnder = thumbUnder
        // A hand that plays a black key moves in toward the fallboard; one that plays only white keys stays in front of
        // the black keys. Fingers that play nothing do not count.
        let white = onBlack.contains(true) ? Self.whiteTip : Self.whiteTipInFront
        var screenTips = (0..<5).map { Point(xs[$0], h * (onBlack[$0] ? Self.blackTip[$0] : white[$0])) }
        // The thumb's tip goes wherever along its key the thumb reaches, within the part of the key it plays.
        var thumbDepth = onBlack[0] ? Self.blackThumb : Self.whiteThumb
        // A thumb that plays nothing, tucked under the hand because the other hand is beside it (`HandShape.tuck`),
        // curls in under the palm, in front of the keys, out of the other hand's way.
        if room != nil, thumbUnder, resting.contains(1) { thumbDepth = 0.95...(1 + rest / h * 0.6) }
        let thumbRange = real(Point(0, h * thumbDepth.lowerBound)).y...real(Point(0, h * thumbDepth.upperBound)).y
        // The line between the hands, less a small gap, and how far down the picture shows (real space).
        let edge = wall
        let bottom = real(Point(0, h + rest)).y
        var body = Body(d: d, mm: mm, tips: screenTips.map(real), thumbUnder: thumbUnder, thumbDepth: thumbRange,
                        rests: (1...5).map { resting.contains($0) }, edge: edge, bottom: bottom)
        var pose = body.solve()
        var fit = body.fit(pose)
        if !fit.strain.isEmpty, !resting.isEmpty {
            // The playing fingers alone ask more than a hand can do held still (Clair de Lune's left hand has fingers 2
            // and 5 a semitone apart). Then the idle fingers' places, which spread the hand evenly, steer it as well,
            // unless that strains it more: else the hand turns to the playing fingers and squeezes the idle ones between.
            let spread = Body(d: d, mm: mm, tips: body.tips, thumbUnder: thumbUnder, thumbDepth: thumbRange, edge: edge, bottom: bottom)
            let spreadPose = spread.solve()
            let spreadFit = spread.fit(spreadPose)
            if spreadFit.strain.count <= fit.strain.count { (body, pose, fit) = (spread, spreadPose, spreadFit) }
        }
        strain = fit.strain
        let frame = body.frame(pose)
        // The thumb's tip, and those of fingers that play nothing, go where the hand puts them (`Body.fit`).
        var realTips = fit.tips
        realTips[0] = fit.thumbTip
        for i in 0..<5 where i == 0 || body.rests[i] { screenTips[i] = screen(realTips[i]) }
        tips = screenTips

        var skin: [Shape] = []
        var nails: [Shape] = []
        var creases: [Shape] = []
        var numbers: [Point] = Array(repeating: Point(0, 0), count: 5)
        // Numbers sit on the keys at the front edge, where the key's "press this" dot is, below the nail: the fingertip
        // stays in sight and the number is read on the key the finger plays.
        let numberY = h - Self.numberSize(whiteWidth: w) * Self.discScale / 2 - 1
        func number(_ finger: Finger, at y: Double = numberY) -> Point {
            let a = screen(finger.tip), b = screen(finger.base)
            let rise = b.y - a.y
            var t = min(max(abs(rise) > 0.001 ? (y - a.y) / rise : 0.5, 0.3), 0.62)
            // A slanting finger: nearer the tip, so the number stays over the key it plays.
            let sideways = abs(b.x - a.x)
            if sideways * t > w * 0.3 { t = max(w * 0.3 / sideways, 0.15) }
            return a + (b - a) * t
        }

        // The thumb: its knuckle at the end of its long bone, one joint, a broad tip played on its side.
        let thumbKnuckle = fit.thumbKnuckle
        let thumbTip = realTips[0]
        let along = (thumbTip - thumbKnuckle).unit
        // Toward the thumb's outer edge (away from the fingers), across the thumb.
        var outer = along.normal
        if outer.dot(frame.outward) < 0 { outer = outer * -1 }
        let thumbLength = (thumbTip - thumbKnuckle).length
        // A thumb bends at its joint: the first segment leaves the side of the palm angled out, away from the fingers,
        // and the tip turns back in toward them and the key. So the joint sits well out from the straight line from the
        // knuckle to the tip, and the bend shows (less under the hand, where the thumb reaches straight in).
        let thumbJoint = thumbKnuckle + along * (thumbLength * Anatomy.joints[0].first) + outer * (widths[0].joint * (thumbUnder ? 0.12 : 0.3))
        let firstDir = (thumbJoint - thumbKnuckle).unit
        self.thumbJoint = screen(thumbJoint)
        // One outline from the knuckle (under the hand, hidden by the ball of the thumb, so it starts there), bent at
        // the joint, to a broad round tip (`Self.thumb`).
        let thumbShape = Self.thumb(from: thumbKnuckle - firstDir * (widths[0].base * (thumbUnder ? 0 : 0.45)), joint: thumbJoint,
                                    tip: thumbTip, widths: (widths[0].base, widths[0].joint, widths[0].tip * 1.08), outward: outer)
        let distal = Finger(outline: thumbShape.outline, nail: thumbShape.nail, creases: [], base: thumbJoint, tip: thumbTip)
        thumb = [drawn(thumbShape.outline)]
        nails.append(drawn(distal.nail))
        creases.append(drawn(thumbShape.crease))
        // The thumb plays near the front of its key, so its number goes a little lower than the others' when it must
        // (still on the key), to leave the tip and its nail in sight.
        let disc = Self.numberSize(whiteWidth: w) * Self.discScale / 2
        numbers[0] = number(distal, at: min(h - 2, max(numberY, screenTips[0].y + disc + 4)))

        // The palm. Across the top it follows the knuckles, dipping to the web of skin between each pair, so the
        // fingers read as separate; the little-finger side runs down with a slight bulge to a narrower wrist; on the
        // thumb side the ball of the thumb covers its long bone, then the web of skin runs up to the index finger.
        let k = fit.knuckles
        let index = k[1], little = k[4]
        let up = frame.forward, out = frame.outward
        let top = index + out * (widths[1].base * 0.62) - up * (widths[1].base * 0.35)
        var palm: Shape = [.move(top), .line(index - up * (widths[1].base * 0.1) + out * (widths[1].base * 0.3))]
        for i in 1...3 {
            let a = k[i], b = k[i + 1]
            let web = (a + b) * 0.5 - up * (mm * 9)
            palm.append(.quad(web, control: web + up * (mm * 2.5) + out * (mm * 3)))
            palm.append(.quad(b - up * (widths[i + 1].base * 0.1), control: web + up * (mm * 2.5) - out * (mm * 3)))
        }
        let littleEdge = little - out * (widths[4].base * 0.62) - up * (mm * 4)
        palm.append(.line(littleEdge))
        let wristLittle = frame.point(u: body.knuckleU(4, pose) + mm * Anatomy.wristLittleSide, v: mm * Anatomy.palm)
        let wristThumb = frame.point(u: body.knuckleU(1, pose) - mm * Anatomy.wristThumbSide, v: mm * Anatomy.palm)
        palm.append(.quad(wristLittle, control: (littleEdge + wristLittle) * 0.5 - out * (mm * 7)))
        palm.append(.line(wristThumb))
        let thumbBase = fit.thumbBase
        if thumbUnder {
            // The thumb is under the hand: the thumb side is the ball of the thumb, a plain rounded edge over the
            // thumb's knuckle.
            let ball = thumbKnuckle + out * (widths[0].base * 0.7)
            palm.append(.quad(ball, control: (wristThumb + ball) * 0.5 + out * (mm * 6)))
            palm.append(.quad(top, control: (ball + top) * 0.5 + out * (mm * 4)))
        } else {
            // Up the ball of the thumb, which bulges out over the long bone, to the thumb's knuckle; across the base
            // of the thumb (a soft crease); then the web of skin, curving in, up to the index finger.
            let bone = thumbKnuckle - thumbBase
            let boneOut = bone.unit.normal.dot(out) > 0 ? bone.unit.normal : bone.unit.normal * -1
            // Across the thumb's first segment, which leaves the palm angled out.
            var firstOut = firstDir.normal
            if firstOut.dot(frame.outward) < 0 { firstOut = firstOut * -1 }
            let outerEdge = thumbKnuckle + firstOut * (widths[0].base * 0.55) + firstDir * (widths[0].base * 0.25)
            let innerEdge = thumbKnuckle - firstOut * (widths[0].joint * 0.5) + firstDir * (thumbLength * 0.12)
            // The ball of the thumb (its mound) swells out well past the long bone just below the thumb's knuckle, then
            // narrows to the wrist: the thumb comes off the side of the palm, not in line with the fingers.
            palm.append(.quad(outerEdge, control: thumbKnuckle - bone * 0.35 + boneOut * (mm * 16)))
            palm.append(.quad(innerEdge, control: thumbKnuckle + firstDir * (widths[0].base * 0.4)))
            // The web sags toward the wrist, more the further the thumb is spread.
            let span = (top - innerEdge).length
            palm.append(.quad(top, control: innerEdge + (top - innerEdge) * 0.5 - up * (span * 0.12) - out * (span * 0.06)))
            creases.append(drawn(Self.crease(at: thumbKnuckle + firstDir * (widths[0].base * 0.3), across: firstOut, half: widths[0].base * 0.3,
                                             bulge: firstDir * (widths[0].base * 0.1))))
        }
        palm.append(.close)
        skin.append(drawn(palm))

        // Fingers 2 to 5: from inside the palm to a rounded tip, swelling a little at the first joint.
        for i in 1...4 {
            let reach = (realTips[i] - k[i]).length / (Anatomy.length[i] * mm)
            // A curled finger's two short segments point down toward the key, so they look shorter from above.
            let curl = min(max((reach - Limits.reach.lowerBound) / (Limits.reach.upperBound - Limits.reach.lowerBound), 0), 1)
            let j = Anatomy.joints[i]
            let joints = (first: j.first + (1 - curl) * (0.70 - j.first), second: j.second + (1 - curl) * (0.92 - j.second))
            let base = k[i] - up * (widths[i].base * 0.55)
            let finger = Self.finger(from: base, to: realTips[i], widths: (widths[i].base, widths[i].joint, widths[i].tip), joints: joints)
            skin.append(drawn(finger.outline))
            nails.append(drawn(finger.nail))
            creases.append(contentsOf: finger.creases.map(drawn))
            numbers[i] = number(finger)
            // The knuckle: a small arc on the back of the hand over the finger's base.
            creases.append(drawn([.move(k[i] + out * (widths[i].base * 0.3) - up * mm),
                                  .quad(k[i] - out * (widths[i].base * 0.3) - up * mm, control: k[i] + up * (mm * 3))]))
        }
        self.knuckles = [screen(thumbKnuckle)] + (1...4).map { screen(k[$0]) }
        self.skin = skin
        self.nails = nails
        self.creases = creases
        self.numbers = numbers
        let back = screen((k[2] + k[3]) * 0.5 - up * (mm * 30))
        label = Point(back.x, min(h + rest - 8, back.y))
    }

    /// The finger numbers' font size for a white-key width (the app and the preview use the same).
    public static func numberSize(whiteWidth w: Double) -> Double { min(18, max(10, w * 0.56)) }
    /// The strip below the keys where the palm shows, in points: shorter on a short screen (an iPad held sideways).
    public static func restHeight(compact: Bool) -> Double { compact ? 36 : 46 }
    /// Where the palm starts to fade toward the player, as a share of the strip below the keys.
    public static let fadeFrom = 0.45

    /// The space left between a hand and the line between the hands (`room`), in points.
    static let roomGap = 1.5

    /// A number's disc, as a multiple of its font size.
    public static let discScale = 1.15

    /// A short curved line across a finger at a joint.
    static func crease(at c: Point, across n: Point, half: Double, bulge: Point) -> Shape {
        [.move(c + n * half), .quad(c - n * half, control: c + bulge)]
    }

    /// A smooth curve through `points` (Catmull-Rom, as cubic curves), starting from the first, which the shape is
    /// already at.
    static func through(_ points: [Point]) -> Shape {
        guard points.count > 1 else { return [] }
        var out: Shape = []
        for i in 0..<(points.count - 1) {
            let p0 = points[max(i - 1, 0)], p1 = points[i], p2 = points[i + 1], p3 = points[min(i + 2, points.count - 1)]
            out.append(.cubic(p2, control1: p1 + (p2 - p0) * (1.0 / 6), control2: p2 - (p3 - p1) * (1.0 / 6)))
        }
        return out
    }

    /// The thumb seen from above, as one outline: its first segment from `base` to the joint, the second, bent back in
    /// toward the fingers, to a round tip. The outside of the bend swells a little over the joint, the inside dips at
    /// its crease, and the tip is broad (`widths.tip`). It plays on its side, so its nail shows edge on, narrow, along
    /// the outer side (`outward`).
    static func thumb(from base: Point, joint: Point, tip: Point, widths: (base: Double, joint: Double, tip: Double),
                      outward: Point) -> (outline: Shape, nail: Shape, crease: Shape) {
        let d1 = (joint - base).unit, d2 = (tip - joint).unit
        func outside(_ d: Point) -> Point { d.normal.dot(outward) >= 0 ? d.normal : d.normal * -1 }
        let n1 = outside(d1), n2 = outside(d2), nj = (n1 + n2).unit
        let r = widths.tip / 2
        let cap = tip - d2 * r
        let m1 = (base + joint) * 0.5, m2 = joint + (cap - joint) * 0.5
        let outer = [base + n1 * (widths.base / 2), m1 + n1 * (widths.base * 0.47), joint + nj * (widths.joint * 0.54),
                     m2 + n2 * (widths.joint * 0.47), cap + n2 * r]
        let inner = [cap - n2 * r, m2 - n2 * (widths.joint * 0.47), joint - nj * (widths.joint * 0.42),
                     m1 - n1 * (widths.base * 0.47), base - n1 * (widths.base / 2)]
        let k = 0.5523 * r
        var outline: Shape = [.move(outer[0])] + through(outer)
        outline.append(.cubic(tip, control1: cap + n2 * r + d2 * k, control2: tip + n2 * k))
        outline.append(.cubic(cap - n2 * r, control1: tip - n2 * k, control2: cap - n2 * r + d2 * k))
        outline += through(inner)
        outline.append(.close)
        let nailCentre = tip - d2 * (r * 0.95) + n2 * (r * 0.42)
        let nw = r * 0.36, nl = r * 0.85
        let a = nailCentre + d2 * nl, b = nailCentre - d2 * nl
        let nail: Shape = [.move(b + n2 * nw),
                           .quad(a + n2 * (nw * 0.9), control: nailCentre + n2 * (nw * 1.15)),
                           .quad(a - n2 * (nw * 0.9), control: a + d2 * (nl * 0.45)),
                           .quad(b - n2 * nw, control: nailCentre - n2 * (nw * 1.15)),
                           .quad(b + n2 * nw, control: b - d2 * (nl * 0.2)),
                           .close]
        let crease = Self.crease(at: joint - nj * (widths.joint * 0.08), across: nj, half: widths.joint * 0.34,
                                 bulge: d2 * (widths.joint * 0.12))
        return (outline, nail, crease)
    }

    struct Finger {
        var outline: Shape
        var nail: Shape
        var creases: [Shape]
        var base: Point
        var tip: Point
    }

    /// A digit from `base` to `tip` (the very end of the tip): sides that swell a little at the first joint, a round
    /// end, a nail just behind the end, and creases at the joints (`joints`, shares of the length from the base).
    /// The nail can sit toward one side (`nailSide`), as the thumb's does: it plays on its side.
    static func finger(from base: Point, to tip: Point, widths: (base: Double, joint: Double, tip: Double),
                       joints: (first: Double, second: Double)?, capped: Bool = true,
                       nail nailShape: (width: Double, length: Double, side: Double) = (0.6, 0.72, 0),
                       nailSide: Point? = nil) -> Finger {
        let u = (tip - base).unit, n = u.normal
        let r = widths.tip / 2
        let capCentre = capped ? tip - u * r : tip
        let length = (capCentre - base).length
        let jointAt = base + u * (length * (joints?.first ?? 0.5))
        let swell = widths.joint / 2 * 1.04
        // Quarter-circle handles for a round end.
        let k = 0.5523 * r
        var outline: Shape = [.move(base + n * (widths.base / 2))]
        outline.append(.quad(capCentre + n * r, control: jointAt + n * swell))
        if capped {
            outline.append(.cubic(tip, control1: capCentre + n * r + u * k, control2: tip + n * k))
            outline.append(.cubic(capCentre - n * r, control1: tip - n * k, control2: capCentre - n * r + u * k))
        } else {
            outline.append(.line(capCentre - n * r))
        }
        outline.append(.quad(base - n * (widths.base / 2), control: jointAt - n * swell))
        outline.append(.close)
        // The nail: a rounded oblong on the end of the digit, moved toward `nailSide` when given.
        let sideways = nailSide.map { $0.dot(n) >= 0 ? n : n * -1 } ?? n
        let nailCentre = tip - u * (r * 0.95) + sideways * (r * nailShape.side)
        let nw = r * nailShape.width, nl = r * nailShape.length
        let a = nailCentre + u * nl, b = nailCentre - u * nl
        let nail: Shape = [.move(b + n * nw),
                           .quad(a + n * (nw * 0.9), control: nailCentre + n * (nw * 1.15)),
                           .quad(a - n * (nw * 0.9), control: a + u * (nl * 0.45)),
                           .quad(b - n * nw, control: nailCentre - n * (nw * 1.15)),
                           .quad(b + n * nw, control: b - u * (nl * 0.2)),
                           .close]
        let total = (tip - base).length
        func crease(_ share: Double) -> Shape {
            let c = base + u * (total * share)
            let half = (widths.joint + (widths.tip - widths.joint) * max(share - 0.5, 0) * 2) * 0.28
            return [.move(c + n * half), .quad(c - n * half, control: c + u * (half * 0.35))]
        }
        let creases = joints.map { [crease($0.first), crease($0.second)] } ?? []
        return Finger(outline: outline, nail: nail, creases: creases, base: base, tip: tip)
    }
}

extension HandPicture {
    /// Where the hand is: the point between the index and little knuckles (real space), how far it is turned
    /// (radians, clockwise on screen), and how far the knuckles are spread (1 is their natural spacing).
    struct Pose: Equatable {
        var x: Double, y: Double, turn: Double, spread: Double
    }

    /// The hand's own directions in a pose: `point(u:v:)` goes `u` across the knuckles away from the thumb and `v`
    /// back toward the player.
    struct Frame {
        var origin: Point, forward: Point, outward: Point, across: Point
        func point(u: Double, v: Double) -> Point { origin + across * u - forward * v }
    }

    /// A hand of a given size reaching for given fingertips (real space), and what each pose costs it.
    struct Body {
        let d: Double, mm: Double, tips: [Point], thumbUnder: Bool, thumbDepth: ClosedRange<Double>
        /// Thumb first: true for a finger that plays nothing here. It draws the hand toward its place as a playing
        /// finger does, so the hand stays over its position, but it never strains the hand: no limit counts against
        /// it, and it is drawn pointing at its place at a length a finger can have (`restingTips`).
        let rests: [Bool]
        /// The line between the hands (x, real space) that the hand's thumb side keeps behind, if the other hand is near,
        /// and the lowest y the picture shows (`roomCost`).
        let edge: Double?, bottom: Double
        /// The neighbouring playing fingers among 2 to 5 (1 is the index finger, 4 the little finger), and how far
        /// apart they may fan: the spreads of the gaps between them added up, and the lean together of one gap, so
        /// the fingers between them can still lie in order.
        let pairs: [(a: Int, b: Int, together: Double, spread: Double)]

        init(d: Double, mm: Double, tips: [Point], thumbUnder: Bool, thumbDepth: ClosedRange<Double>,
             rests: [Bool] = [false, false, false, false, false], edge: Double? = nil, bottom: Double = .infinity) {
            self.d = d
            self.edge = edge
            self.bottom = bottom
            self.mm = mm
            self.tips = tips
            self.thumbUnder = thumbUnder
            self.thumbDepth = thumbDepth
            self.rests = rests
            let playing = (1...4).filter { !rests[$0] }
            pairs = zip(playing, playing.dropFirst()).map { a, b in
                (a, b, Limits.together, Limits.spread[(a - 1)..<(b - 1)].reduce(0, +))
            }
        }

        /// `p` turned by `degrees`, positive clockwise on screen (the sign `degrees(_:_:)` gives).
        static func turned(_ p: Point, degrees: Double) -> Point {
            let a = degrees * .pi / 180
            return Point(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a))
        }

        func frame(_ p: Pose) -> Frame {
            let cosT = cos(p.turn), sinT = sin(p.turn)
            func turned(_ q: Point) -> Point { Point(q.x * cosT - q.y * sinT, q.x * sinT + q.y * cosT) }
            return Frame(origin: Point(p.x, p.y), forward: turned(Point(0, -1)), outward: turned(Point(-d, 0)), across: turned(Point(d, 0)))
        }

        func knuckleU(_ i: Int, _ p: Pose) -> Double { (Double(i) - 2.5) * Anatomy.knuckleSpacing * mm * p.spread }

        struct Fit {
            var cost: Double
            var knuckles: [Point]
            var thumbBase: Point
            var thumbKnuckle: Point
            var thumbTip: Point
            /// Where each fingertip is drawn, thumb first: on its key for a finger that plays, where the hand puts it
            /// for one that rests. The thumb's is `thumbTip`.
            var tips: [Point]
            var strain: [String]
        }

        /// Degrees from `a` to `b`, positive clockwise on screen.
        func degrees(_ a: Point, _ b: Point) -> Double { atan2(a.cross(b), a.dot(b)) * 180 / .pi }

        /// A cost that grows with the distance outside `range`, steeply: past what a hand can do.
        /// The thumb's natural lean in toward the fingers, in degrees.
        static let thumbLean = 15.0

        static func excess(_ value: Double, _ range: ClosedRange<Double>) -> Double {
            value < range.lowerBound ? range.lowerBound - value : value > range.upperBound ? value - range.upperBound : 0
        }

        func fit(_ p: Pose, fine: Bool = true) -> Fit {
            let f = frame(p)
            var cost = 0.0
            var strain: [String] = []
            func limit(_ value: Double, _ range: ClosedRange<Double>, scale: Double, _ what: @autoclosure () -> String) {
                let e = Self.excess(value, range)
                if e > 0 {
                    cost += 400 * (e / scale) * (e / scale) + 40
                    if e > scale { strain.append(what()) }
                }
            }
            var knuckles = [Point(0, 0)]
            var swings = [0.0]
            for i in 1...4 {
                let k = f.point(u: knuckleU(i, p), v: -Anatomy.arch[i] * mm)
                knuckles.append(k)
                let v = tips[i] - k
                let reach = v.length / (Anatomy.length[i] * mm)
                cost += pow((reach - 0.74) / 0.12, 2)
                if !rests[i] { limit(reach, Limits.reach, scale: 0.05, "finger \(i + 1) would need to be \(Int(reach * 100))% of its length") }
                // Positive when the finger swings away from the thumb.
                let swing = degrees(f.forward, v) * d
                swings.append(swing)
                cost += 0.6 * pow(swing / Limits.swing[i], 2)
                if !rests[i] { limit(swing, -Limits.swing[i]...Limits.swing[i], scale: 4, "finger \(i + 1) swings \(Int(swing)) degrees") }
            }
            for pair in pairs {
                let gap = swings[pair.b] - swings[pair.a]
                limit(gap, pair.together...pair.spread, scale: 4, "fingers \(pair.a + 1) and \(pair.b + 1) spread \(Int(gap)) degrees")
            }
            // The thumb: its long bone from the wrist, at the angle that suits its tip best.
            let base = f.point(u: knuckleU(1, p) - Anatomy.thumbBaseOut * mm, v: Anatomy.thumbBaseBack * mm)
            let thumbLength = Anatomy.length[0] * mm
            var best: (cost: Double, knuckle: Point, tip: Point, strain: [String]) = (.infinity, base, tips[0], [])
            // A resting thumb: the place that strains it least, to draw it at.
            var easiest = best
            let angles = thumbUnder ? Limits.thumbBoneAngleUnder : Limits.thumbBoneAngle
            // The long bone's angle tried in even steps (finer for the final drawing than while searching); the tip
            // where the thumb nearly straight would put it, and a little either side, within the part of its key the
            // thumb plays.
            let angleSteps = fine ? 20 : 5
            let range = thumbDepth.upperBound - thumbDepth.lowerBound
            let offsets = fine ? [-0.25, -0.12, 0, 0.12, 0.25].map { $0 * range } : [-0.12 * range, 0, 0.12 * range]
            for step in 0...angleSteps {
                let angle = angles.lowerBound + Double(step) / Double(angleSteps) * (angles.upperBound - angles.lowerBound)
                let a = angle * .pi / 180
                let knuckle = base + (f.forward * cos(a) + f.outward * sin(a)) * (Anatomy.thumbBone * mm)
                let want = thumbLength * (thumbUnder ? 0.78 : 0.9)
                let dx = tips[0].x - knuckle.x
                let straight = knuckle.y - (max(want * want - dx * dx, 0)).squareRoot()
                for offset in offsets {
                    let y = min(max(straight + offset, thumbDepth.lowerBound), thumbDepth.upperBound)
                    let tip = Point(tips[0].x, y)
                    let v = tip - knuckle
                    let reach = v.length / thumbLength
                    // How far the thumb past its knuckle points in toward the fingers (degrees from the hand's forward),
                    // and how far that is bent from its long bone's line (positive outward).
                    let lean = degrees(f.forward, v) * d
                    let bend = -lean - angle
                    var c = 0.0, pen = 0.0
                    var s: [String] = []
                    func thumbLimit(_ value: Double, _ range: ClosedRange<Double>, scale: Double, _ what: @autoclosure () -> String) {
                        let e = Self.excess(value, range)
                        if e > 0 { pen += 400 * (e / scale) * (e / scale) + 40; if e > scale { s.append(what()) } }
                    }
                    if thumbUnder {
                        c += pow((reach - 0.78) / 0.1, 2) + 0.3 * pow((angle - 5) / 20, 2)
                        thumbLimit(reach, Limits.thumbReachUnder, scale: 0.05, "the thumb would need to be \(Int(reach * 100))% of its length")
                        thumbLimit(bend, Limits.thumbBendUnder, scale: 5, "the thumb bends \(Int(bend)) degrees")
                    } else {
                        // Nearly straight, pointing a little in toward the fingers, its long bone well out from the palm,
                        // and its tip a little in from the front of the key.
                        c += pow((reach - 0.9) / 0.08, 2) + 0.5 * pow((lean - Self.thumbLean) / 10, 2)
                            + 0.2 * pow((angle - 30) / 20, 2) + 0.3 * pow(((y - thumbDepth.lowerBound) / (thumbDepth.upperBound - thumbDepth.lowerBound) - 0.3) / 0.5, 2)
                        thumbLimit(reach, Limits.thumbReach, scale: 0.05, "the thumb would need to be \(Int(reach * 100))% of its length")
                        thumbLimit(bend, Limits.thumbBend, scale: 5, "the thumb bends \(Int(bend)) degrees")
                    }
                    c += roomCost(f, p, base: base, knuckle: knuckle, tip: tip)
                    let score = rests[0] ? c : c + pen
                    if score < best.cost { best = (score, knuckle, tip, s) }
                    if rests[0], c + pen < easiest.cost { easiest = (c + pen, knuckle, tip, s) }
                }
            }
            cost += best.cost
            var thumbKnuckle = best.knuckle, thumbTip = best.tip
            if !rests[0] {
                strain += best.strain
            } else if easiest.strain.isEmpty {
                (thumbKnuckle, thumbTip) = (easiest.knuckle, easiest.tip)
            } else {
                // A resting thumb that cannot reach its place comfortably relaxes: its long bone well out from the palm,
                // nearly straight, pointing a little in toward the fingers.
                let a = 30.0 * .pi / 180
                let knuckle = base + (f.forward * cos(a) + f.outward * sin(a)) * (Anatomy.thumbBone * mm)
                let tip = knuckle + Self.turned(f.forward, degrees: Self.thumbLean * d) * (thumbLength * 0.9)
                // Never past the index finger: a hand stretched wide (Solace's left hand, 2 to 5 over six keys) swings
                // the index finger over where the relaxed thumb would be. Then the thumb stays as near its place as it
                // can reach, outside the index finger.
                if d * (tip.x - tips[1].x) < -Anatomy.width[1].base * mm {
                    (thumbKnuckle, thumbTip) = (knuckle, tip)
                } else {
                    (thumbKnuckle, thumbTip) = (easiest.knuckle, easiest.tip)
                }
            }
            let turn = p.turn * 180 / .pi
            cost += pow(turn / 6, 2) + 0.5 * pow((p.spread - 1) / 0.05, 2)
            limit(turn, -Limits.turn...Limits.turn, scale: 3, "the hand turns \(Int(turn)) degrees")
            limit(p.spread, Limits.knuckleSpread, scale: 0.03, "the knuckles spread to \(Int(p.spread * 100))%")
            // Fingers that play nothing: at their places (`HandShape`), unless the hand cannot hold them there.
            let drawnTips = restingTips(knuckles: knuckles)
            return Fit(cost: cost, knuckles: knuckles, thumbBase: base, thumbKnuckle: thumbKnuckle, thumbTip: thumbTip, tips: drawnTips,
                       strain: strain)
        }

        /// What it costs to cross the line between the hands (`edge`), for a pose and a thumb: the outer edge of the
        /// thumb (at its knuckle, its joint and its tip), the ball of the thumb, the palm's edge by the index finger and
        /// the wrist on the thumb side, each as `HandPicture.init` draws them, where they show (above `bottom`). Gentler
        /// than a hand's limits: the hand turns and tucks its thumb in to keep to its side, but never strains for it.
        func roomCost(_ f: Frame, _ p: Pose, base: Point, knuckle: Point, tip: Point) -> Double {
            guard let edge else { return 0 }
            // Nothing on the thumb side reaches further than this from the thumb's knuckle and the index finger's
            // knuckle (the ball of the thumb is the widest): far from the line, nothing to work out.
            let reach = mm * 40
            if d * (knuckle.x - edge) > reach, d * (f.point(u: knuckleU(1, p), v: 0).x - edge) > reach { return 0 }
            let w0 = Anatomy.width[0], w1 = Anatomy.width[1].base * mm
            let along = (tip - knuckle).unit
            var outer = along.normal
            if outer.dot(f.outward) < 0 { outer = outer * -1 }
            let length = (tip - knuckle).length
            let joint = knuckle + along * (length * Anatomy.joints[0].first) + outer * (w0.joint * mm * (thumbUnder ? 0.12 : 0.3))
            let wrist = f.point(u: knuckleU(1, p) - mm * Anatomy.wristThumbSide, v: mm * Anatomy.palm)
            let index = f.point(u: knuckleU(1, p), v: 0)
            let top = index + f.outward * (w1 * 0.62) - f.forward * (w1 * 0.35)
            let ball: Point
            if thumbUnder {
                let end = knuckle + f.outward * (w0.base * mm * 0.7)
                ball = wrist * 0.25 + ((wrist + end) * 0.5 + f.outward * (mm * 6)) * 0.5 + end * 0.25
            } else {
                let bone = knuckle - base
                let boneOut = bone.unit.normal.dot(f.outward) > 0 ? bone.unit.normal : bone.unit.normal * -1
                let first = (joint - knuckle).unit
                let firstOut = first.normal.dot(f.outward) < 0 ? first.normal * -1 : first.normal
                let end = knuckle + firstOut * (w0.base * mm * 0.55) + first * (w0.base * mm * 0.25)
                ball = wrist * 0.25 + (knuckle - bone * 0.35 + boneOut * (mm * 16)) * 0.5 + end * 0.25
            }
            var cost = 0.0
            func keep(_ q: Point, _ radius: Double) {
                guard q.y - radius <= bottom else { return }
                let over = d * (edge - q.x) + radius
                if over > 0 { cost += 60 * (over / (mm * 3)) * (over / (mm * 3)) }
            }
            keep(knuckle, w0.base * mm * 0.5)
            keep(joint, w0.joint * mm * 0.54)
            keep(tip, w0.tip * mm * 0.54)
            keep(ball, 0)
            keep(top, 0)
            keep(wrist, 0)
            return cost
        }

        /// Where fingers 2 to 5 are drawn, thumb first (the thumb's entry is unused): a finger that plays is on its
        /// key; one that plays nothing points at its place (`HandShape`: evenly between the playing fingers, or a key
        /// beyond them), as long as a finger can be: shortened or lengthened to the nearest length it can have, never
        /// swung aside, so idle fingers stay evenly spaced and in order.
        func restingTips(knuckles: [Point]) -> [Point] {
            var drawn = tips
            for i in 1...4 where rests[i] {
                let length = Anatomy.length[i] * mm
                let v = tips[i] - knuckles[i]
                let reach = v.length / length
                let held = min(max(reach, Limits.reach.lowerBound), Limits.reach.upperBound)
                guard held != reach else { continue }
                // Shortened or lengthened front to back, staying over its place across the keys where the finger's
                // length allows, so idle fingers keep their even spacing whichever way the hand is turned.
                let along = held * length, dx = tips[i].x - knuckles[i].x
                if abs(dx) < along {
                    let dy = (along * along - dx * dx).squareRoot()
                    drawn[i] = Point(tips[i].x, knuckles[i].y + (v.y < 0 ? -dy : dy))
                } else {
                    drawn[i] = knuckles[i] + v.unit * along
                }
            }
            return drawn
        }

        /// What `limit` in `fit` adds for a value outside its range.
        static func penalty(_ value: Double, _ lower: Double, _ upper: Double, scale: Double) -> Double {
            let e = value < lower ? lower - value : value > upper ? value - upper : 0
            return e > 0 ? 400 * (e / scale) * (e / scale) + 40 : 0
        }

        /// `fit(p, fine: false).cost`, the same sums in the same order, without the drawing's points or the strain's
        /// words. The pose search calls it a hundred times or more a hand, so it keeps to plain numbers: an
        /// unoptimised build (the cloud speed check, and the app run from Xcode) pays heavily for arrays and closures.
        func searchCost(_ p: Pose) -> Double {
            let f = frame(p)
            var cost = 0.0
            var swing1 = 0.0, swing2 = 0.0, swing3 = 0.0, swing4 = 0.0
            for i in 1...4 {
                let k = f.point(u: knuckleU(i, p), v: -Anatomy.arch[i] * mm)
                let v = tips[i] - k
                let reach = v.length / (Anatomy.length[i] * mm)
                let rests = self.rests[i]
                cost += pow((reach - 0.74) / 0.12, 2)
                if !rests { cost += Self.penalty(reach, Limits.reach.lowerBound, Limits.reach.upperBound, scale: 0.05) }
                let swing = degrees(f.forward, v) * d
                switch i {
                case 1: swing1 = swing
                case 2: swing2 = swing
                case 3: swing3 = swing
                default: swing4 = swing
                }
                let most = Limits.swing[i]
                cost += 0.6 * pow(swing / most, 2)
                if !rests { cost += Self.penalty(swing, -most, most, scale: 4) }
            }
            for pair in pairs {
                func swing(_ i: Int) -> Double { i == 1 ? swing1 : i == 2 ? swing2 : i == 3 ? swing3 : swing4 }
                cost += Self.penalty(swing(pair.b) - swing(pair.a), pair.together, pair.spread, scale: 4)
            }
            let base = f.point(u: knuckleU(1, p) - Anatomy.thumbBaseOut * mm, v: Anatomy.thumbBaseBack * mm)
            let thumbLength = Anatomy.length[0] * mm
            let angles = thumbUnder ? Limits.thumbBoneAngleUnder : Limits.thumbBoneAngle
            let reachLimits = thumbUnder ? Limits.thumbReachUnder : Limits.thumbReach
            let bendLimits = thumbUnder ? Limits.thumbBendUnder : Limits.thumbBend
            let lower = thumbDepth.lowerBound, upper = thumbDepth.upperBound
            let range = upper - lower
            let want = thumbLength * (thumbUnder ? 0.78 : 0.9)
            var best = Double.infinity
            for step in 0...5 {
                let angle = angles.lowerBound + Double(step) / Double(5) * (angles.upperBound - angles.lowerBound)
                let a = angle * .pi / 180
                let knuckle = base + (f.forward * cos(a) + f.outward * sin(a)) * (Anatomy.thumbBone * mm)
                let dx = tips[0].x - knuckle.x
                let straight = knuckle.y - (max(want * want - dx * dx, 0)).squareRoot()
                for which in -1...1 {
                    let offset = which == 0 ? 0 : Double(which) * 0.12 * range
                    let y = min(max(straight + offset, lower), upper)
                    let v = Point(tips[0].x, y) - knuckle
                    let reach = v.length / thumbLength
                    let lean = degrees(f.forward, v) * d
                    let bend = -lean - angle
                    var c = 0.0
                    if thumbUnder {
                        c += pow((reach - 0.78) / 0.1, 2) + 0.3 * pow((angle - 5) / 20, 2)
                    } else {
                        c += pow((reach - 0.9) / 0.08, 2) + 0.5 * pow((lean - Self.thumbLean) / 10, 2)
                            + 0.2 * pow((angle - 30) / 20, 2) + 0.3 * pow(((y - lower) / (upper - lower) - 0.3) / 0.5, 2)
                    }
                    c += roomCost(f, p, base: base, knuckle: knuckle, tip: Point(tips[0].x, y))
                    var pen = 0.0
                    pen += Self.penalty(reach, reachLimits.lowerBound, reachLimits.upperBound, scale: 0.05)
                    pen += Self.penalty(bend, bendLimits.lowerBound, bendLimits.upperBound, scale: 5)
                    let score = rests[0] ? c : c + pen
                    if score < best { best = score }
                }
            }
            cost += best
            let turn = p.turn * 180 / .pi
            cost += pow(turn / 6, 2) + 0.5 * pow((p.spread - 1) / 0.05, 2)
            cost += Self.penalty(turn, -Limits.turn, Limits.turn, scale: 3)
            cost += Self.penalty(p.spread, Limits.knuckleSpread.lowerBound, Limits.knuckleSpread.upperBound, scale: 0.03)
            return cost
        }

        /// The pose that suits the fingertips best, improved by small moves from square to the keys (a pattern
        /// search); when that pose still strains, from a turn either way too. Too slow for the main thread during a
        /// run, so the app works the hands out ahead (`HandPictureCache`).
        func solve() -> Pose {
            let fingers = Array(tips[1...4])
            let x = fingers.map(\.x).reduce(0, +) / 4
            let y = (0..<4).map { fingers[$0].y + Anatomy.length[$0 + 1] * mm * 0.74 }.reduce(0, +) / 4
            var best = Pose(x: x, y: y, turn: 0, spread: 1)
            var bestCost = searchCost(best)
            // Every move is tried in the hand's own directions (`d`: sideways and turning mirrored for the left hand),
            // so a left hand is searched exactly as the right hand mirrored and ends as its mirror image. Searched in
            // screen directions, a left hand could settle in another, worse pose (the owner, 13 December: the left
            // thumb did not look like a real thumb).
            for start in [0.0, -10, 10] {
                if start != 0, bestCost < 20 { break }
                var p = Pose(x: x, y: y, turn: start * d * .pi / 180, spread: 1)
                var c = searchCost(p)
                var steps = (x: mm * 12, y: mm * 12, turn: 4.0 * .pi / 180, spread: 0.04)
                for _ in 0..<60 {
                    var moved = false
                    for which in 0..<4 {
                        for sign in [-1.0, 1.0] {
                            var q = p
                            switch which {
                            case 0: q.x += sign * d * steps.x
                            case 1: q.y += sign * steps.y
                            case 2: q.turn += sign * d * steps.turn
                            default: q.spread += sign * steps.spread
                            }
                            let qc = searchCost(q)
                            if qc < c - 1e-9 { p = q; c = qc; moved = true }
                        }
                    }
                    if !moved {
                        steps = (steps.x / 2, steps.y / 2, steps.turn / 2, steps.spread / 2)
                        if steps.x < mm * 0.6 { break }
                    }
                }
                if c < bestCost { best = p; bestCost = c }
            }
            return best
        }
    }
}
