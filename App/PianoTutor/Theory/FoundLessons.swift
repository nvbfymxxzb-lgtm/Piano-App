import SwiftUI
import PianoCore

private enum LessonSearch { static var finder: LessonFinder? }

extension AppModel {
    /// Made at the first search, and kept: the lessons never change while the app runs.
    var lessonFinder: LessonFinder {
        if let made = LessonSearch.finder { return made }
        let made = LessonFinder(pack: pack, touch: TouchLessons.pack?.lessons ?? [])
        LessonSearch.finder = made
        return made
    }
}

/// What a search for a lesson found, as rows that open it: on the Theory page, and on Songs when no song matches.
struct FoundLessons: View {
    @EnvironmentObject private var app: AppModel
    let found: [LessonFinder.Found]
    @State private var warmUp: WarmUpRung?

    var body: some View {
        CardRows(found) { item in
            switch item {
            case .lesson(let lesson):
                NavigationLink { LessonView(lesson: lesson) } label: { row(item, done: app.progress.lessons[lesson.id]?.completed == true) }.buttonStyle(.plain)
            case .touch(let lesson):
                if let pack = TouchLessons.pack {
                    NavigationLink { TouchLessonView(app: app, pack: pack, lesson: lesson) } label: { row(item, done: app.progress.touch[lesson.id] != nil) }.buttonStyle(.plain)
                }
            case .warmUp(let rung):
                Button { warmUp = rung } label: { row(item, done: app.progress.wholeLesson.isDone(rung), plays: true) }.buttonStyle(.plain)
                    .accessibilityHint("Begins today\u{2019}s lesson with it.")
            }
        }
        .pageCard()
        .fullScreenCover(item: $warmUp) { WholeLessonView(app: app, warmUp: $0) }
    }

    private func row(_ item: LessonFinder.Found, done: Bool, plays: Bool = false) -> some View {
        let line = app.lessonFinder.line(of: item)
        return HStack(spacing: Space.m) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title3)
                .foregroundStyle(done ? Color.correct : Color.secondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.headline).foregroundStyle(Color.ink)
                Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: plays ? "play.circle.fill" : "chevron.right").font(plays ? .title2 : .headline).foregroundStyle(Color.brand).accessibilityHidden(true)
        }
        .padding(.vertical, 10).frame(minHeight: 44).contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title). \(line)\(done ? ". Finished" : "")")
        .accessibilityAddTraits(.isButton)
    }
}
