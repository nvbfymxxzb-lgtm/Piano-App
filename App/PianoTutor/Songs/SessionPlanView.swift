import SwiftUI
import PianoCore

/// Today's lesson (docs/design/practice-pages, design A): the piece, its bars to work on as music, one large button, and
/// the steps. The plan is frozen when the learner chooses a goal. Each exercise owns a fresh MIDI session.
struct SessionPlanView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var length: SessionPlan.Length
    @State private var goalId: String
    @State private var lesson: GuidedLesson?
    @State private var playing: Exercise?
    @State private var pending: SessionPlan.Item?
    @State private var finished: SessionRecord?
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Measured from the page itself (as on the Songs page); the common width until then.
    @State private var pageWidth: CGFloat = 820
    @State private var music = PlanMusicCache()
    /// Why the Songs page suggested this piece; nil for a piece chosen here.
    private let suggested: (songId: String, reason: String)?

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
        PlanForPictures.opening()
        _length = State(initialValue: PlanForPictures.length ?? length)
        _goalId = State(initialValue: goalId)
        suggested = nil
    }

    init(today: TodayLesson) {
        _length = State(initialValue: today.plan.length)
        _goalId = State(initialValue: today.id)
        _lesson = State(initialValue: GuidedLesson(plan: today.plan))
        suggested = (today.id, today.reason)
    }

    private var narrow: Bool { pageWidth < 600 }
    /// The 13-inch iPad is 1032 points wide held upright; the 11-inch is 1180 or more held sideways.
    private var sideways: Bool { pageWidth > 1100 && !typeSize.isAccessibilitySize }
    private var edge: CGFloat { narrow ? Space.l : Space.xl }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if let lesson { page(lesson) }
                }
                .padding(.horizontal, edge)
                .padding(.vertical, Space.m)
                .frame(maxWidth: 1240)
                .frame(maxWidth: .infinity)
            }
            .background(CardStyle.page)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
            .navigationTitle(lesson?.canReflect == true ? "Lesson recap" : "Today’s lesson")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(finished == nil ? "Leave" : "Done") { leave() }
                }
            }
            .onAppear {
                if lesson == nil { rebuild() }
                PlanForPictures.apply(to: &lesson)
            }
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

    // MARK: The page

    @ViewBuilder private func page(_ lesson: GuidedLesson) -> some View {
        if sideways {
            HStack(alignment: .top, spacing: Space.xl) {
                mainCard(lesson).frame(width: mainWidth)
                VStack(alignment: .leading, spacing: Space.m) { steps(lesson) }.frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                mainCard(lesson)
                steps(lesson).padding(.top, Space.s)
            }
        }
    }

    /// The large card's width: a little over half of a page held sideways, as drawn.
    private var mainWidth: CGFloat {
        let room = min(pageWidth, 1240) - 2 * edge
        return sideways ? min(660, (room * 0.55).rounded()) : room
    }

    private func mainCard(_ lesson: GuidedLesson) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if lesson.canReflect { recap(lesson) } else { piece(lesson) }
        }
        .pageCard(padding: narrow ? Space.l : 20)
    }

    /// The piece and its bars, as words and as music, then the one large button and the time.
    @ViewBuilder private func piece(_ lesson: GuidedLesson) -> some View {
        let goal = app.song(goalId), focus = lesson.steps.first { $0.kind == .focus }?.step
        let small = narrow || typeSize.isAccessibilitySize
        HStack(alignment: small ? .top : .center, spacing: Space.l) {
            if let goal { SongCover(song: goal, size: narrow ? 64 : 92).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(goal?.title ?? "Goal for today").font(.serifTitle(narrow ? .title : .largeTitle)).foregroundStyle(Color.ink)
                if let goal, let focus { Text(PlanWords.passage(focus, in: goal.score)).font(.title2.weight(.semibold)).foregroundStyle(Color.ink) }
                if !small, let reason { Text(reason).foregroundStyle(Color.readableSecondary) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if !small { changeSong }
        }
        if small { changeSong }
        if let goal, let focus {
            PlanMusicPanel(music: music.music(focus, of: goal, handSize: app.progress.settings.handSize, width: Double(mainWidth) - (narrow ? 34 : 42),
                                              narrow: narrow, text: typeSize),
                           height: PlanMusicCache.height(focus, narrow: narrow, text: typeSize))
        }
        if small, let reason {
            Text(reason).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
        if let next = lesson.next {
            let begun = lesson.attemptedCount > 0 || !lesson.skipped.isEmpty
            Button { start(next) } label: {
                HStack(spacing: Space.l) {
                    Image(systemName: "play.fill").font(.title).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(begun ? "Continue" : "Start the lesson").font(.title2.weight(.semibold))
                        Text(PlanWords.upNext(next, in: lesson)).font(.body)
                    }
                    .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 62)
            }
            .primaryButton()
        } else if !lesson.steps.isEmpty {
            Text("All steps skipped. No lesson was saved.").font(.headline)
            Button { rebuild() } label: { WideButtonLabel(title: "Start over", symbol: "arrow.counterclockwise", filled: true) }.primaryButton()
        } else {
            Text("Choose a song to start a lesson.").font(.headline)
        }
        if lesson.attemptedCount == 0 {
            let layout = narrow || typeSize >= .accessibility2 ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.l))
            layout {
                Text("Time you have").foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                WideChoice("Time you have", selection: $length, options: SessionPlan.Length.allCases.map { ($0, "\($0.rawValue) min") })
            }
        } else if lesson.next != nil {
            let left = PlanWords.minutesLeft(in: lesson)
            Text("About \(left) minute\(left == 1 ? "" : "s") left").foregroundStyle(Color.readableSecondary)
                .frame(maxWidth: .infinity)
        }
    }

    /// Why this piece today, or for a piece chosen here, what its passage is about (the step's first sentence).
    private var reason: String? {
        if let suggested, suggested.songId == goalId { return suggested.reason }
        guard let detail = lesson?.steps.first(where: { $0.kind == .focus })?.detail, !detail.isEmpty else { return nil }
        return detail.range(of: ". ").map { String(detail[..<$0.lowerBound]) + "." } ?? detail
    }

    private var changeSong: some View {
        Menu {
            Picker("Goal for today", selection: $goalId) {
                ForEach(app.songs) { song in Text("\(song.title) (level \(song.level))").tag(song.id) }
            }
        } label: {
            HStack(spacing: 6) {
                Text("Change song").font(.headline)
                Image(systemName: "chevron.up.chevron.down").font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.brand)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .fixedSize()
        .disabled(finished != nil)
        .accessibilityLabel("Change song")
        .accessibilityHint("Starts a new plan with the song you choose.")
    }

    @ViewBuilder private func recap(_ lesson: GuidedLesson) -> some View {
        if let record = finished ?? lesson.recordForHistory() {
            let focus = lesson.steps.first { $0.kind == .focus }?.step, passed = record.checkPassed ?? record.focusPassed
            HStack(alignment: .center, spacing: Space.l) {
                if passed == true {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Color.correct).accessibilityHidden(true)
                } else if let song = app.song(goalId), !narrow {
                    SongCover(song: song, size: 72).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(result(record, lesson)).font(.serifTitle(narrow ? .title2 : .title)).foregroundStyle(Color.ink)
                    if let song = app.song(goalId) {
                        Text(focus.map { "\(song.title) · \(PlanWords.passage($0, in: song.score))" } ?? song.title)
                            .font(.title3).foregroundStyle(Color.readableSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            Divider()
            if let reflection = record.reflection {
                Text("You chose “\(reflection.title)”.").font(.title3).foregroundStyle(Color.readableSecondary)
            } else {
                Text("How did it go?").font(.title2.weight(.semibold)).foregroundStyle(Color.ink)
                let layout = narrow || typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.m)) : AnyLayout(HStackLayout(spacing: Space.m))
                layout { ratings }
            }
            Text(record.nextAction).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func result(_ record: SessionRecord, _ lesson: GuidedLesson) -> String {
        if let passed = record.checkPassed {
            return passed ? "You passed the check without help." : "The check without help needs another try."
        }
        if let passed = record.focusPassed {
            return passed ? "You passed the focus passage." : "You worked on the focus passage."
        }
        return "You finished \(lesson.completedCount) of \(lesson.steps.count) steps."
    }

    private var ratings: some View {
        ForEach(SessionReflection.allCases, id: \.self) { rating in
            Button { save(rating) } label: {
                Text(rating.title).font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 50)
            }
            .secondaryButton()
        }
    }

    // MARK: The steps

    @ViewBuilder private func steps(_ lesson: GuidedLesson) -> some View {
        let count = lesson.steps.count, begun = lesson.attemptedCount > 0
        if count > 0 {
            SideBySideOrUnder(spacing: Space.m, lineSpacing: 2) {
                Text(lesson.canReflect ? "What you did" : "The steps").font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(begun ? "\(lesson.attemptedCount) of \(count) practised" : "\(length.rawValue) minutes in all")
                    .foregroundStyle(Color.readableSecondary)
                    .padding(.top, 5)
            }
            if sideways || narrow || typeSize >= .xxLarge {
                CardRows(lesson.steps) { item in stepButton(item, lesson, tile: false) }
                    .padding(.horizontal, narrow ? 14 : 20)
                    .padding(.vertical, Space.xs)
                    .pageCard(padding: 0)
            } else {
                HStack(spacing: Space.m) { ForEach(lesson.steps) { item in stepButton(item, lesson, tile: true) } }
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(lesson.steps.filter { uncounted($0, lesson) != nil }) { item in
                Text("Step \((lesson.steps.firstIndex(of: item) ?? 0) + 1): \(uncounted(item, lesson) ?? "")")
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Space.xs)
            }
            if !lesson.canReflect {
                Text("Play at your own pace. Tap any step to start there. For hands-free repeats, choose In time and open Loop during Focus.")
                    .foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Space.xs)
            }
        }
    }

    /// Why a step's run did not count, in full.
    private func uncounted(_ item: SessionPlan.Item, _ lesson: GuidedLesson) -> String? {
        guard !lesson.skipped.contains(item.id), let outcome = lesson.outcomes[item.id],
              outcome == .notGraded || outcome == .differentTask else { return nil }
        return Self.outcomeText(outcome, check: item.kind == .check)
    }

    /// One step, as a tile or a row: the whole of it is the button.
    @ViewBuilder private func stepButton(_ item: SessionPlan.Item, _ lesson: GuidedLesson, tile: Bool) -> some View {
        if let id = item.songId, let song = app.song(id) {
            let words = PlanWords(item, song: song), number = (lesson.steps.firstIndex(of: item) ?? 0) + 1
            let status = status(item, lesson), next = item == lesson.next
            Button { start(item) } label: {
                Group {
                    if tile {
                        PlanStepTile(number: number, minutes: item.minutes, words: words, status: status, isNext: next)
                    } else {
                        PlanStepRow(number: number, minutes: item.minutes, words: words, status: status, isNext: next)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(finished != nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(number) of \(lesson.steps.count). \(words.stage): \(words.heading). \(words.line). \(item.minutes) minute\(item.minutes == 1 ? "" : "s").")
            .accessibilityValue(status?.text ?? (next ? "Next" : ""))
            .accessibilityHint(status?.repeats == true ? "Plays this step again." : "Starts the lesson at this step.")
            .accessibilityAddTraits(.isButton)
        }
    }

    private func status(_ item: SessionPlan.Item, _ lesson: GuidedLesson) -> PlanStepStatus? {
        if lesson.skipped.contains(item.id) {
            let tried = lesson.attempted(item)
            return PlanStepStatus(text: tried ? "Moved on · try again later" : "Skipped", kind: .other, repeats: tried)
        }
        guard let outcome = lesson.outcomes[item.id] else { return nil }
        switch outcome {
        case .passed: return PlanStepStatus(text: "Passed", kind: .passed, repeats: true)
        case .notYet: return PlanStepStatus(text: Self.outcomeText(outcome, check: item.kind == .check), kind: .notYet, repeats: true)
        // Two words in the step's own place; the whole sentence stands under the steps, where there is room for it.
        case .notGraded: return PlanStepStatus(text: "Not graded", kind: .other, repeats: true)
        case .differentTask: return PlanStepStatus(text: "Not counted", kind: .other, repeats: true)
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

/// How a step went, in the words the plan has always used.
struct PlanStepStatus: Equatable {
    enum Kind { case passed, notYet, other }
    let text: String
    let kind: Kind
    /// Played before: the round sign says "again".
    let repeats: Bool

    var color: Color {
        switch kind {
        case .passed: return .correct
        case .notYet: return .timing
        case .other: return .readableSecondary
        }
    }
}

/// The step's number in a ring, filled for the one that comes next; a green tick once it is passed.
private struct PlanStepMark: View {
    let number: Int
    let status: PlanStepStatus?
    let isNext: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 34

    init(number: Int, status: PlanStepStatus?, isNext: Bool) {
        self.number = number
        self.status = status
        self.isNext = isNext
    }

    var body: some View {
        if status?.kind == .passed {
            Image(systemName: "checkmark.circle.fill").resizable().scaledToFit().frame(width: size, height: size)
                .foregroundStyle(Color.correct)
        } else {
            Text("\(number)").font(.body.weight(.bold))
                .foregroundStyle(isNext ? Color.white : Color.ink)
                .frame(width: size, height: size)
                .background(isNext ? Color.ink : Color.clear, in: Circle())
                .overlay(Circle().strokeBorder(Color.ink, lineWidth: 2))
        }
    }
}

private struct PlanStepTile: View {
    let number: Int
    let minutes: Int
    let words: PlanWords
    let status: PlanStepStatus?
    let isNext: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack {
                PlanStepMark(number: number, status: status, isNext: isNext)
                Spacer(minLength: Space.xs)
                Text("\(minutes) min").fontWeight(.semibold).foregroundStyle(Color.readableSecondary).monospacedDigit()
            }
            .padding(.bottom, Space.s)
            Text(words.stage).fontWeight(.semibold).foregroundStyle(Color.ink)
            Text(words.heading).font(.serifTitle(.title3)).foregroundStyle(Color.ink)
            Text(words.line).foregroundStyle(Color.readableSecondary)
            // A longer word on how it went has the tile's width; "Passed" stands beside the round sign.
            if let status, status.kind != .passed { Text(status.text).fontWeight(.semibold).foregroundStyle(status.color) }
            Spacer(minLength: Space.m)
            HStack {
                RoundSign(symbol: status?.repeats == true ? "arrow.counterclockwise" : "play.fill")
                Spacer(minLength: 0)
                if let status, status.kind == .passed { Text(status.text).fontWeight(.semibold).foregroundStyle(status.color) }
            }
        }
        .multilineTextAlignment(.leading)
        .frame(minHeight: 260, alignment: .top)
        .rowCard()
    }
}

private struct PlanStepRow: View {
    let number: Int
    let minutes: Int
    let words: PlanWords
    let status: PlanStepStatus?
    let isNext: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Space.l) {
            PlanStepMark(number: number, status: status, isNext: isNext)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Text(words.stage).fontWeight(.semibold).foregroundColor(.ink)) · \(minutes) min").foregroundStyle(Color.readableSecondary)
                Text(words.heading).font(.serifTitle(.title3)).foregroundStyle(Color.ink)
                Text(words.line).foregroundStyle(Color.readableSecondary)
                if let status { Text(status.text).fontWeight(.semibold).foregroundStyle(status.color) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            RoundSign(symbol: status?.repeats == true ? "arrow.counterclockwise" : "play.fill")
        }
        .padding(.vertical, 14)
    }
}

/// The last music worked out for the page, so it is cut from the song once, not each time the page is built.
@MainActor
final class PlanMusicCache {
    private var key = ""
    private var last: PlanMusic?

    /// The panel's height is known before the music is, so nothing moves when the music arrives.
    static func height(_ step: LearningStep, narrow: Bool, text: DynamicTypeSize) -> CGFloat {
        let two = step.hand == .both
        return (narrow ? (two ? 164 : 116) : (two ? 256 : 170)) * CGFloat(min(1.25, NotationScale.factor(for: text)))
    }

    func music(_ step: LearningStep, of song: SongEntry, handSize: HandSize, width: Double, narrow: Bool, text: DynamicTypeSize) -> PlanMusic? {
        let height = Double(Self.height(step, narrow: narrow, text: text))
        let now = "\(song.id) \(step.firstMeasure)-\(step.lastMeasure) \(step.hand) \(handSize.rawValue) \(Int(width)) \(Int(height))"
        if now != key {
            key = now
            last = PlanMusic(step, in: song.numberedScore(handSize: handSize), width: width, height: height, zooms: narrow ? 0.6...1.2 : 0.9...1.6)
        }
        return last
    }
}

/// The passage's opening bars in a panel of fixed height. The page shows first: the web view that draws the music is
/// made just after, so opening the lesson does not wait for it, and nothing moves when the music arrives.
private struct PlanMusicPanel: View {
    let music: PlanMusic?
    let height: CGFloat
    @State private var ready = false

    init(music: PlanMusic?, height: CGFloat) {
        self.music = music
        self.height = height
    }

    var body: some View {
        if let music {
            let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    Color.white
                    if ready { PlanMusicDrawing(music: music) }
                }
                .frame(height: height)
                .clipShape(shape)
                .overlay(shape.stroke(Color.ink.opacity(0.12), lineWidth: 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("The music of these bars")
                .accessibilityAddTraits(.isImage)
                if let line = music.cutLine { Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
            .task {
                // The cover has slid up by then: making a web view takes the main thread for a moment.
                try? await Task.sleep(nanoseconds: 350_000_000)
                ready = true
            }
        }
    }
}

private struct PlanMusicDrawing: View {
    @EnvironmentObject private var app: AppModel
    let music: PlanMusic
    @StateObject private var controller = NotationController()

    init(music: PlanMusic) { self.music = music }

    var body: some View {
        NotationView(controller: controller)
            .allowsHitTesting(false)
            .overlay {
                if let problem = controller.errorMessage {
                    Text(problem).font(.subheadline).foregroundStyle(Color.readableSecondary).padding().background(Color.white)
                }
            }
            .onAppear { draw() }
            .onChange(of: music) { _, _ in draw() }
            .onChange(of: controller.isDrawing) { _, drawing in
                if !drawing { PlanForPictures.musicDrawn(controller, app) }
            }
    }

    /// One line, whole: smaller if the bars would wrap or a line stands too tall, which `PlanMusic`'s zoom makes rare. A
    /// line too tall may go below the other floor, or the panel would cut off its finger numbers (Clair de Lune, bars 17,
    /// 21 and 26, in a narrow window).
    private func draw() {
        let floor = max(0.5, music.zoom * 0.7)
        controller.exampleFloor = floor
        controller.load(xml: music.xml, zoom: music.zoom, fitFloor: min(floor, 0.4))
    }
}

/// The cloud build's pictures of the plan: `-uiPlanState half`, `notyet`, `skipped` or `done` shows a lesson that far
/// on, and `-uiPlanLength 5` or `20` one of that length. Nothing is saved. `-uiAutoPlay plan-open` records how long the
/// page and its music took.
@MainActor
enum PlanForPictures {
    private static let openedUs = Clock.nowUs
    private static var shownUs: Int64?

    private static func value(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        return args.firstIndex(of: name).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
    }

    static var length: SessionPlan.Length? { value("-uiPlanLength").flatMap { Int($0) }.flatMap(SessionPlan.Length.init(rawValue:)) }

    static func opening() { _ = openedUs }

    static func apply(to lesson: inout GuidedLesson?) {
        if shownUs == nil { shownUs = Clock.nowUs }
        guard let state = value("-uiPlanState"), var pictured = lesson, pictured.attemptedCount == 0, pictured.skipped.isEmpty else { return }
        func play(_ item: SessionPlan.Item, _ result: AttemptResult) {
            let step = item.step
            let report = AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 8, matchedCount: 8, missedCount: 0, extraCount: 0, wrongCount: 0,
                                       onTimeCount: 8, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
            pictured.record(item, report: report, spec: AttemptSpec(
                songId: item.songId ?? "", firstMeasure: step?.firstMeasure ?? 0, lastMeasure: step?.lastMeasure ?? 0, hand: step?.hand ?? .both,
                mode: step?.mode ?? .wait, tempoPercent: step?.tempoPercent ?? 100, helpLevel: "none"))
        }
        for item in pictured.steps {
            switch (state, item.kind) {
            case ("half", .focus), ("half", .check): break
            case ("notyet", .review): play(item, .fail)
            case ("notyet", .focus): play(item, .fail)
            case ("notyet", .check): play(item, .interrupted)
            case ("skipped", .focus): play(item, .fail); pictured.skip(item)
            case ("skipped", .review): pictured.skip(item)
            case ("skipped", .check): break
            default: play(item, .pass)
            }
        }
        lesson = pictured
    }

    static func musicDrawn(_ controller: NotationController, _ app: AppModel) {
        guard LaunchScreen.autoPlay == "plan-open", let shownUs else { return }
        var result: [String: Any] = ["script": "plan-open", "pageMs": Int((shownUs - openedUs) / 1000), "musicMs": Int((Clock.nowUs - openedUs) / 1000),
                                     "problem": controller.errorMessage ?? ""]
        for (key, value) in controller.lastDrawing ?? [:] { result[key] = value }
        app.writeAutoPlayResult(result)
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
