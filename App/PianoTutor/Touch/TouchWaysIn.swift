import SwiftUI
import PianoCore

/// The touch lessons, on their page under Learn: a card like a unit's, each lesson a row, "Next" on the first not finished.
struct TouchLessonsCard: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        if let pack = TouchLessons.pack {
            let finished = pack.lessons.filter { app.progress.touch[$0.id] != nil }.count
            let nextId = pack.lessons.first { app.progress.touch[$0.id] == nil }?.id
            let line = "\(pack.lessons.count) lessons" + (finished > 0 ? " · \(finished) finished" : "")
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    CardHeading("Touch lessons", line: line) {
                        LessonCover(track: .pianoTechnique, done: finished == pack.lessons.count, size: 52, symbol: "waveform")
                    }
                    ThinProgressBar(fraction: Double(finished) / Double(max(pack.lessons.count, 1)), color: LessonTrackLook(.pianoTechnique).color)
                    Text("Hear two versions, play a few notes, and see a picture of your sound.").font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                CardRows(pack.lessons) { lesson in
                    NavigationLink { TouchLessonView(app: app, pack: pack, lesson: lesson) } label: { row(lesson, isNext: lesson.id == nextId) }.buttonStyle(.plain)
                }
            }
            .pageCard()
        }
    }

    private func row(_ lesson: TouchLesson, isNext: Bool) -> some View {
        let saved = app.progress.touch[lesson.id]
        let times = saved.map { $0.times < 2 ? "Finished once" : "Finished \($0.times) times" }
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: saved != nil ? "checkmark.circle.fill" : (isNext ? "arrow.right.circle.fill" : "circle")).font(.title3)
                .foregroundStyle(saved != nil ? Color.correct : (isNext ? Color.brand : Color.secondary)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if isNext { Text("Next").font(.caption.weight(.semibold)).foregroundStyle(Color.brand) }
                Text(lesson.title).font(.headline)
                Text(lesson.line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                if let times { Text(times).font(.subheadline) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text("\(lesson.minutes) min").font(.subheadline).foregroundStyle(Color.readableSecondary).monospacedDigit()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 3).accessibilityHidden(true)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(isNext ? "Next. " : "")\(lesson.title). \(lesson.line) \(times ?? "Not finished"). \(lesson.minutes) minutes.")
    }
}

/// Under the hint after a clean run, only when the hint is about a touch that has a lesson: "Joined notes, 3 min".
struct TouchOfferButton: View {
    @EnvironmentObject private var app: AppModel
    let kind: TouchLesson.Kind
    let song: SongEntry
    @State private var opened: TouchLesson?

    var body: some View {
        if let pack = TouchLessons.pack, let lesson = pack.lesson(kind) {
            Button { opened = lesson } label: { Label(lesson.offer, systemImage: "waveform").font(.headline).frame(minHeight: 44) }
                .secondaryButton()
                .accessibilityHint("A short lesson in this touch. Nothing of this run changes.")
                // A sheet, as Hear the difference is: the practice screen stays as it is under it.
                .sheet(item: $opened) { lesson in
                    NavigationStack {
                        TouchLessonView(app: app, pack: pack, lesson: lesson, song: song)
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back to the result") { opened = nil } } }
                    }
                    .environmentObject(app)
                }
                .task {
                    guard LaunchScreen.autoPlay == "touch-hint" else { return }
                    // The cloud build's check: the lesson opens and closes, and the practice screen has the piano again.
                    let taken = app.practiceHandler != nil
                    try? await Task.sleep(for: .seconds(1.5)); opened = lesson
                    try? await Task.sleep(for: .seconds(3)); opened = nil
                    try? await Task.sleep(for: .seconds(2))
                    let saved = app.songProgress(song.id)
                    app.writeAutoPlayResult(["script": "touch-hint", "offered": kind.rawValue, "before": taken, "after": app.practiceHandler != nil && app.practiceConnectionHandler != nil,
                                             "gradedRuns": saved.gradedRuns, "passedRuns": saved.passedRuns, "lessonsFinished": app.progress.touch.count])
                }
        }
    }
}
