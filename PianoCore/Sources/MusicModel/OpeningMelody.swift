/// The tune a piece opens with, for its cover (docs/UX-PLAN.md 8.6): the right hand's top note at each of its first
/// attacks, in playing order, as MIDI numbers. Tied-over notes and grace notes are left out, and a chord counts once,
/// by its top note. A piece with no right-hand notes at all uses its left hand. Worked out once per song by the app.
extension Score {
    public func openingMelody(count: Int) -> [Int] {
        guard count > 0 else { return [] }
        let attacks = notes.filter(\.isAttack)
        let right = attacks.filter { $0.hand == .right }
        var top: [ScorePosition: Int] = [:]
        for note in right.isEmpty ? attacks : right {
            let at = ScorePosition(measureIndex: note.measureIndex, onset: note.onset)
            top[at] = Swift.max(top[at] ?? note.midi, note.midi)
        }
        let order = top.keys.sorted { ($0.measureIndex, $0.onset) < ($1.measureIndex, $1.onset) }
        return order.prefix(count).compactMap { top[$0] }
    }
}
