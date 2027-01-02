import SwiftUI
import PianoCore

/// One group of lessons as a card, on its own page (`UnitPage`): the track's coloured square, the unit's name, "3 lessons · 1 finished" with a
/// thin bar, the unit's summary, then its lessons as rows. Every lesson opens from here, finished or not.
struct UnitCard: View {
    @EnvironmentObject private var app: AppModel
    let unit: Curriculum.Unit
    let nextLessonId: String?

    init(unit: Curriculum.Unit, nextLessonId: String?) {
        self.unit = unit
        self.nextLessonId = nextLessonId
    }

    var body: some View {
        let look = LessonTrackLook(unit.track)
        let overview = app.pack.overview(of: unit) { app.progress.lessons[$0]?.completed == true }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                CardHeading(unit.title, line: overview.line) {
                    LessonCover(track: unit.track, done: overview.count > 0 && overview.finished == overview.count, size: 52,
                                symbol: LessonTrackLook.symbol(unitTitle: unit.title, track: unit.track))
                }
                ThinProgressBar(fraction: overview.fraction, color: look.color)
                Text(unit.summary).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(unit.title). \(overview.line.replacingOccurrences(of: " · ", with: ", ")). \(unit.summary)")
            .accessibilityAddTraits(.isHeader)
            CardRows(unit.lessons) { lesson in
                NavigationLink { LessonView(lesson: lesson) } label: {
                    LessonRow(lesson: lesson, isNext: lesson.id == nextLessonId)
                }
                .buttonStyle(.plain)
            }
        }
        .pageCard()
    }
}
