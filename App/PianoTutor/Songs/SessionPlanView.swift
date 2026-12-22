import SwiftUI
import PianoCore

/// The plan is frozen when the learner chooses a goal. Each exercise owns a fresh MIDI session.
struct SessionPlanView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var length: SessionPlan.Length
    @State private var goalId: String
    @State private var lesson: GuidedLesson?
    @State private var playing: Exercise?
    @State private var pending: SessionPlan.Item?
    @State private var finished: SessionRecord?

    private struct Exercise: Identifiable {
        let item: SessionPlan.Item
        let song: SongEntry
        let position: Int
        let count: Int
        let minutes: Int
        let began = Date()
        let id = UUID()
    }

    init(length: SessionPlan.Length, goalId: String) {
        _length = State(initialValue: length)
        _goalId = State(initialValue: goalId)
    }

    init(today: TodayLesson) {
        _length = State(initialValue: today.plan.length)
        _goalId = State(initialValue: today.id)
        _lesson = State(initialValue: GuidedLesson(plan: today.plan))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CardStyle.spacing) {
                    if let lesson {
                        if lesson.canReflect { recap(lesson) }
                        else { goalCard }
                        planCard(lesson)
                    }
                }
                .padding(16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(CardStyle.page)
            .navigationTitle(lesson?.canReflect == true ? "Lesson recap" : "Practice plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(finished == nil ? "Leave" : "Done") { leave() }
                }
            }
            .onAppear { if lesson == nil { rebuild() } }
            .onChange(of: length) { _, _ in rebuild() }
            .onChange(of: goalId) { _, _ in
                save(nil)
                rebuild()
            }
            // Allow the old screen to release the shared MIDI handlers before the next one appears.
            .fullScreenCover(item: $playing, onDismiss: openPending) { exercise in
                NavigationStack {
                    practice(exercise)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Plan") { pending = nil; playing = nil }
                            }
                        }
                        .safeAreaInset(edge: .top, spacing: 0) { lessonBar(exercise) }
                }
            }
        }
        .interactiveDismissDisabled(finished == nil && (lesson?.attemptedCount ?? 0) > 0)
    }

    @ViewBuilder private func practice(_ exercise: Exercise) -> some View {
        let item = exercise.item
        if item.kind == .warmUp {
            PracticeView(app: app, song: exercise.song, onExerciseFinished: { report, _, spec in
                record(exercise, report, spec)
            })
        } else {
            let shortReview = item.kind == .review && item.step?.kind == .trouble
            PracticeView(app: app, song: exercise.song, step: item.step, unassisted: item.unassisted,
                         hideHandGuide: item.kind == .check || shortReview, guidedFocus: item.kind == .focus, onAttemptCompleted: { report, spec in
                record(exercise, report, spec)
            })
        }
    }

    private func lessonBar(_ exercise: Exercise) -> some View {
        let item = exercise.item
        let complete = lesson?.completed(item) == true
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Step \(exercise.position) of \(exercise.count) · \(stage(item.kind))")
                    .font(.headline)
                LessonTime(began: exercise.began, minutes: exercise.minutes)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if complete {
                Button { pending = item; playing = nil } label: {
                    Label("Repeat step", systemImage: "arrow.counterclockwise").labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                Button(lesson?.next == nil ? "See recap" : "Continue lesson") {
                    pending = lesson?.next
                    playing = nil
                }
                .buttonStyle(.bordered)
                .frame(minHeight: 44)
            } else {
                Button(lesson?.attempted(item) == true ? "Move on" : "Skip") {
                    lesson?.skip(item)
                    pending = lesson?.next
                    playing = nil
                }
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, 12)
        .background(CardStyle.page)
    }

    private func stage(_ kind: SessionPlan.Kind) -> String {
        switch kind {
        case .review: return "Review"
        case .warmUp: return "Warm-up"
        case .focus: return "Focus"
        case .check: return "Check without help"
        case .reflect: return "Recap"
        }
    }

    /// The goal song with its cover, and the menu to change it.
    private var goalCard: some View {
        let goal = app.song(goalId)
        return VStack(alignment: .leading, spacing: 12) {
            if lesson?.attemptedCount == 0 {
                Picker("Lesson length", selection: $length) {
                    ForEach(SessionPlan.Length.allCases) { value in
                        Text("\(value.rawValue) min").tag(value)
                    }
                }
                .pickerStyle(.segmented)
            }
            CardHeading(goal?.title ?? "Goal for today", line: goal.map { "Goal for today · level \($0.level)" }) {
                if let goal { SongCover(song: goal, size: 52) }
            }
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack {
                    goalNote
                    Spacer(minLength: 8)
                    goalPicker
                }
                VStack(alignment: .leading, spacing: 6) {
                    goalPicker
                    goalNote
                }
            }
        }
        .pageCard()
    }

    private var goalNote: some View {
        Text("Choose a different song to start a new plan.")
            .font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
    }

    private var goalPicker: some View {
        Picker("Goal for today", selection: $goalId) {
            ForEach(app.songs) { song in Text("\(song.title) (level \(song.level))").tag(song.id) }
        }
        .pickerStyle(.menu)
        .disabled(finished != nil)
    }

    private func planCard(_ lesson: GuidedLesson) -> some View {
        let count = lesson.steps.count
        let done = lesson.attemptedCount
        return VStack(alignment: .leading, spacing: 12) {
            if !lesson.canReflect {
                if let next = lesson.next {
                    Button { start(next) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(done == 0 && lesson.skipped.isEmpty
                                  ? "Start my \(length.rawValue)-minute lesson" : "Continue lesson",
                                  systemImage: "play.fill")
                                .font(.title3.bold())
                            Text(next.title).font(.body)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                } else if count > 0 {
                    Text("All steps skipped. No lesson was saved.")
                    Button("Start over") { rebuild() }.buttonStyle(.borderedProminent)
                } else {
                    Text("Choose a song to start a lesson.")
                }
                Text("Play at your own pace. For hands-free repeats, choose In time and open Loop during Focus.")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            Text("\(done) of \(count) practised").font(.headline)
            ThinProgressBar(fraction: Double(done) / Double(max(1, count)), color: .accentColor)
            CardRows(lesson.steps) { item in row(item, lesson) }
        }
        .pageCard()
    }

    private func recap(_ lesson: GuidedLesson) -> some View {
        let song = app.song(goalId)?.title ?? "Your lesson"
        return VStack(alignment: .leading, spacing: 12) {
            CardHeading(song) { CardSymbol(systemName: "music.note", color: Color.accentColor) }
            if let record = finished ?? lesson.recordForHistory() {
                if let passed = record.checkPassed {
                    Text(passed ? "You passed the check without help." : "The check without help needs another try.")
                } else if let passed = record.focusPassed {
                    Text(passed ? "You passed the focus passage." : "You worked on the focus passage.")
                } else {
                    Text("You finished \(lesson.completedCount) of \(lesson.steps.count) steps.")
                }
                if let reflection = record.reflection {
                    Text("You chose “\(reflection.title)”.").foregroundStyle(Color.readableSecondary)
                } else {
                    Text("How did it go?").font(.headline)
                    ViewThatFits(in: .horizontal) {
                        HStack { ratings }
                        VStack(alignment: .leading) { ratings }
                    }
                }
                Text(record.nextAction).font(.headline).fixedSize(horizontal: false, vertical: true)
            }
        }
        .pageCard()
    }

    private var ratings: some View {
        ForEach(SessionReflection.allCases, id: \.self) { rating in
            Button(rating.title) { save(rating) }.buttonStyle(.bordered).controlSize(.large)
        }
    }

    private func row(_ item: SessionPlan.Item, _ lesson: GuidedLesson) -> some View {
        let complete = lesson.outcomes[item.id] == .passed
        return Button { start(item) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: complete ? "checkmark.circle.fill" : icon(item.kind)).font(.title3)
                    .foregroundStyle(complete ? Color.correct : Color.accentColor)
                    .accessibilityLabel(complete ? "Done" : "Not done yet")
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(.headline)
                    if let step = item.step { Text(step.title).font(.subheadline) }
                    if lesson.skipped.contains(item.id) {
                        Text(lesson.attempted(item) ? "Moved on · try again later" : "Skipped").font(.subheadline)
                    } else if let outcome = lesson.outcomes[item.id] {
                        Text(Self.outcomeText(outcome, check: item.kind == .check)).font(.subheadline.weight(.medium))
                    } else {
                        Text(item.detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                }
                Spacer()
                Text("\(item.minutes) min").font(.subheadline).foregroundStyle(Color.readableSecondary).monospacedDigit()
            }
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(finished != nil)
    }

    private func icon(_ kind: SessionPlan.Kind) -> String {
        switch kind {
        case .review: return "moon.stars"
        case .warmUp: return "flame"
        case .focus: return "scope"
        case .check: return "checkmark.seal"
        case .reflect: return "face.smiling"
        }
    }

    private func rebuild() {
        finished = nil
        lesson = GuidedLesson(plan: .make(length: length, goal: app.song(goalId), songs: app.songs, progress: app.progress))
    }

    private func start(_ item: SessionPlan.Item) {
        guard let lesson, let index = lesson.steps.firstIndex(of: item),
              let id = item.songId, let song = app.song(id) else { return }
        pending = nil
        playing = Exercise(item: item, song: item.kind == .warmUp ? WarmUp.entry(for: song) : song,
                           position: index + 1, count: lesson.steps.count, minutes: lesson.minutesIncluding(item))
    }

    private func openPending() {
        if let pending { start(pending) }
    }

    private func record(_ exercise: Exercise, _ report: AttemptReport, _ spec: AttemptSpec) {
        guard playing?.id == exercise.id else { return }
        let outcome = lesson?.record(exercise.item, report: report, spec: spec)
        // The standard result card's Done button dismisses the exercise. Only queue a valid next step.
        pending = outcome == .passed || (outcome == .notYet && exercise.item.kind != .focus) ? lesson?.next : nil
    }

    static func outcomeText(_ outcome: SessionPlan.Item.Outcome, check: Bool) -> String {
        switch outcome {
        case .passed: return check ? "Check passed." : "Passed."
        case .notYet: return check ? "Not this time: that is useful to know." : "Not yet."
        case .notGraded: return "That run was not graded (the piano disconnected, or the passage cannot be checked). Try again."
        case .differentTask: return "That run was a different passage, hand or speed, so it does not count for this item."
        }
    }

    private func save(_ reflection: SessionReflection?) {
        guard finished == nil, let record = lesson?.recordForHistory(reflection: reflection) else { return }
        finished = record
        app.progress.recordSession(record)
    }

    private func leave() {
        save(nil)
        dismiss()
    }
}

/// Update only this label once a minute, never the notation or MIDI clock.
private struct LessonTime: View {
    let began: Date
    let minutes: Int

    var body: some View {
        TimelineView(.periodic(from: began, by: 60)) { tick in
            let left = minutes - max(0, Int(tick.date.timeIntervalSince(began) / 60))
            Text(left > 0 ? "About \(left) min left" : "Take your time")
                .font(.subheadline).monospacedDigit().foregroundStyle(Color.readableSecondary)
        }
    }
}

extension AppModel {
    func todayLesson(_ choice: TodayChoice? = nil) -> TodayLesson? {
        let pick = choice ?? TodayChoice.make(songs: songs, progress: progress, lesson: { self.pack.lesson($0) })
        return TodayLesson.make(choice: pick, songs: songs, progress: progress)
    }
}
