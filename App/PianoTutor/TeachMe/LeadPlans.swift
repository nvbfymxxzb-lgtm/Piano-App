import SwiftUI
import PianoCore

/// A song's lessons as the app leads through them (docs/THE-APP-LEADS.md), worked out once off the main thread and kept
/// while the app runs, like `TeachPlans`. Nil for a song Teach me has no plan for: its page keeps its list of steps.
@MainActor enum LeadPlans {
    private static var kept: [(key: String, plan: LeadPlan?)] = []

    nonisolated static func key(_ song: SongEntry, _ size: HandSize) -> String { "\(song.id) \(song.score.notes.count) \(size.rawValue)" }

    /// Already worked out: nil where it is not, `.some(nil)` where the song has none.
    static func ready(for song: SongEntry, handSize: HandSize) -> LeadPlan?? { kept.first { $0.key == key(song, handSize) }?.plan }

    static func plan(for song: SongEntry, handSize: HandSize) async -> LeadPlan? {
        if let found = ready(for: song, handSize: handSize) { return found }
        guard let teach = await TeachPlans.plan(for: song, handSize: handSize) else { return keep(nil, song, handSize) }
        return keep(await Task.detached(priority: .userInitiated) { LeadPlan.make(song, teach: teach) }.value, song, handSize)
    }

    /// Those there are, for work off the main thread.
    static func all(handSize: HandSize) -> [String: LeadPlan?] {
        Dictionary(kept.filter { $0.key.hasSuffix(" \(handSize.rawValue)") }.map { ($0.key, $0.plan) }, uniquingKeysWith: { first, _ in first })
    }
    @discardableResult static func keep(_ plan: LeadPlan?, _ song: SongEntry, _ size: HandSize) -> LeadPlan? {
        if ready(for: song, handSize: size) == nil { kept.append((key(song, size), plan)) }
        if kept.count > 6 { kept.removeFirst() }
        return plan
    }
}

extension AppModel {
    /// What the big button opens; nil when every lesson is done or skipped.
    func leadOffer(_ plan: LeadPlan) -> LeadOffer? {
        LeadOffer(plan: plan, progress: progress.lead[plan.songId] ?? LeadProgress(), done: songProgress(plan.songId).completedSteps,
                  teachDone: progress.teachMe[plan.songId]?.done ?? [], today: AppModel.teachToday)
    }
    func lessonsDone(_ plan: LeadPlan) -> Int {
        LeadOffer.count(plan: plan, progress: progress.lead[plan.songId] ?? LeadProgress(), done: songProgress(plan.songId).completedSteps)
    }
}

/// From the Songs page: the song's lesson, or its next step where it has none. The plan is nearly always there already.
struct LeadDoor: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let step: LearningStep?
    @State private var opening: LeadOpening?
    @State private var hasNone = false

    var body: some View {
        Group {
            if let opening { PracticeView(app: app, song: song, lead: opening) }
            else if hasNone { PracticeView(app: app, song: song, step: step) }
            else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.paper) }
        }
        .task {
            guard opening == nil, !hasNone else { return }
            if let plan = await LeadPlans.plan(for: song, handSize: app.progress.settings.handSize), app.leadOffer(plan) != nil { opening = LeadOpening(plan: plan) } else { hasNone = true }
        }
    }
}
