import SwiftUI
import PianoCore

// "Teach me this song" (docs/TEACH-ME.md): what the practice screen needs to know of a lesson, the plans, and Hear it.

/// A lesson on the practice screen: the strip of the pattern's boxes and the one being played. It changes only
/// when the box does, and only the strip watches it, so a run redraws nothing else.
final class TeachGuide: ObservableObject, Hashable {
    let strip: TeachStrip?
    /// Each bar's number, as printed; "0" for the notes before the first full bar.
    let names: [Int: String]
    /// False where the boxes are shapes to find: "4 G" would read as bar 4.
    let isNumbered: Bool
    @Published private(set) var current: Int?

    init(strip: TeachStrip?, names: [Int: String], isNumbered: Bool = true) {
        self.strip = strip; self.names = names; self.isNumbered = isNumbered
    }

    /// The notes due now, from the same place as the cursor on the music.
    func due(_ attack: ExpectedAttack) {
        guard let i = strip?.index(measure: attack.measureIndex, onset: attack.onsetInMeasure), i != current else { return }
        current = i
    }

    /// In a lesson: the shape asked for.
    func show(box: Int?) { if box != current { current = box } }

    static func == (a: TeachGuide, b: TeachGuide) -> Bool { a === b }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// A song's plan, worked out once off the main thread and kept while the app runs: the song's page, the lessons' page
/// and a lesson ask for the same one.
@MainActor enum TeachPlans {
    private static var kept: [(key: String, plan: TeachPlan?)] = []

    static func plan(for song: SongEntry, handSize: HandSize) async -> TeachPlan? {
        let key = "\(song.id) \(handSize.rawValue)"
        if let found = kept.first(where: { $0.key == key }) { return found.plan }
        let plan = await Task.detached(priority: .userInitiated) { TeachPlan.make(song, handSize: handSize) }.value
        if !kept.contains(where: { $0.key == key }) { kept.append((key, plan)) }
        if kept.count > 6 { kept.removeFirst() }
        return plan
    }
}

extension AppModel {
    func teachPlace(_ plan: TeachPlan, _ song: SongEntry) -> TeachPlace {
        TeachPlace(plan: plan, progress: progress.teachMe[song.id] ?? TeachProgress(), songSteps: songProgress(song.id).settled(in: song))
    }
    func saveTeach(_ place: TeachPlace, _ song: SongEntry) {
        if progress.teachMe[song.id] != place.progress { progress.teachMe[song.id] = place.progress }
    }
    static var teachToday: String { PracticeLog.dayKey(Date(), calendar: .current) }
}

extension SongEntry {
    /// Each bar's number, as printed; "0" for the notes before the first full bar.
    var barNames: [Int: String] { Dictionary(uniqueKeysWithValues: score.measures.enumerated().map { ($0.offset, $0.element.isPickup ? "0" : $0.element.number) }) }
}

extension Hand {
    var teachColor: Color { self == .left ? Color.leftHand : Color.rightHand }
}

/// "Hear it": some bars of the song with one hand or both, and the box being played.
@MainActor final class TeachEar: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var current: Int?
    private let sequencer = Sequencer()

    func play(_ step: TeachStep, _ strip: TeachStrip?, of song: SongEntry, on app: AppModel) {
        stop(app)
        app.silence()
        app.sound.start()
        isPlaying = true
        let score = song.score
        let timeline = score.timeline(passage: score.passage(measures: step.bars.lowerBound, step.bars.upperBound), tempoPercent: 100)
        var items: [Sequencer.Item] = []
        for note in timeline.attacks(for: step.hand) {
            items.append(.init(timeUs: note.timeUs, skippableWhenLate: true) { [weak self, weak app] in
                app?.noteOn(note.midi, velocity: note.hand == .right ? 78 : 62)
                if let i = strip?.index(measure: note.measureIndex, onset: note.onsetInMeasure), i != self?.current { self?.current = i }
            })
            // Lifted a little early, so that the same key can be struck again.
            items.append(.init(timeUs: note.timeUs + max(1, note.durationUs - min(30_000, note.durationUs / 4))) { [weak app] in app?.noteOff(note.midi) })
        }
        items.append(.init(timeUs: timeline.totalUs + 200_000) { [weak self, weak app] in if let app { self?.stop(app) } })
        sequencer.start(items: items, startUs: Clock.nowUs + 250_000)
    }

    func stop(_ app: AppModel) {
        guard isPlaying else { return }
        sequencer.stop()
        app.silence()
        isPlaying = false
        current = nil
    }
}
