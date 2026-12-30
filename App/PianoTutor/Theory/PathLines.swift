import SwiftUI
import PianoCore

/// The one path on screen (docs/technique/ONE-PATH.md): one quiet line at the end of a lesson at the piano, and one on a
/// touch lesson. The words and what comes next are the core's (`OnePath`); this opens it.

extension AppModel {
    var path: OnePath { OnePath(pack: pack, touch: TouchLessons.pack?.lessons ?? []) }
}

/// Set where a lesson is opened from the list of the warm-ups: today's lesson is under it, and plays the warm-up itself.
private struct OpenWarmUpKey: EnvironmentKey { static var defaultValue: ((WarmUpRung) -> Void)? { nil } }
extension EnvironmentValues {
    var openWarmUp: ((WarmUpRung) -> Void)? {
        get { self[OpenWarmUpKey.self] }
        set { self[OpenWarmUpKey.self] = newValue }
    }
}

/// The line itself. It takes as many rows as it needs, in a narrow window and with large text.
struct PathLine: View {
    let text: String
    /// Nil where the path ends: words only.
    var open: (() -> Void)?

    var body: some View {
        if let open {
            Button(action: open) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                }
                .foregroundStyle(Color.brand)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Text(text).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// At the end of a lesson: the first thing on the path the learner has not tried yet. Nothing for a lesson of music theory.
struct PathNextLine: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.openWarmUp) private var openWarmUp
    let lesson: Lesson
    /// Keeps the answers of the lesson, before the line leads away from it.
    let keep: () -> Void
    /// Another lesson takes this one's place, so that Back still leads to the list.
    let goOn: (Lesson) -> Void
    /// Worked out when the page opens, and again when the learner comes back to it.
    @State private var line: String?
    @State private var stop: OnePath.Stop?
    @State private var opened: OnePath.Stop?
    @State private var warmUp: WarmUpRung?

    var body: some View {
        Group {
            if let line { PathLine(text: line, open: stop.map { stop in { open(stop) } }) } else { Color.clear.frame(height: 0) }
        }
        .onAppear(perform: look)
        .navigationDestination(item: $opened) { stop in
            switch stop {
            case .touch(let kind):
                if let pack = TouchLessons.pack, let touch = pack.lesson(kind) { TouchLessonView(app: app, pack: pack, lesson: touch, isFromItsLesson: true) }
            case .song(let id): if let song = app.song(id) { SongDetailView(song: song) }
            case .lesson, .warmUp: EmptyView()
            }
        }
        // A warm-up is played in today's lesson, which begins with it, as from the list of the warm-ups.
        .fullScreenCover(item: $warmUp, onDismiss: look) { WholeLessonView(app: app, warmUp: $0) }
    }

    private func look() {
        let path = app.path, tried = app.progress.hasTried
        line = path.line(after: lesson.id, tried: tried)
        stop = path.next(after: lesson.id, tried: tried)
    }

    private func open(_ stop: OnePath.Stop) {
        keep()
        switch stop {
        case .lesson(let id): if let next = app.pack.lesson(id) { goOn(next) }
        case .warmUp(let n):
            guard let rung = WarmUpRung.all.first(where: { $0.number == n }) else { return }
            if let openWarmUp { openWarmUp(rung) } else { warmUp = rung }
        case .touch, .song: opened = stop
        }
    }
}

/// On a touch lesson: the lesson it comes from.
struct PathFromLine: View {
    @EnvironmentObject private var app: AppModel
    let kind: TouchLesson.Kind
    @State private var from: (line: String, lesson: Lesson)?
    @State private var opened: Lesson?

    var body: some View {
        Group {
            if let from { PathLine(text: from.line) { opened = from.lesson } } else { Color.clear.frame(height: 0) }
        }
        .onAppear {
            guard from == nil else { return }
            let path = app.path
            if let id = path.lesson(of: kind), let lesson = app.pack.lesson(id) { from = (path.line(from: id), lesson) }
        }
        .navigationDestination(item: $opened) { LessonView(lesson: $0) }
    }
}
