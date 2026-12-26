import SwiftUI
import PianoCore

/// One lesson, a step at a time (docs/TEACH-ME.md): a card says what to look for, and what is played opens the practice
/// screen. Nothing is locked: the numbers along the top open any step, done or not.
struct TeachLessonView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let song: SongEntry
    let plan: TeachPlan
    @State private var lesson: TeachLesson
    /// The step shown; `lesson.steps.count` is the lesson's end.
    @State private var at: Int
    @State private var opened: Opened?
    @State private var hardParts: HardPartsPlan?
    @StateObject private var ear = TeachEar()
    @State private var playedAtOnce = false

    /// What opens over the lesson.
    enum Opened: Hashable { case step(TeachStep, TeachGuide), hardPart(String), justPlay, byHeart }

    /// A picture of a step at the piano (`TeachMeLaunchScreen`).
    private let playsAtOnce: Bool

    init(song: SongEntry, plan: TeachPlan, lesson: TeachLesson, at: Int, playsAtOnce: Bool = false) {
        self.song = song; self.plan = plan; self.playsAtOnce = playsAtOnce
        _lesson = State(initialValue: lesson)
        _at = State(initialValue: at)
    }

    private var step: TeachStep? { lesson.steps.indices.contains(at) ? lesson.steps[at] : nil }

    var body: some View {
        let place = app.teachPlace(plan, song)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    steps(place)
                    if let step { card(step, place) } else { end(place) }
                    if let step, step.kind != .look, let hard = lesson.hardLine { hardRow(hard) }
                    CardFootnote("Worked out by the app from the notes. Not checked by a teacher.")
                }
                .padding(16)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
                .id("top")
            }
            .background(Color.paper)
            .onChange(of: at) { _, _ in proxy.scrollTo("top", anchor: .top) }
        }
        .navigationTitle(plan.lessons.count > 1 ? "Lesson \(lesson.number) of \(plan.lessons.count)" : "Lesson")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .navigationDestination(item: $opened) { destination($0) }
        .onChange(of: opened) { before, now in
            // Back from the piano: on to the next step when it was passed, else the same card.
            if now == nil, case .step(_, let guide)? = before, guide.isPassed || guide.goesOn { go(to: at + 1) }
        }
        .onAppear { change { $0.open(lesson, today: AppModel.teachToday) } }
        .task { await followScript() }
        .onDisappear { ear.stop(app) }
        .task(id: lesson.hardPart) {
            guard lesson.hardPart != nil, hardParts == nil else { return }
            let song = self.song, handSize = app.progress.settings.handSize
            hardParts = await Task.detached(priority: .utility) { HardParts.plan(for: song, handSize: handSize) }.value
        }
    }

    private func change(_ make: (inout TeachPlace) -> Void) {
        var place = app.teachPlace(plan, song)
        make(&place)
        app.saveTeach(place, song)
    }

    private func go(to n: Int) {
        ear.stop(app)
        at = min(max(0, n), lesson.steps.count)
    }

    /// The next step: straight to the piano when it is one to play.
    private func next(from step: TeachStep) {
        change { $0.finish(step) }
        let n = at + 1
        go(to: n)
        guard lesson.steps.indices.contains(n), ![.look, .turn].contains(lesson.steps[n].kind) else { return }
        play(n)
    }

    // MARK: The steps along the top

    private func steps(_ place: TeachPlace) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lesson.title).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(lesson.steps.enumerated()), id: \.element.id) { i, step in
                        Button { go(to: i) } label: {
                            TeachStepNumber(number: i + 1, isDone: place.isDone(step), isHere: i == at)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Step \(i + 1) of \(lesson.steps.count), \(step.title)\(place.isDone(step) ? ", done" : "")")
                        .accessibilityAddTraits(i == at ? .isSelected : [])
                    }
                }
            }
            if let step {
                (Text("Step \(at + 1) of \(lesson.steps.count) · ").foregroundColor(Color.readableSecondary)
                 + Text(placeLine(step)).fontWeight(.semibold).foregroundColor(Color.hand(step.hand)))
                    .font(.subheadline)
            }
        }
    }

    /// "Left hand, bars 1–4".
    private func placeLine(_ step: TeachStep) -> String {
        let hand = step.hand == .left ? "Left hand" : step.hand == .right ? "Right hand" : "Both hands"
        return "\(hand), \(HardParts.barsText(step.bars.lowerBound, step.bars.upperBound, in: song.score))"
    }

    // MARK: Cards

    @ViewBuilder private func card(_ step: TeachStep, _ place: TeachPlace) -> some View {
        if step.kind == .look, let card = step.card { look(step, card) } else { playing(step, place) }
    }

    private func look(_ step: TeachStep, _ card: TeachCard) -> some View {
        let hand = card.hand ?? lesson.leads
        let strip = card.strip.contains { !$0.isRest } ? TeachStrip(cells: card.strip, hand: hand) : nil
        return VStack(alignment: .leading, spacing: 18) {
            Text(card.title.text).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !card.lines.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(card.lines, id: \.text) { Text($0.text).font(.title3).fixedSize(horizontal: false, vertical: true) }
                }
            }
            if let strip {
                VStack(alignment: .leading, spacing: 8) {
                    // One card for both hands has the left hand's boxes: say so.
                    if card.hand == nil { Text(hand == .left ? "Left hand:" : "Right hand:").font(.subheadline.weight(.semibold)).foregroundStyle(hand.teachColor) }
                    TeachStripOnCard(strip: strip, names: song.barNames, now: ear.current).equatable()
                }
            }
            if !card.shapes.isEmpty { TeachShapes(shapes: card.shapes, hand: hand) }
            if let trick = card.trick {
                (Text("The trick: ").fontWeight(.bold) + Text(trick.text)).font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
            }
            SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                bigButton(at + 1 < lesson.steps.count ? lesson.steps[at + 1].nextTitle : "Next") { next(from: step) }
                Button { ear.isPlaying ? ear.stop(app) : ear.play(step, strip, of: song, on: app) } label: {
                    Label(ear.isPlaying ? "Stop" : "Hear it", systemImage: ear.isPlaying ? "stop.fill" : "ear").font(.title3.weight(.semibold)).frame(minHeight: 50)
                }
                .secondaryButton()
                .accessibilityHint("Plays these bars.")
            }
        }
        .pageCard(padding: 22)
    }

    private func playing(_ step: TeachStep, _ place: TeachPlace) -> some View {
        let done = place.isDone(step)
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(step.title).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(step.how(in: song)).font(.title3).fixedSize(horizontal: false, vertical: true)
                if let line = step.line { Text(line.text).font(.title3).fixedSize(horizontal: false, vertical: true) }
            }
            if step.kind == .turn {
                TeachTurnView(step: step, names: song.barNames) { change { $0.finish(step) } }.id(step.id)
                SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                    if done { bigButton(nextTitle) { next(from: step) } } else { skipButton }
                }
            } else {
                if let strip = plan.strip(for: step, in: lesson) { TeachStripOnCard(strip: strip, names: song.barNames).equatable() }
                if step.kind == .find { TeachShapes(shapes: shapes(of: step), hand: step.hand == .left ? .left : .right) }
                SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                    if done {
                        bigButton(nextTitle) { next(from: step) }
                        Button { play(at) } label: { Label("Play it again", systemImage: "arrow.counterclockwise").font(.title3.weight(.semibold)).frame(minHeight: 50) }
                            .secondaryButton()
                    } else {
                        bigButton("Play it") { play(at) }
                        skipButton
                    }
                }
            }
        }
        .pageCard(padding: 22)
    }

    /// The card with this hand's shapes is the last one before the step.
    private func shapes(of step: TeachStep) -> [TeachShape] {
        lesson.steps.prefix(at).last { $0.card?.hand == (step.hand == .left ? .left : .right) }?.card?.shapes ?? []
    }

    private var nextTitle: String { at + 1 < lesson.steps.count ? lesson.steps[at + 1].nextTitle : "Finish the lesson" }

    private var skipButton: some View {
        Button { go(to: at + 1) } label: { Text("Skip").font(.title3.weight(.semibold)).frame(minWidth: 70, minHeight: 50) }
            .secondaryButton()
            .accessibilityHint("You can come back to it from the numbers above.")
    }

    private func bigButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.title3.weight(.bold)).multilineTextAlignment(.leading).padding(.horizontal, 8).frame(minHeight: 50)
        }
        .primaryButton()
    }

    /// One line that opens the hard part in these bars. It is not taught here as well.
    private func hardRow(_ line: TeachLine) -> some View {
        Button { if let id = lesson.hardPart, hardParts?.parts.contains(where: { $0.id == id }) == true { opened = .hardPart(id) } } label: {
            HStack(spacing: 12) {
                Text(line.text).font(.body).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(hardParts == nil)
        .pageCard()
    }

    // MARK: The end

    private func names(_ steps: [TeachStep]) -> String {
        steps.map { $0.title.prefix(1).lowercased() + $0.title.dropFirst() }.joined(separator: ", ")
    }

    private func end(_ place: TeachPlace) -> some View {
        let left = lesson.steps.filter { !place.isDone($0) }
        let next = plan.lessons.first { $0.number == lesson.number + 1 }
        return VStack(alignment: .leading, spacing: 18) {
            Text(place.isDone(lesson) ? "Lesson \(lesson.number) done" : "The end of lesson \(lesson.number)").font(.serifTitle(.title)).accessibilityAddTraits(.isHeader)
            if !left.isEmpty {
                Text("Not done yet: \(names(left)). The numbers above open them, today or another day.")
                    .font(.title3).fixedSize(horizontal: false, vertical: true)
            }
            if let next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lesson \(next.number): \(next.title)").font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    Text("\(next.summary) About \(next.minutes) min.").font(.title3).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("That was the last lesson. Just play has the whole song with no steps, and By heart takes the music away a few bars at a time.")
                    .font(.title3).fixedSize(horizontal: false, vertical: true)
            }
            SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
                if let next {
                    bigButton("Go on: lesson \(next.number)") {
                        lesson = next
                        at = place.opensAt(next)
                        change { $0.open(next, today: AppModel.teachToday) }
                    }
                    Button { dismiss() } label: { Text("All lessons").font(.title3.weight(.semibold)).frame(minHeight: 50) }.secondaryButton()
                } else {
                    bigButton("Just play") { opened = .justPlay }
                    Button { opened = .byHeart } label: { Text("Learn it by heart").font(.title3.weight(.semibold)).frame(minHeight: 50) }.secondaryButton()
                }
            }
        }
        .pageCard(padding: 22)
    }

    // MARK: At the piano

    private func play(_ n: Int) {
        ear.stop(app)
        let step = lesson.steps[n]
        let guide = TeachGuide(title: "Step \(n + 1) of \(lesson.steps.count) · \(step.title)", strip: plan.strip(for: step, in: lesson), names: song.barNames)
        guide.goOn = { [weak guide] in guide?.goesOn = true; opened = nil }
        opened = .step(step, guide)
    }

    @ViewBuilder private func destination(_ target: Opened) -> some View {
        switch target {
        case .step(let step, let guide): practice(step, guide)
        case .hardPart(let id): if let plan = hardParts, let part = plan.parts.first(where: { $0.id == id }) { HardPartView(song: song, plan: plan, part: part) }
        case .justPlay: PracticeView(app: app, song: song, justPlay: true)
        case .byHeart: PracticeView(app: app, song: song, byHeart: true)
        }
    }

    /// The song's own step earns its tick by the usual rules; anything else is an exercise, and only the lesson knows it
    /// was done.
    @ViewBuilder private func practice(_ step: TeachStep, _ guide: TeachGuide) -> some View {
        if let id = step.songStep {
            if let own = song.steps.first(where: { $0.id == id }) {
                PracticeView(app: app, song: song, step: own, teach: guide, onAttemptCompleted: { report, spec in
                    if report.result == .pass, TaskAssignment(songId: song.id, step: own).isSatisfied(by: spec) { guide.isPassed = true }
                    script(step, report)
                })
            }
        } else if let entry = step.drill.isEmpty ? song : step.drillEntry(in: song) {
            let range = step.drill.isEmpty ? step.bars : 0...max(0, entry.score.measures.count - 1)
            let own = LearningStep(id: "teach.\(step.id)", kind: .phrase, title: step.title, detail: step.how(in: song),
                                   firstMeasure: range.lowerBound, lastMeasure: range.upperBound, hand: step.hand, mode: step.mode, tempoPercent: step.tempoPercent)
            PracticeView(app: app, song: entry, step: own, teach: guide, onExerciseFinished: { report, _, spec in
                if report.result == .pass, TaskAssignment(songId: entry.id, step: own).isSatisfied(by: spec) {
                    guide.isPassed = true
                    change { $0.finish(step) }
                }
                script(step, report)
            })
        }
    }

    // MARK: The cloud build's scripted lesson

    /// What is saved after each step played.
    private func script(_ step: TeachStep, _ report: AttemptReport) { writeScript(step.id, report.result.rawValue) }

    private func writeScript(_ step: String, _ result: String) {
        guard let script = LaunchScreen.autoPlay else { return }
        app.writeAutoPlayResult(["script": script, "lesson": lesson.number, "step": step, "result": result, "lessonDone": app.teachPlace(plan, song).isDone(lesson),
                                 "teachDone": (app.progress.teachMe[song.id]?.done ?? []).sorted(), "teachLesson": app.progress.teachMe[song.id]?.lesson ?? "",
                                 "completedSteps": app.songProgress(song.id).completedSteps.sorted(),
                                 "attempts": app.songProgress(song.id).attempts, "songsSaved": app.progress.songs.count])
    }

    /// Presses each card's big button once a second. It stops while the piano is open and starts again when it closes.
    @MainActor private func followScript() async {
        if playsAtOnce, LaunchScreen.requested != nil, step != nil, opened == nil, !playedAtOnce { playedAtOnce = true; play(at); return }
        guard LaunchScreen.autoPlay == "teach-lesson" else { return }
        while true {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, opened == nil else { return }
            guard let step else { writeScript("end", ""); return }
            let done = app.teachPlace(plan, song).isDone(step)
            if step.kind == .look || done { next(from: step) } else if step.kind != .turn { play(at) }
        }
    }
}

/// A step's number: a tick when done, filled in where the learner is.
struct TeachStepNumber: View {
    let number: Int
    let isDone: Bool
    let isHere: Bool

    var body: some View {
        ZStack {
            Circle().fill(isHere ? Color.brand : isDone ? Color.correct : Color.clear)
            Circle().stroke(isHere ? Color.brand : isDone ? Color.correct : Color.readableSecondary.opacity(0.5), lineWidth: 2)
            if isDone && !isHere {
                Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(Color.white)
            } else {
                Text("\(number)").font(.subheadline.weight(.bold)).foregroundStyle(isHere ? Color.white : Color.readableSecondary)
            }
        }
        .frame(width: 34, height: 34)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// Each shape on a few keys with its fingers, side by side where they fit.
struct TeachShapes: View {
    let shapes: [TeachShape]
    let hand: Hand

    var body: some View {
        SideBySideOrUnder(spacing: 28, lineSpacing: 16) {
            ForEach(shapes, id: \.label) { shape in
                let keys = shape.keys.map { DrillKey(pitch: $0.pitch, finger: $0.finger) }
                VStack(spacing: 6) {
                    Text(shape.label).font(.title3.weight(.bold)).foregroundStyle(hand.teachColor)
                    ViewThatFits(in: .horizontal) {
                        KeysPicture(keys: keys, hand: hand, whiteWidth: shapes.count > 2 ? 26 : 34, height: shapes.count > 2 ? 84 : 110, fingerSize: 20)
                        KeysPicture(keys: keys, hand: hand, whiteWidth: 20, height: 74, fingerSize: 16)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
