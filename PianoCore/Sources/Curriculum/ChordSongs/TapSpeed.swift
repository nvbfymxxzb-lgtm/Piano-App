/// "Tap along": the speed of taps made to a recording. The middle gap of the last eight, so one late tap does not move it.
public struct TapSpeed: Hashable, Sendable {
    private var taps: [Double] = []
    public init() {}

    /// A tap at a time in seconds. Returns the speed in beats a minute from the third tap on. After a pause of more than
    /// two and a half seconds the count starts again.
    public mutating func tap(at time: Double) -> Int? {
        if let last = taps.last, time - last > 2.5 || time < last { taps = [] }
        // Two touches at once are one tap.
        if let last = taps.last, time - last < 0.15 { return nil }
        taps.append(time)
        if taps.count > 9 { taps.removeFirst(taps.count - 9) }
        guard taps.count >= 3 else { return nil }
        let gaps = zip(taps.dropFirst(), taps).map { $0 - $1 }.sorted()
        let middle = gaps.count % 2 == 1 ? gaps[gaps.count / 2] : (gaps[gaps.count / 2] + gaps[gaps.count / 2 - 1]) / 2
        return min(max(Int((60 / middle).rounded()), ChordSheet.speeds.lowerBound), ChordSheet.speeds.upperBound)
    }
}
