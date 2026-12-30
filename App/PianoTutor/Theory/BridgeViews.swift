import SwiftUI
import PianoCore

/// A short passage of a real song inside a lesson (review T11), or a few measures written into the lesson itself (a
/// left-hand pattern): played in wait or in-time practice, or tapped for rhythm only. Counts as a lesson task: right on the first graded try scores 1, right later scores 0.5.
struct PhraseBlockView: View {
    @EnvironmentObject private var app: AppModel
    let block: LessonBlock
    var saved: TaskResult?
    let onResult: (TaskResult) -> Void
    @State private var open = false
    @State private var gradedTries = 0
    @State private var done: TaskResult?

    private var mode: PhraseMode { block.phraseMode ?? .wait }
    private var hand: HandSelection { block.hand ?? .right }

    var body: some View {
        if let song = block.inlineSong ?? app.song(block.songId ?? ""), let m = block.measures, m.count == 2 {
            VStack(alignment: .leading, spacing: 6) {
                if let shown = done ?? saved { SavedAnswerBadge(result: shown) }
                Button { open = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: mode == .rhythmOnly ? "metronome" : "pianokeys").font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title(song, m)).font(.headline).multilineTextAlignment(.leading)
                            Text(subtitle).font(.subheadline).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Color.readableSecondary)
                    }
                    .padding(14).frame(minHeight: 56)
                    // A white card on the lesson's paper page, like the questions (UX plan 8.8).
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Corner.card, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the passage to play.")
            }
            .sheet(isPresented: $open) { sheet(song, m) }
        }
    }

    private func title(_ song: SongEntry, _ m: [Int]) -> String {
        let a = song.score.measures[m[0]].number, b = song.score.measures[m[1]].number
        let span = a == b ? "bar \(a)" : "bars \(a)–\(b)"
        let who = hand == .both ? "both hands" : (hand == .right ? "right hand" : "left hand")
        // A pattern written into the lesson is played whole, so its measures need no numbers.
        if block.notation != nil { return mode == .rhythmOnly ? "Tap the rhythm: \(song.title)" : "Play \(song.title), \(who)" }
        return mode == .rhythmOnly ? "Tap the rhythm: \(song.title), \(span)" : "Play \(song.title), \(span), \(who)"
    }

    private var subtitle: String {
        switch mode {
        case .wait: return "At your own pace: the music waits for each note."
        case .rhythm: return "In time with the metronome, at \(block.tempoPercent ?? 100)% speed."
        case .rhythmOnly: return "Any key, in time, at \(block.tempoPercent ?? 80)% speed. Only the timing is checked."
        }
    }

    @ViewBuilder private func sheet(_ song: SongEntry, _ m: [Int]) -> some View {
        NavigationStack {
            Group {
                if mode == .rhythmOnly {
                    RhythmTapView(song: song, first: m[0], last: m[1], hand: hand, tempoPercent: block.tempoPercent ?? 80) { finished($0) }
                } else {
                    PracticeView(app: app, song: song,
                                 step: LearningStep(id: "lesson-phrase", kind: .phrase, title: title(song, m), detail: subtitle,
                                                    firstMeasure: m[0], lastMeasure: m[1], hand: hand,
                                                    mode: mode == .wait ? .wait : .rhythm, tempoPercent: block.tempoPercent ?? 100),
                                 listenLoudness: ListenLoudness.written(block.loudness, score: song.score, first: m[0], last: m[1])) { report, _, spec in
                        // Review R1: only the assigned passage, hand and mode (at the asked speed or faster) answers the task.
                        let task = TaskAssignment(songId: song.id, firstMeasure: m[0], lastMeasure: m[1], hand: hand,
                                                  mode: mode == .wait ? .wait : .rhythm,
                                                  minTempoPercent: mode == .rhythm ? (block.tempoPercent ?? 100) : 0)
                        if task.isSatisfied(by: spec) { finished(report) }
                    }
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { open = false } } }
        }
    }

    private func finished(_ report: AttemptReport) {
        guard report.result.isGraded else { return }
        gradedTries += 1
        guard report.result == .pass, done == nil else { return }
        let result = TaskResult(score: gradedTries == 1 ? 1 : 0.5, assisted: report.assisted)
        done = result
        onResult(result)
    }
}

/// A passage's music for the notation page, written once: a tap rebuilds the page's words, never this.
@MainActor
private final class PassageMusic {
    private var written: String?
    func xml(_ write: () -> String) -> String {
        if let written { return written }
        let xml = write()
        written = xml
        return xml
    }
}

/// Rhythm-only practice: a count-in, the metronome, and taps on any key. Pitch is ignored (review T11).
/// Uses the same connection-aware recording rule as in-time practice (review R3): a disconnect at any point is
/// recorded and the run is reported as interrupted, never as a pass or a failure.
struct RhythmTapView: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let first: Int
    let last: Int
    let hand: HandSelection
    let tempoPercent: Int
    var exercise: RhythmExercise? = nil
    var nextExercise: (() -> Void)? = nil
    var exerciseInput: Binding<Input> = .constant(.screen)
    var exerciseSlower: Binding<Bool> = .constant(false)
    /// In a lesson, whose hands are on the keys: the count-in comes without a tap on Start.
    var startsByItself = false
    let onFinished: (AttemptReport) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var demonstrating = false
    @State private var ownsPianoInput = false

    enum Input: Hashable { case screen, piano }
    private var usesScreen: Bool { exercise != nil && exerciseInput.wrappedValue == .screen }
    private var speed: Int { exerciseSlower.wrappedValue ? 75 : tempoPercent }

    @State private var sequencer = Sequencer()
    @State private var running = false
    @State private var countIn: String?
    @State private var session: RhythmOnlySession?
    @State private var life = AttemptLifecycle()
    @State private var token = 0
    @State private var zeroUs: Int64 = 0
    @State private var report: AttemptReport?
    @State private var remarks: [RhythmOnly.Remark] = []
    @State private var taps = 0
    @State private var passageMusic = PassageMusic()
    @Environment(\.dynamicTypeSize) private var typeSize

    private var timeline: PassageTimeline {
        song.score.timeline(passage: song.score.passage(measures: first, last), tempoPercent: speed)
    }

    var body: some View {
        Group {
            if let exercise { exercisePage(exercise) } else { passagePage }
        }
        .background(Color.paper)
        .navigationTitle(exercise?.song.title ?? "Rhythm only")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if let script = LaunchScreen.autoPlay, script.hasPrefix("tap-") || inLesson && script.hasPrefix("whole-") { runAutoPlay(script) } }
        .task {
            guard startsByItself else { return }
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled, !running, report == nil, canPress { start() }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { stop() } }
        .onDisappear { stop() }
    }

    /// A passage of a song: in a lesson, on the practice screen, in the hard parts. Always tapped on the piano.
    private var passagePage: some View {
        GeometryReader { page in
        ScrollView {
            // The music large and in the middle, one large button (UX plan 5.7). The music stays put during a run:
            // everything that changes is below it, and the count-in and tap count share one slot of fixed height,
            // so the Stop button does not move either. Centred on the page when it is shorter (UX plan 8.8).
            VStack(spacing: 20) {
                notation
                Text("Tap the rhythm on any key, with the clicks. Count yourself in during the first bar of clicks.")
                    .font(.title3).multilineTextAlignment(.center).frame(maxWidth: 600)
                if running || report == nil {
                    ZStack {
                        if let countIn { Text(countIn).font(.system(size: 56, weight: .bold, design: .rounded)) }
                        else if running { Text("\(taps) taps").font(.title2.monospacedDigit()) }
                        else { Image(systemName: "metronome").font(.system(size: 40)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                    }
                    .frame(height: 72)
                }
                if let report, !running {
                    // After a run: the result as a card like the one after a practice run, with Try again in it.
                    RhythmResultCard(report: report, remarks: remarks, canTryAgain: canPress) { start() }
                        .frame(maxWidth: 640)
                } else {
                    startStopButton
                }
                if !app.isPianoConnected {
                    Label { Text("Connect the piano first.") } icon: { Image(systemName: "cable.connector").foregroundStyle(Color.readableSecondary) }
                        .foregroundStyle(.primary)
                }
            }
            .padding(24)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity, minHeight: page.size.height)
        }
        }
    }

    private var notation: some View {
        NotationSnippet(xml: passageMusic.xml { MusicXMLWriter.write(excerpt, singleStaff: hand != .both, showTempo: false) },
                        height: hand == .both ? 330 : 220, scale: 1.3)
    }

    /// Start before the first run, Stop during one.
    private var startStopButton: some View {
        Button { running ? stop() : start() } label: {
            // Icon and title drawn white: a Label's icon can take the button's own blue and vanish. Grey when
            // the button is greyed out (no piano), where white would not show.
            HStack(spacing: 10) {
                Image(systemName: running ? "stop.fill" : "play.fill")
                    .accessibilityHidden(true)
                Text(running ? "Stop" : "Start")
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(canPress ? Color.white : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .frame(maxWidth: 420)
        .disabled(!canPress)
    }

    /// An exercise as a part of today's lesson, which chose it, its speed and the piano, and goes on by itself after it.
    private var inLesson: Bool { exercise != nil && startsByItself }

    private var canPress: Bool { running || (!demonstrating && (usesScreen || app.isPianoConnected)) }

    // MARK: Rhythm practice's exercise (docs/design/practice-pages)

    /// The rhythm drawn once, at the top, and it stays there: tap dots before a run, what happened to each tap after it.
    /// Under it, before and during a run, the switches, Start (Stop takes its place) and a pad that fills the rest of
    /// the page; after a run, the result. Sideways, the pad and the switches stand beside the rest.
    private func exercisePage(_ exercise: RhythmExercise) -> some View {
        GeometryReader { page in
            let width = page.size.width, narrow = width < 600, sideways = width > 1100
            let edge: CGFloat = narrow ? Space.l : Space.xl
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.l + 2) {
                        RhythmPictureView(exercise.picture, look: .init(stacked: narrow, scale: narrow ? 1.05 : (sideways ? 1.3 : 1.2)),
                                          marks: running ? nil : marks)
                            .equatable()   // a tap redraws only the count of taps
                            .pageCard(padding: narrow ? 10 : 18)
                        if let report, !running {
                            if sideways {
                                HStack(alignment: .top, spacing: Space.xl) {
                                    resultCard(report, exercise, hearsBeside: true)
                                    if !inLesson { VStack(spacing: Space.l) { switches(stacked: true); hearButton }.frame(width: 380) }
                                }
                            } else {
                                resultCard(report, exercise, hearsBeside: false)
                                if !inLesson { switches(stacked: narrow || typeSize.isAccessibilitySize) }
                                if !narrow, !(report.isErrorFree && report.allOnTime) { nextCard(exercise) }
                            }
                        } else if sideways {
                            HStack(alignment: .top, spacing: Space.xl) {
                                VStack(alignment: .leading, spacing: Space.l) {
                                    instruction(exercise)
                                    if !inLesson { switches(stacked: typeSize.isAccessibilitySize) }
                                    startAndHear(stacked: typeSize.isAccessibilitySize)
                                }
                                .frame(maxWidth: .infinity)
                                tapArea(minHeight: 260)
                            }
                        } else {
                            instruction(exercise)
                            if !inLesson { switches(stacked: narrow || typeSize.isAccessibilitySize) }
                            startAndHear(stacked: narrow || typeSize.isAccessibilitySize)
                            tapArea(minHeight: 190)
                        }
                    }
                    .padding(.horizontal, edge)
                    .padding(.vertical, Space.m)
                    .frame(maxWidth: 1180)
                    .frame(maxWidth: .infinity, minHeight: page.size.height, alignment: .top)
                }
                // The page holds still while the pad is tapped, so a tap is never taken for the start of a scroll.
                .scrollDisabled(running && usesScreen)
                .onChange(of: running) { _, now in if now { reader.scrollTo("tap here", anchor: .bottom) } }
                .onChange(of: report == nil) { _, none in if !none { reader.scrollTo("result", anchor: .bottom) } }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !inLesson, let place = RhythmExercise.all.firstIndex(where: { $0.id == exercise.id }) {
                    Text("\(place + 1) of \(RhythmExercise.all.count)").foregroundStyle(Color.readableSecondary)
                        .accessibilityLabel("Exercise \(place + 1) of \(RhythmExercise.all.count)")
                }
            }
        }
    }

    private var marks: [RhythmPicture.Mark]? {
        report.flatMap { RhythmPicture.marks(report: $0, taps: RhythmOnly.timeline(timeline, hand: hand)) }
    }

    private func instruction(_ exercise: RhythmExercise) -> some View {
        Text(exercise.instruction).font(.title2).foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Tap on the iPad or the piano, and the speed.
    private func switches(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: Space.m)) : AnyLayout(HStackLayout(spacing: Space.l))
        return layout {
            named("Tap on") { WideChoice("Tap on", selection: exerciseInput, options: [(Input.screen, "iPad"), (Input.piano, "Piano")]) }
            named("Speed") {
                WideChoice("Speed", selection: exerciseSlower,
                           options: [(true, "\(RhythmExercise.slowBPM) BPM"), (false, "\(RhythmExercise.fullBPM) BPM")])
            }
        }
        .disabled(running || demonstrating)
    }

    private func named(_ name: String, @ViewBuilder _ choice: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                .padding(.leading, Space.xs).accessibilityHidden(true)
            choice()
        }
    }

    private func startAndHear(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: Space.m)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            hearButton
            Button { running ? stop() : start() } label: {
                WideButtonLabel(title: running ? "Stop" : "Start", symbol: running ? "stop.fill" : "play.fill", filled: true)
            }
            .primaryButton()
            .disabled(!canPress)
        }
    }

    private var hearButton: some View {
        Button { demonstrating ? stop() : hearPattern() } label: {
            WideButtonLabel(title: demonstrating ? "Stop example" : "Hear the pattern", symbol: demonstrating ? "stop.fill" : "speaker.wave.2")
        }
        .secondaryButton()
        .disabled(running)
    }

    /// Where to tap: an outline before Start, the app's pale blue while it takes taps. Tapping on the piano, the same
    /// place says so, or offers to connect it.
    private func tapArea(minHeight: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(spacing: Space.m) {
            // The count-in takes the picture's place: one slot of one height, so nothing moves.
            ZStack {
                if running, let countIn {
                    Text(countIn).font(.system(size: 60, weight: .bold, design: .rounded))
                } else {
                    Image(systemName: usesScreen ? "hand.tap" : "pianokeys").font(.system(size: 50)).accessibilityHidden(true)
                }
            }
            .frame(height: 72)
            Text(usesScreen ? (running ? "Tap here" : "You tap here") : "Tap any key on the piano")
                .font(.title2.weight(.semibold))
                .foregroundStyle(running ? Color.brand : Color.ink)
            if running {
                Text(countIn == nil ? "\(taps) tap\(taps == 1 ? "" : "s")" : "After four clicks").font(.title2).monospacedDigit().foregroundStyle(Color.ink)
            } else if usesScreen {
                Text("Press Start. Four clicks count you in.")
            } else if app.isPianoConnected {
                Text("Press Start. Four clicks count you in.")
                Label { Text("Piano connected") } icon: { Image(systemName: "circle.fill").font(.caption2).foregroundStyle(Color.correct) }
            } else {
                connectLink
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(running ? Color.brand : Color.readableSecondary)
        .padding(Space.l)
        .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity)
        .background(running ? Color.brand.opacity(0.15) : Color.clear, in: shape)
        .overlay(shape.stroke(Color.ink.opacity(running ? 0 : 0.16), lineWidth: 2))
        // While it takes taps, VoiceOver finds the pad itself, not the words under it.
        .accessibilityElement(children: running && usesScreen ? .ignore : .contain)
        .accessibilityHidden(running && usesScreen)
        .overlay {
            if usesScreen {
                RhythmTapPad(enabled: running) { receiveTap(pitch: 60, velocity: 64, timeUs: Clock.nowUs, token: token) }
                    .accessibilityHidden(!running)
            }
        }
        .id("tap here")
    }

    private var connectLink: some View {
        NavigationLink { ConnectionView() } label: {
            Label("Connect piano", systemImage: "cable.connector").font(.headline).frame(minHeight: 36)
        }
        .secondaryButton()
    }

    private func resultCard(_ report: AttemptReport, _ exercise: RhythmExercise, hearsBeside: Bool) -> some View {
        let clean = report.isErrorFree && report.allOnTime, next = clean && nextExercise != nil ? RhythmExercise.after(exercise.id) : nil
        return RhythmExerciseResult(report: report, remarks: remarks) {
            if let next, let nextExercise {
                Button(action: nextExercise) { WideButtonLabel(title: "Next: \(next.song.title)", symbol: "arrow.right", symbolLast: true, filled: true) }
                    .primaryButton()
                    .disabled(demonstrating)
                againButton(filled: false).secondaryButton()
            } else if !inLesson || !report.result.isGraded {
                againButton(filled: true).primaryButton()
            }
            if !hearsBeside, !inLesson { hearButton }
            if !usesScreen, !app.isPianoConnected { connectLink }
        }
        .id("result")
    }

    private func againButton(filled: Bool) -> some View {
        Button { start() } label: { WideButtonLabel(title: "Try again", symbol: "arrow.counterclockwise", filled: filled) }
            .disabled(!canPress)
            .accessibilityHint("Counts in and starts the same passage again.")
    }

    /// After a run with a tap out of place: the next exercise, quietly. Try again stays the page's one filled button.
    @ViewBuilder private func nextCard(_ exercise: RhythmExercise) -> some View {
        if let nextExercise, let next = RhythmExercise.after(exercise.id) {
            Button(action: nextExercise) {
                VStack(alignment: .leading, spacing: Space.s) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next exercise").foregroundStyle(Color.readableSecondary)
                            Text(next.song.title).font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                        }
                        Spacer(minLength: 0)
                        RoundSign(symbol: "chevron.right")
                    }
                    RhythmPictureView(next.picture, look: .init(counts: false))
                }
                .pageCard(padding: 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(demonstrating)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Next exercise: \(next.song.title)")
            .accessibilityAddTraits(.isButton)
        }
    }

    private func hearPattern() {
        guard !running, !demonstrating else { return }
        let passage = timeline
        let strikes = RhythmOnly.timeline(passage, hand: hand).attacks
        app.sound.start()
        var items = passage.beatTimesUs.map { beat in
            Sequencer.Item(timeUs: beat, skippableWhenLate: true) {
                app.sound.click(accent: passage.downbeatTimesUs.contains(beat))
            }
        }
        for strike in strikes {
            items.append(.init(timeUs: strike.timeUs, skippableWhenLate: true) {
                app.sound.noteOn(71, velocity: 85)
            })
            items.append(.init(timeUs: strike.timeUs + 90_000) { app.sound.noteOff(71) })
        }
        items.append(.init(timeUs: passage.totalUs) { demonstrating = false })
        demonstrating = true
        sequencer.start(items: items, startUs: Clock.nowUs + 200_000)
    }

    /// Review R9: the wording comes from the core rule, so it is tested.
    static func headline(_ r: AttemptReport) -> String { RhythmOnly.headline(r) }

    /// The passage drawn for the chosen hand only, with the finger numbers the practice page shows for these bars.
    private var excerpt: Score {
        var s = song.numberedScore(handSize: app.progress.settings.handSize)
        let wanted = Set(first...last)
        s.measures = s.measures.filter { wanted.contains($0.index) }
        s.notes = s.notes.filter { wanted.contains($0.measureIndex) && (hand == .both || $0.hand == (hand == .right ? .right : .left)) }
        // Renumber measure indexes so the writer sees a contiguous excerpt.
        let map = Dictionary(uniqueKeysWithValues: s.measures.enumerated().map { ($1.index, $0) })
        s.measures = s.measures.enumerated().map { var m = $1; m.index = $0; return m }
        s.notes = s.notes.map { var n = $0; n.measureIndex = map[n.measureIndex] ?? 0; return n }
        return s
    }

    private func start() {
        stop()
        report = nil; remarks = []; taps = 0
        app.sound.start()
        let t = timeline
        guard let firstMeasure = song.score.measures.indices.contains(first) ? song.score.measures[first] : nil else { return }
        let beatUs = t.beatTimesUs.count > 1 ? t.beatTimesUs[1] - t.beatTimesUs[0] : 750_000
        let countBeats = max(2, Int((firstMeasure.time.length / firstMeasure.time.beatLength).doubleValue.rounded()))
        let mine = life.begin(AttemptSpec(songId: song.id, firstMeasure: first, lastMeasure: last, hand: hand, mode: .rhythm,
                                          tempoPercent: speed, helpLevel: "rhythmOnly"))
        token = mine
        var tolerances = app.tolerances
        // The piano's timing correction accounts for MIDI and the player's connection.
        if usesScreen { tolerances.calibrationOffsetUs = 0 }
        session = RhythmOnlySession(timeline: t, hand: hand, tolerances: tolerances)
        var items: [Sequencer.Item] = []
        for i in 0..<countBeats {
            let number = i + 1
            items.append(.init(timeUs: -Int64(countBeats - i) * beatUs) { countIn = "\(number)"; app.sound.click(accent: number == 1) })
        }
        items.append(.init(timeUs: 0) { countIn = nil })
        for beat in t.beatTimesUs { items.append(.init(timeUs: beat) { app.sound.click(accent: t.downbeatTimesUs.contains(beat)) }) }
        // Listen a little past the end for a late last tap, then grade.
        items.append(.init(timeUs: t.totalUs + 600_000) { if life.isCurrent(mine) { finish(mine) } })
        let zero = Clock.nowUs + Int64(countBeats) * beatUs + 500_000
        zeroUs = zero
        running = true
        if !usesScreen {
            ownsPianoInput = true
            app.practiceHandler = { message, timeUs in
                guard message.type == .noteOn, let pitch = message.pitch else { return }
                receiveTap(pitch: pitch, velocity: message.velocity ?? 64, timeUs: timeUs, token: mine)
            }
            app.practiceConnectionHandler = { connected in
                guard !connected, life.isCurrent(mine), var s = session else { return }
                let r = s.disconnected(timeUs: Clock.nowUs - zero)
                session = s
                conclude(mine, r)
            }
        }
        sequencer.start(items: items, startUs: zero)
    }

    private func receiveTap(pitch: Int, velocity: Int, timeUs: Int64, token: Int) {
        guard running, life.isCurrent(token) else { return }
        session?.keyDown(pitch: pitch, velocity: velocity, timeUs: timeUs - zeroUs)
        taps = session?.taps ?? 0
    }

    private func releasePianoInput() {
        guard ownsPianoInput else { return }
        app.practiceHandler = nil
        app.practiceConnectionHandler = nil
        ownsPianoInput = false
    }

    private func finish(_ mine: Int) {
        guard var s = session else { return }
        let r = s.finish()
        session = s
        conclude(mine, r)
    }

    private func conclude(_ mine: Int, _ r: AttemptReport) {
        guard life.isCurrent(mine), case .complete = life.scoringFinished(mine, report: r, stillSounding: false, now: 0) else { return }
        sequencer.stop()
        running = false
        countIn = nil
        releasePianoInput()
        report = r
        remarks = r.result.isGraded ? RhythmOnly.remarks(report: r, timeline: RhythmOnly.timeline(timeline, hand: hand), score: song.score) : []
        onFinished(r)
        if LaunchScreen.autoPlay?.hasPrefix("tap-") == true {
            app.writeAutoPlayResult(["script": LaunchScreen.autoPlay ?? "", "result": r.result.rawValue, "graded": r.result.isGraded,
                                     "onTime": r.onTimeCount, "scored": r.scoredCount, "headline": r.result == .interrupted ? "interrupted" : RhythmTapView.headline(r)])
        }
    }

    private func stop() {
        life.cancel()
        sequencer.stop()
        running = false
        countIn = nil
        if demonstrating {
            app.sound.noteOff(71)
            demonstrating = false
        }
        releasePianoInput()
    }

    // MARK: Simulated piano (cloud build checks only)

    /// tap-in-time: every tap on the beat. tap-one-late: one tap 150 ms late. tap-screen-pattern and
    /// tap-screen-late: the same two on an exercise's pad. tap-disconnect-half: the piano drops out halfway.
    private func runAutoPlay(_ script: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            start()
            let attacks = RhythmOnly.timeline(timeline, hand: hand).attacks
            let lead = Double(zeroUs - Clock.nowUs) / 1_000_000
            for (i, a) in attacks.enumerated() {
                if script == "tap-disconnect-half" && i >= attacks.count / 2 { break }
                let late = (script == "tap-one-late" || script == "tap-screen-late") && i == 3 ? 0.15 : 0
                DispatchQueue.main.asyncAfter(deadline: .now() + lead + Double(a.timeUs) / 1_000_000 + late) {
                    if script.hasPrefix("tap-screen") {
                        receiveTap(pitch: 60, velocity: 64, timeUs: Clock.nowUs, token: token)
                    } else if let on = MIDIDecoder.decode(status: 0x90, data1: 60, data2: 70) {
                        app.receive(on, timeUs: Clock.nowUs)
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + lead + Double(a.timeUs) / 1_000_000 + late + 0.1) {
                    if let off = MIDIDecoder.decode(status: 0x80, data1: 60, data2: 0) { app.receive(off, timeUs: Clock.nowUs) }
                }
            }
            if script == "tap-disconnect-half", let mid = attacks.dropFirst(attacks.count / 2).first {
                DispatchQueue.main.asyncAfter(deadline: .now() + lead + Double(mid.timeUs) / 1_000_000 - 0.05) { app.connectionChanged(false) }
            }
        }
    }
}

/// The rhythm-tap result as a card (docs/UX-PLAN.md 7.4), in the look of the card after a practice run (`ResultPanel`):
/// the icon and the headline in large type, one line, a big Try again, and the tap-by-tap remarks under Details.
/// Shown only after a run has ended.
struct RhythmResultCard: View {
    let report: AttemptReport
    let remarks: [RhythmOnly.Remark]
    /// False without the piano: Try again is greyed out, and the page says to connect it.
    let canTryAgain: Bool
    let tryAgain: () -> Void
    @State private var showsDetails = false

    private var title: String { RhythmOnly.cardTitle(report) }
    private var line: String { RhythmOnly.cardLine(report) }
    /// One remark is said on the card itself; more go under Details.
    private var onlyRemark: RhythmOnly.Remark? { remarks.count == 1 ? remarks[0] : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: SummaryView.icon(report))
                    .font(.system(size: 36))
                    .foregroundStyle(SummaryView.color(report))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.serifTitle(.title))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            if !line.isEmpty {
                Text(line).font(.title3).foregroundStyle(Color.readableSecondary).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let onlyRemark {
                Label(onlyRemark.text, systemImage: "clock")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: tryAgain) {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.counterclockwise").accessibilityHidden(true)
                    Text("Try again")
                }
                .font(.title2.weight(.bold))
                // Drawn white, as on Start: a Label's icon can take the button's own blue and vanish.
                .foregroundStyle(canTryAgain ? Color.white : Color.secondary)
                .frame(minWidth: 200, minHeight: 56)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canTryAgain)
            .accessibilityHint("Counts in and starts the same passage again.")
            if remarks.count > 1 {
                DisclosureGroup(isExpanded: $showsDetails) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(remarks.enumerated()), id: \.offset) { _, r in
                            Text(r.text).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                } label: {
                    Text("Details, tap by tap").font(.body.weight(.semibold))
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // The practice result card's shape: a plain fill and a hairline, no shadow; white on the paper page (UX plan 8.8).
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Corner.card, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
        .onAppear { Self.announce(report) }
    }

    /// VoiceOver: say the result once the card is on screen.
    static func announce(_ report: AttemptReport) {
        let title = RhythmOnly.cardTitle(report), line = RhythmOnly.cardLine(report)
        let text = line.isEmpty ? "Result: \(title)." : "Result: \(title). \(line)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }
}

/// The result of a Rhythm practice exercise: the same words as the card above, and up to three remarks at once, since
/// the rhythm above it already shows which taps they are about.
struct RhythmExerciseResult<Buttons: View>: View {
    let report: AttemptReport
    let remarks: [RhythmOnly.Remark]
    let buttons: Buttons
    @State private var showsDetails = false
    @ScaledMetric(relativeTo: .body) private var twoButtons: CGFloat = 250

    init(report: AttemptReport, remarks: [RhythmOnly.Remark], @ViewBuilder buttons: () -> Buttons) {
        self.report = report
        self.remarks = remarks
        self.buttons = buttons()
    }

    var body: some View {
        let line = RhythmOnly.cardLine(report)
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(alignment: .top, spacing: Space.l) {
                Image(systemName: report.result == .pass ? "checkmark.circle.fill" : SummaryView.icon(report))
                    .font(.system(size: 48))
                    .foregroundStyle(SummaryView.color(report))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(RhythmOnly.cardTitle(report)).font(.serifTitle(.title)).foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                    if !line.isEmpty { Text(line).font(.title3).foregroundStyle(Color.readableSecondary).monospacedDigit() }
                }
                Spacer(minLength: 0)
            }
            if remarks.count > 3 {
                DisclosureGroup(isExpanded: $showsDetails) { lines.padding(.top, 6) } label: {
                    Text("Details, tap by tap").font(.body.weight(.semibold))
                }
            } else if !remarks.isEmpty {
                lines
            }
            BalancedCards(minWidth: twoButtons, spacing: Space.m) { buttons }
        }
        .fixedSize(horizontal: false, vertical: true)
        .pageCard(padding: 20)
        .onAppear { RhythmResultCard.announce(report) }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            ForEach(Array(remarks.enumerated()), id: \.offset) { _, remark in
                Text(remark.text).font(.body).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The note(s) a staff question is about, drawn as real notation.
struct StaffQuestionPicture: View {
    let notes: [String]
    let clef: String?
    var body: some View {
        NotationSnippet(xml: TheoryScores.staffXML(notes: notes, clef: clef), height: 140)
            .frame(maxWidth: 320)
            .accessibilityLabel("A staff with \(notes.count == 1 ? "one note" : "\(notes.count) notes")")
    }
}
