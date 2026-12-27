import SwiftUI
import PianoCore

// "Teach me this song" (docs/TEACH-ME.md): what the practice screen needs to know of a lesson, the plans, and Hear it.

/// One step of a lesson on the practice screen: its title, the strip of boxes and the one being played. It changes only
/// when the box does, and only the strip watches it, so a run redraws nothing else.
final class TeachGuide: ObservableObject, Hashable {
    let title: String
    let strip: TeachStrip?
    /// Each bar's number, as printed; "0" for the notes before the first full bar.
    let names: [Int: String]
    @Published private(set) var current: Int?
    /// The step was passed: the lesson goes on when the screen closes.
    var isPassed = false
    /// "Go on" was pressed, passed or not.
    var goesOn = false
    /// Closes the practice screen and goes on with the lesson.
    var goOn: () -> Void = {}
    private var leaving: DispatchWorkItem?

    init(title: String, strip: TeachStrip?, names: [Int: String]) {
        self.title = title; self.strip = strip; self.names = names
    }

    /// The notes due now, from the same place as the cursor on the music.
    func due(_ attack: ExpectedAttack) {
        guard let i = strip?.index(measure: attack.measureIndex, onset: attack.onsetInMeasure), i != current else { return }
        current = i
    }

    /// In a lesson: the shape asked for.
    func show(box: Int?) { if box != current { current = box } }

    /// The result came up, or went (nil). After a run with no mistakes the lesson goes on by itself, unless something is
    /// touched first. Not while VoiceOver is on: it would leave in the middle of reading the card.
    func result(_ report: AttemptReport?) {
        stay()
        guard isPassed, let report, report.result == .pass, report.isErrorFree, !UIAccessibility.isVoiceOverRunning else { return }
        let work = DispatchWorkItem { [weak self] in self?.goOn() }
        leaving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }
    func stay() { leaving?.cancel(); leaving = nil }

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
