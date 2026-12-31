import Foundation

/// Practice per local calendar day: seconds practised and graded runs, for the Progress calendar (UX plan step 1.5).
///
/// Kept from the version that added it onwards; older progress files load with an empty log. A day is the calendar
/// day where the learner was when they played (its key is that day's date, "2026-12-01"), so travelling never moves a
/// day's practice to another day. At most `dayLimit` days are kept, oldest dropped first.
public struct PracticeLog: Codable, Hashable, Sendable {
    public struct Entry: Codable, Hashable, Sendable {
        /// The local calendar day, as "yyyy-MM-dd".
        public var day: String
        /// Time from Start to the result of each attempt that reached a result, as in `AppProgress.practiceSeconds`.
        public var seconds: Double
        /// Attempts that were graded (passed or not yet) that day.
        public var gradedRuns: Int

        public init(day: String, seconds: Double, gradedRuns: Int) {
            self.day = day; self.seconds = seconds; self.gradedRuns = gradedRuns
        }
    }

    public static let dayLimit = 90

    /// One entry per practised day, oldest first.
    public private(set) var entries: [Entry] = []
    /// The first entry's day may include practice from before the log began. False once older days have been
    /// dropped, because every kept day was then logged in full.
    public private(set) var firstDayMayBePartial = true

    public init() {}

    enum CodingKeys: String, CodingKey { case entries, firstDayMayBePartial }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        firstDayMayBePartial = (try? c.decodeIfPresent(Bool.self, forKey: .firstDayMayBePartial)) ?? true
        // Entry by entry, so one damaged day does not lose the others. Anything lost may have been the first day.
        var decoded: [Entry] = []
        if c.contains(.entries) {
            if let list = try? c.decode([Lenient].self, forKey: .entries) {
                decoded = list.compactMap { $0.entry }
                if decoded.count < list.count { firstDayMayBePartial = true }
            } else {
                firstDayMayBePartial = true
            }
        }
        // Merge repeated days and keep the order, whatever the file holds.
        var byDay: [String: Entry] = [:]
        for e in decoded where e.seconds.isFinite && e.seconds >= 0 && e.gradedRuns >= 0 {
            if var old = byDay[e.day] { old.seconds += e.seconds; old.gradedRuns += e.gradedRuns; byDay[e.day] = old } else { byDay[e.day] = e }
        }
        entries = byDay.values.sorted { $0.day < $1.day }
        trim()
    }

    /// One element of the saved list: the entry, or nil when that element is damaged.
    private struct Lenient: Decodable {
        let entry: Entry?
        init(from decoder: Decoder) throws { entry = try? Entry(from: decoder) }
    }

    /// The key of the calendar day that contains `date`, in `calendar`'s time zone. Always a Gregorian date, whatever
    /// calendar the learner uses (Japanese, Chinese, Buddhist …), so keys sort and never merge across calendar changes.
    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let c = gregorian.dateComponents([.year, .month, .day], from: date)
        func pad(_ n: Int, _ width: Int) -> String { let s = String(n); return String(repeating: "0", count: max(0, width - s.count)) + s }
        return "\(pad(c.year ?? 0, 4))-\(pad(c.month ?? 0, 2))-\(pad(c.day ?? 0, 2))"
    }

    /// Adds one attempt to its day.
    public mutating func add(seconds: Double, gradedRun: Bool, now: Date, calendar: Calendar) {
        let secs = seconds.isFinite ? max(0, seconds) : 0
        let key = PracticeLog.dayKey(now, calendar: calendar)
        if let i = entries.lastIndex(where: { $0.day <= key }), entries[i].day == key {
            entries[i].seconds += secs
            if gradedRun { entries[i].gradedRuns += 1 }
        } else {
            // Usually the newest day; a clock set back can make it an older one.
            let i = entries.firstIndex { $0.day > key } ?? entries.endIndex
            entries.insert(Entry(day: key, seconds: secs, gradedRuns: gradedRun ? 1 : 0), at: i)
        }
        trim()
    }

    public func entry(day key: String) -> Entry? { entries.last { $0.day == key } }

    /// Nothing was practised before the log began (a new install): its first day is complete.
    mutating func beganWithNothingBefore() { if entries.isEmpty { firstDayMayBePartial = false } }

    private mutating func trim() {
        guard entries.count > PracticeLog.dayLimit else { return }
        entries.removeFirst(entries.count - PracticeLog.dayLimit)
        firstDayMayBePartial = false
    }
}

extension AppProgress {
    /// Records the time of one attempt that reached a result: the running total and the day's entry in the log.
    public mutating func recordPracticeTime(seconds: Double, gradedRun: Bool, now: Date = Date(),
                                            calendar: Calendar = .autoupdatingCurrent) {
        if practiceLog.entries.isEmpty && practiceSeconds == 0 { practiceLog.beganWithNothingBefore() }
        practiceSeconds += seconds
        practiceLog.add(seconds: seconds, gradedRun: gradedRun, now: now, calendar: calendar)
    }

    /// The one faster try of a lesson (`LeadAsk.isOnlyATry`): its minutes were played, and nothing else of it is kept. No run
    /// of the song, no step, no review, no skill; so it cannot reach the learner's level (`SongShelves.level`).
    public mutating func recordTry(seconds: Double, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        recordPracticeTime(seconds: seconds, gradedRun: false, now: now, calendar: calendar)
    }
}
