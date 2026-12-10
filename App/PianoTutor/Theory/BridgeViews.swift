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
                            Text(subtitle).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(14).frame(minHeight: 56)
                    .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the passage to play.")
            }
            .sheet(isPresented: $open) { sheet(song, m) }
        }
    }

    private func title(_ song: SongEntry, _ m: [Int]) -> String {
        let a = song.score.measures[m[0]].number, b = song.score.measures[m[1]].number
        let span = a == b ? "measure \(a)" : "measures \(a)–\(b)"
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
                                                    mode: mode == .wait ? .wait : .rhythm, tempoPercent: block.tempoPercent ?? 100)) { report, _, spec in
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
    let onFinished: (AttemptReport) -> Void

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

    private var timeline: PassageTimeline {
        song.score.timeline(passage: song.score.passage(measures: first, last), tempoPercent: tempoPercent)
    }

    var body: some View {
        ScrollView {
            // The music large and in the middle, one large button (UX plan 5.7). The music stays put during a run:
            // everything that changes is below it, and the count-in and tap count share one slot of fixed height,
            // so the Stop button does not move either.
            VStack(spacing: 20) {
                NotationSnippet(xml: MusicXMLWriter.write(excerpt, singleStaff: hand != .both, showTempo: false),
                                height: hand == .both ? 330 : 220, scale: 1.3)
                Text("Tap the rhythm on any key, with the clicks. Count yourself in during the first measure of clicks.")
                    .font(.title3).multilineTextAlignment(.center).frame(maxWidth: 600)
                if running || report == nil {
                    ZStack {
                        if let countIn { Text(countIn).font(.system(size: 56, weight: .bold, design: .rounded)) }
                        else if running { Text("\(taps) taps").font(.title2.monospacedDigit()) }
                        else { Image(systemName: "metronome").font(.system(size: 40)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                    }
                    .frame(height: 72)
                }
                if let report { resultView(report) }
                Button { running ? stop() : start() } label: {
                    // Icon and title drawn white: a Label's icon can take the button's own blue and vanish. Grey when
                    // the button is greyed out (no piano), where white would not show.
                    HStack(spacing: 10) {
                        Image(systemName: running ? "stop.fill" : (report == nil ? "play.fill" : "arrow.counterclockwise"))
                            .accessibilityHidden(true)
                        Text(running ? "Stop" : (report == nil ? "Start" : "Try again"))
                    }
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(canPress ? Color.white : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: 420)
                .disabled(!canPress)
                if !app.isPianoConnected {
                    Label { Text("Connect the piano first.") } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                        .foregroundStyle(.primary)
                }
            }
            .padding(24)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Rhythm only")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if let script = LaunchScreen.autoPlay, script.hasPrefix("tap-") { runAutoPlay(script) } }
        .onDisappear { stop() }
    }

    /// Start needs the piano; Stop always works.
    private var canPress: Bool { app.isPianoConnected || running }

    @ViewBuilder private func resultView(_ report: AttemptReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            switch report.result {
            case .interrupted:
                Label("Stopped: the piano disconnected. This run was not graded and does not count. Reconnect, then start again.",
                      systemImage: "bolt.horizontal.circle").font(.headline)
            case .pass, .fail:
                Label(RhythmTapView.headline(report), systemImage: report.result == .pass ? "checkmark.circle.fill" : "arrow.counterclockwise.circle")
                    .font(.headline)
                Text("\(report.onTimeCount) of \(report.scoredCount) taps on time\(report.mistakeCount > 0 ? ", \(report.mistakeCount) missed or extra" : "").")
                    .font(.subheadline).monospacedDigit()
                ForEach(Array(remarks.prefix(6).enumerated()), id: \.offset) { _, r in Text(r.text).font(.subheadline) }
                if remarks.count > 6 { Text("…and \(remarks.count - 6) more.").font(.subheadline).foregroundStyle(.secondary) }
            case .inconclusive:
                Label("This passage could not be checked.", systemImage: "questionmark.circle").font(.headline)
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    /// Review R9: the wording comes from the core rule, so it is tested.
    static func headline(_ r: AttemptReport) -> String { RhythmOnly.headline(r) }

    /// The passage drawn for the chosen hand only.
    private var excerpt: Score {
        var s = song.score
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
        let t = timeline
        guard let firstMeasure = song.score.measures.indices.contains(first) ? song.score.measures[first] : nil else { return }
        let beatUs = t.beatTimesUs.count > 1 ? t.beatTimesUs[1] - t.beatTimesUs[0] : 750_000
        let countBeats = max(2, Int((firstMeasure.time.length / firstMeasure.time.beatLength).doubleValue.rounded()))
        let mine = life.begin(AttemptSpec(songId: song.id, firstMeasure: first, lastMeasure: last, hand: hand, mode: .rhythm,
                                          tempoPercent: tempoPercent, helpLevel: "rhythmOnly"))
        token = mine
        session = RhythmOnlySession(timeline: t, hand: hand, tolerances: app.tolerances)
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
        app.practiceHandler = { message, timeUs in
            guard life.isCurrent(mine), message.type == .noteOn, let pitch = message.pitch else { return }
            session?.keyDown(pitch: pitch, velocity: message.velocity ?? 64, timeUs: timeUs - zero)
            taps = session?.taps ?? 0
        }
        // The same disconnect rule as in-time practice: record it and stop, interrupted.
        app.practiceConnectionHandler = { connected in
            guard !connected, life.isCurrent(mine), var s = session else { return }
            let r = s.disconnected(timeUs: Clock.nowUs - zero)
            session = s
            conclude(mine, r)
        }
        sequencer.start(items: items, startUs: zero)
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
        app.practiceHandler = nil
        app.practiceConnectionHandler = nil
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
        app.practiceHandler = nil
        app.practiceConnectionHandler = nil
    }

    // MARK: Simulated piano (cloud build checks only)

    /// tap-in-time: every tap on the beat. tap-one-late: one tap 150 ms late. tap-disconnect-half: the piano drops out halfway.
    private func runAutoPlay(_ script: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            start()
            let attacks = RhythmOnly.timeline(timeline, hand: hand).attacks
            let lead = Double(zeroUs - Clock.nowUs) / 1_000_000
            for (i, a) in attacks.enumerated() {
                if script == "tap-disconnect-half" && i >= attacks.count / 2 { break }
                let late = script == "tap-one-late" && i == 3 ? 0.15 : 0
                DispatchQueue.main.asyncAfter(deadline: .now() + lead + Double(a.timeUs) / 1_000_000 + late) {
                    if let on = MIDIDecoder.decode(status: 0x90, data1: 60, data2: 70) { app.receive(on, timeUs: Clock.nowUs) }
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
