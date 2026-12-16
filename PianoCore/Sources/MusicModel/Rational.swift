import Foundation

/// Exact fraction. Score positions and durations are fractions of a whole note (a quarter note is 1/4).
public struct Rational: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let n: Int64
    public let d: Int64

    public init(_ n: Int64, _ d: Int64 = 1) {
        precondition(d != 0, "Rational with zero denominator")
        precondition(n != .min && d != .min, "Rational outside the representable range")
        // Magnitudes without the generic `abs` (slow in a debug build; every fraction made goes through here).
        let g = Rational.gcd(n < 0 ? -n : n, d < 0 ? -d : d)
        let sign: Int64 = d < 0 ? -1 : 1
        self.n = sign * n / max(g, 1)
        self.d = sign * d / max(g, 1)
    }

    public init(_ n: Int, _ d: Int = 1) { self.init(Int64(n), Int64(d)) }

    /// Saved fractions are checked as they load (review R5): a zero denominator or an extreme value is a damaged file.
    enum CodingKeys: String, CodingKey { case n, d }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let n = try c.decode(Int64.self, forKey: .n), d = try c.decode(Int64.self, forKey: .d)
        guard d != 0, n != .min, d != .min else {
            throw DecodingError.dataCorruptedError(forKey: .d, in: c, debugDescription: "not a usable fraction: \(n)/\(d)")
        }
        self.init(n, d)
    }

    public static let zero = Rational(Int64(0), 1)

    public static func gcd(_ a: Int64, _ b: Int64) -> Int64 {
        var (x, y) = (a, b)
        while y != 0 { (x, y) = (y, x % y) }
        return x
    }

    // Sums go through the least common denominator and products reduce across first, so values that share a
    // denominator (as score positions do) never grow intermediate results. The results are the same exact fractions.
    public static func + (a: Rational, b: Rational) -> Rational {
        let g = gcd(a.d, b.d)
        return Rational(a.n * (b.d / g) + b.n * (a.d / g), a.d / g * b.d)
    }
    public static func - (a: Rational, b: Rational) -> Rational {
        let g = gcd(a.d, b.d)
        return Rational(a.n * (b.d / g) - b.n * (a.d / g), a.d / g * b.d)
    }
    public static func * (a: Rational, b: Rational) -> Rational {
        let g1 = max(gcd(a.n < 0 ? -a.n : a.n, b.d), 1), g2 = max(gcd(b.n < 0 ? -b.n : b.n, a.d), 1)
        return Rational((a.n / g1) * (b.n / g2), (a.d / g2) * (b.d / g1))
    }
    public static func / (a: Rational, b: Rational) -> Rational { a * Rational(b.d, b.n) }
    public static func < (a: Rational, b: Rational) -> Bool {
        // Full-width products: a comparison never overflows.
        let l = a.n.multipliedFullWidth(by: b.d), r = b.n.multipliedFullWidth(by: a.d)
        return (l.high, l.low) < (r.high, r.low)
    }
    public static func += (a: inout Rational, b: Rational) { a = a + b }

    // Overflow-reporting forms, for checking that a score from a file can be timed safely before it is used.
    public static func checkedSum(_ a: Rational, _ b: Rational) -> Rational? {
        let g = gcd(a.d, b.d)
        let (x, o1) = a.n.multipliedReportingOverflow(by: b.d / g)
        let (y, o2) = b.n.multipliedReportingOverflow(by: a.d / g)
        let (num, o3) = x.addingReportingOverflow(y)
        let (den, o4) = (a.d / g).multipliedReportingOverflow(by: b.d)
        guard !(o1 || o2 || o3 || o4), num != .min, den != .min else { return nil }
        return Rational(num, den)
    }
    public static func checkedProduct(_ a: Rational, _ b: Rational) -> Rational? {
        let g1 = max(gcd(abs(a.n), b.d), 1), g2 = max(gcd(abs(b.n), a.d), 1)
        let (num, o1) = (a.n / g1).multipliedReportingOverflow(by: b.n / g2)
        let (den, o2) = (a.d / g2).multipliedReportingOverflow(by: b.d / g1)
        guard !(o1 || o2), num != .min, den != .min, den != 0 else { return nil }
        return Rational(num, den)
    }

    public var doubleValue: Double { Double(n) / Double(d) }
    public var description: String { d == 1 ? "\(n)" : "\(n)/\(d)" }

    /// Rounds to the nearest integer, half to even.
    public var rounded: Int64 {
        let q = n / d, r = n % d
        let twice = abs(r) * 2
        if twice < d { return q }
        let away = n >= 0 ? q + 1 : q - 1
        if twice > d { return away }
        return q % 2 == 0 ? q : away
    }
}
