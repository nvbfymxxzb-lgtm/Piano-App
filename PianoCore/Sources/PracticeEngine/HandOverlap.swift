import Foundation
import MusicModel

/// How much two drawn hands cover the same place on the screen: the check that the left and right hands are never
/// drawn on top of each other (`HandOverlapAuditTests`, `pianotool hand-overlap`). The filled outline of each hand (the
/// thumb, palm and fingers, as `HandPicture.layers` draws them) is flattened to polygons and sampled on a grid of
/// points over the part of the keyboard and the strip below it that both hands reach.
public enum HandOverlap {
    /// A hand's filled outline as polygons, in the picture's points. Curves are cut into short straight pieces.
    public static func polygons(_ picture: HandPicture, steps: Int = 8) -> [[HandPicture.Point]] {
        picture.layers.joined().map { flatten($0, steps: steps) }.filter { $0.count > 2 }
    }

    static func flatten(_ shape: HandPicture.Shape, steps: Int) -> [HandPicture.Point] {
        var out: [HandPicture.Point] = []
        var at = HandPicture.Point(0, 0)
        for segment in shape {
            switch segment {
            case .move(let p): out.append(p); at = p
            case .line(let p): out.append(p); at = p
            case .quad(let p, let c):
                for i in 1...steps {
                    let t = Double(i) / Double(steps), s = 1 - t
                    out.append(at * (s * s) + c * (2 * s * t) + p * (t * t))
                }
                at = p
            case .cubic(let p, let c1, let c2):
                for i in 1...steps {
                    let t = Double(i) / Double(steps), s = 1 - t
                    out.append(at * (s * s * s) + c1 * (3 * s * s * t) + c2 * (3 * s * t * t) + p * (t * t * t))
                }
                at = p
            case .close: break
            }
        }
        return out
    }

    /// The x extent of a hand's filled outline at or above `bottom` (the screen's y grows downward).
    public static func span(_ polygons: [[HandPicture.Point]], bottom: Double) -> ClosedRange<Double>? {
        let xs = polygons.joined().filter { $0.y <= bottom }.map(\.x)
        guard let lo = xs.min(), let hi = xs.max() else { return nil }
        return lo...hi
    }

    /// Whether `p` is inside any of the polygons (nonzero winding).
    static func inside(_ p: HandPicture.Point, _ polygons: [[HandPicture.Point]]) -> Bool {
        for poly in polygons {
            var winding = 0
            var j = poly.count - 1
            for i in 0..<poly.count {
                let a = poly[j], b = poly[i]
                if a.y <= p.y {
                    if b.y > p.y, (b - a).cross(p - a) > 0 { winding += 1 }
                } else if b.y <= p.y, (b - a).cross(p - a) < 0 {
                    winding -= 1
                }
                j = i
            }
            if winding != 0 { return true }
        }
        return false
    }

    public struct Result: Equatable, Sendable {
        /// Points² both hands cover.
        public var overlap: Double
        /// Points² where the hands are under `gap` apart, overlap included.
        public var touching: Double
        /// The x range where they overlap, if they do.
        public var region: ClosedRange<Double>?
    }

    /// The area two pictures both cover, in points², sampled every `grid` points down to `bottom` (the keys and the
    /// strip below them where the palm shows). `touching` counts the places within `gap` points of both.
    public static func measure(_ a: HandPicture, _ b: HandPicture, bottom: Double, grid: Double = 1, gap: Double = 1.5) -> Result {
        let pa = polygons(a), pb = polygons(b)
        return measure(pa, pb, bottom: bottom, grid: grid, gap: gap)
    }

    public static func measure(_ pa: [[HandPicture.Point]], _ pb: [[HandPicture.Point]], bottom: Double, grid: Double = 1,
                               gap: Double = 1.5) -> Result {
        func box(_ ps: [[HandPicture.Point]]) -> (x: ClosedRange<Double>, y: ClosedRange<Double>)? {
            let all = Array(ps.joined())
            guard let x0 = all.map(\.x).min(), let x1 = all.map(\.x).max(), let y0 = all.map(\.y).min(), let y1 = all.map(\.y).max() else { return nil }
            return (x0...x1, y0...y1)
        }
        guard let ba = box(pa), let bb = box(pb) else { return Result(overlap: 0, touching: 0, region: nil) }
        let x0 = max(ba.x.lowerBound, bb.x.lowerBound) - gap, x1 = min(ba.x.upperBound, bb.x.upperBound) + gap
        let y0 = max(ba.y.lowerBound, bb.y.lowerBound, 0) - gap, y1 = min(ba.y.upperBound, bb.y.upperBound, bottom) + gap
        guard x0 < x1, y0 < y1 else { return Result(overlap: 0, touching: 0, region: nil) }
        var overlap = 0.0, touching = 0.0
        var lo = Double.infinity, hi = -Double.infinity
        let cell = grid * grid
        let near = gap > 0 ? [HandPicture.Point(0, 0), HandPicture.Point(gap, 0), HandPicture.Point(-gap, 0),
                              HandPicture.Point(0, gap), HandPicture.Point(0, -gap)] : [HandPicture.Point(0, 0)]
        var y = (y0 / grid).rounded(.down) * grid + grid / 2
        while y < y1 {
            if y > bottom { break }
            var x = (x0 / grid).rounded(.down) * grid + grid / 2
            while x < x1 {
                let p = HandPicture.Point(x, y)
                let inA = inside(p, pa), inB = inside(p, pb)
                if inA && inB {
                    overlap += cell
                    lo = min(lo, x); hi = max(hi, x)
                }
                if inA || inB {
                    let other = inA ? pb : pa
                    if (inA && inB) || near.contains(where: { inside(p + $0, other) }) { touching += cell }
                }
                x += grid
            }
            y += grid
        }
        return Result(overlap: overlap, touching: touching, region: lo <= hi ? lo...hi : nil)
    }
}
