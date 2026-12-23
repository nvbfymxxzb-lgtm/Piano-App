import Foundation

/// One checkpoint, including the current melody. A retry never creates another result.
public struct EarProgress: Codable, Hashable, Sendable {
    public private(set) var day = ""
    public private(set) var level = 0
    public private(set) var elapsed = 0
    public private(set) var index = 0
    public private(set) var attempts = 0
    public private(set) var helped = false
    public private(set) var solved = false
    public private(set) var first = 0
    public private(set) var retried = 0
    public private(set) var assisted = 0
    public private(set) var skipped = 0
    private var recent: [Bool] = []
    private var history: [String: Int] = [:]
    public init() {}
    public var finished: Bool { elapsed >= 300 && (solved || attempts == 0 && !helped) }
    public var promote: Bool { level < 4 && recent.count == 5 && recent.filter { $0 }.count >= 4 }
    public var simplify: Bool { level > 0 && recent.suffix(2).elementsEqual([false,false]) }
    public var valid: Bool {
        (0...7).contains(index) && (0...4).contains(level) && (0...300).contains(elapsed) && recent.count <= 5 &&
        [index,attempts,first,retried,assisted,skipped].allSatisfy { (0...1_000_000).contains($0) }
    }
    public mutating func begin(day key: String, freeLevel: Int? = nil) {
        guard key != day || freeLevel != nil else { return }
        var past = history
        if !day.isEmpty { past[day] = first + retried + assisted }
        let old = self
        self = Self()
        if let freeLevel { level = min(4,max(0,freeLevel)); return }
        day = key
        level = old.level
        recent = old.recent
        history = Dictionary(uniqueKeysWithValues: past.keys.sorted().suffix(30).map { ($0,past[$0] ?? 0) })
        index = key.utf8.reduce(0) { ($0 * 31 + Int($1)) % 8 }
        if index == old.index && !old.day.isEmpty { index = (index + 1) % 8 }
    }
    public mutating func tick() { elapsed = min(300,elapsed + 1) }
    public mutating func hint() { if !solved { helped = true } }
    public mutating func answer(correct: Bool) {
        guard !solved else { return }
        attempts += 1
        guard correct else { return }
        solved = true
        if helped { assisted += 1 } else if attempts > 1 { retried += 1 } else { first += 1 }
        remember(!helped && attempts == 1)
    }
    private mutating func remember(_ good: Bool) { recent = Array((recent + [good]).suffix(5)) }
    public mutating func next(advance: Bool = false) {
        if !solved { skipped += 1; remember(false) }
        if advance && promote { level += 1; recent = []; index = 0 }
        else { index = (index + 1) % 8 }
        attempts = 0; helped = false; solved = false
    }
}
