import SwiftUI
import PianoCore

/// "Teach me this song" opened by `-uiScreen teach:<song>` for the cloud build's pictures and its scripted run. No effect
/// in normal use. `teach:own` is a song made from chords, the making page's own example.
///
/// `teach:<song>` is the page with the lessons; `@again` the same page a day after lesson 1, with its minute from memory.
/// `@2` opens lesson 2, `@1#3` its third step, `@1#3play` that step at the piano, `@1#end` its end.
/// `-uiAutoPlay teach-lesson` goes through the whole lesson; `teach-half` answers half of "From memory".
struct TeachMeLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String
    @State private var song: SongEntry?
    @State private var plan: TeachPlan?

    var body: some View {
        let bits = page.split(separator: "@").map(String.init), rest = (bits.count > 1 ? bits[1] : "").split(separator: "#").map(String.init)
        NavigationStack {
            if let song, let plan {
                if let n = Int(rest.first ?? ""), let lesson = plan.lessons.first(where: { $0.number == n }) {
                    let at = rest.count > 1 ? rest[1] : "1"
                    TeachLessonView(song: song, plan: plan, lesson: lesson, at: at == "end" ? lesson.steps.count : (Int(at.prefix { $0.isNumber }) ?? 1) - 1,
                                    playsAtOnce: at.hasSuffix("play"))
                } else {
                    TeachMePage(song: song)
                }
            } else {
                Color.paper
            }
        }
        .task {
            let id = bits.first ?? ""
            let found = id == "own" ? app.finishChordSong("example", sheet: .example, way: .broken).flatMap { app.song($0) } : app.song(id)
            guard let found, let made = await TeachPlans.plan(for: found, handSize: app.progress.settings.handSize) else { return }
            if rest.first == "again", let first = made.lessons.first {
                var place = TeachPlace(plan: made, progress: TeachProgress(), songSteps: [])
                place.open(first, today: "2000-01-01")
                for step in first.steps { place.finish(step) }
                app.saveTeach(place, found)
                var saved = app.songProgress(found.id)
                saved.completedSteps.formUnion(first.steps.compactMap(\.songStep))
                app.progress.songs[found.id] = saved
            }
            song = found
            plan = made
        }
    }
}
