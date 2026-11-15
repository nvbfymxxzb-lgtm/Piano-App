import SwiftUI
import PianoCore

/// A short passage of a real song inside a lesson (review T11): played in wait or in-time practice, or tapped
/// for rhythm only. Counts as a lesson task: right on the first graded try scores 1, right later scores 0.5.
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
        if let song = app.song(block.songId ?? ""), let m = block.measures, m.count == 2 {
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
                                                    mode: mode == .wait ? .wait : .rhythm, tempoPercent: block.tempoPercent ?? 100)) { report, _ in
                        finished(report)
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
    @State private var events: [PerformanceEvent] = []
    @State private var startUs: Int64 = 0
    @State private var report: AttemptReport?
    @State private var remarks: [RhythmOnly.Remark] = []
    @State private var taps = 0

    private var timeline: PassageTimeline {
        song.score.timeline(passage: song.score.passage(measures: first, last), tempoPercent: tempoPercent)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                NotationSnippet(xml: MusicXMLWriter.write(excerpt, singleStaff: hand != .both, showTempo: false), height: hand == .both ? 250 : 160)
                Text("Tap the rhythm on any key, with the clicks. Count yourself in during the first measure of clicks.")
                    .font(.body)
                if let countIn { Text(countIn).font(.system(size: 56, weight: .bold, design: .rounded)).frame(maxWidth: .infinity) }
                else if running { Text("\(taps) taps").font(.title2.monospacedDigit()).frame(maxWidth: .infinity) }
                if let report {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(report.result == .pass ? (report.isErrorFree ? "Every tap in time." : "In time, with a few slips.") : "Not yet: try it again.",
                              systemImage: report.result == .pass ? "checkmark.circle.fill" : "arrow.counterclockwise.circle")
                            .font(.headline)
                        ForEach(Array(remarks.prefix(6).enumerated()), id: \.offset) { _, r in Text(r.text).font(.subheadline) }
                        if remarks.count > 6 { Text("…and \(remarks.count - 6) more.").font(.subheadline).foregroundStyle(.secondary) }
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                }
                Button(running ? "Stop" : (report == nil ? "Start" : "Try again")) { running ? stop() : start() }
                    .buttonStyle(.borderedProminent).frame(minHeight: 44)
                    .disabled(!app.isPianoConnected)
                if !app.isPianoConnected { Text("Connect the piano first.").foregroundStyle(.orange) }
            }
            .padding(24)
        }
        .navigationTitle("Rhythm only")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { stop() }
    }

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
        report = nil; remarks = []; events = []; taps = 0
        let t = timeline
        guard let firstMeasure = song.score.measures.indices.contains(first) ? song.score.measures[first] : nil else { return }
        let beatUs = t.beatTimesUs.count > 1 ? t.beatTimesUs[1] - t.beatTimesUs[0] : 750_000
        let countBeats = max(2, Int((firstMeasure.time.length / firstMeasure.time.beatLength).doubleValue.rounded()))
        var items: [Sequencer.Item] = []
        for i in 0..<countBeats {
            let number = i + 1
            items.append(.init(timeUs: -Int64(countBeats - i) * beatUs) { countIn = "\(number)"; app.sound.click(accent: number == 1) })
        }
        items.append(.init(timeUs: 0) { countIn = nil })
        for beat in t.beatTimesUs { items.append(.init(timeUs: beat) { app.sound.click(accent: t.downbeatTimesUs.contains(beat)) }) }
        // Listen a little past the end for a late last tap, then grade.
        items.append(.init(timeUs: t.totalUs + 600_000) { finish() })
        let zero = Clock.nowUs + Int64(countBeats) * beatUs + 500_000
        startUs = zero
        running = true
        app.practiceHandler = { message, timeUs in
            guard message.type == .noteOn else { return }
            events.append(PerformanceEvent(seq: Int64(events.count + 1), type: .noteOn, pitch: message.pitch, velocity: message.velocity, timeUs: timeUs - zero))
            taps += 1
        }
        sequencer.start(items: items, startUs: zero)
    }

    private func finish() {
        stop()
        let t = timeline
        let r = RhythmOnly.evaluate(timeline: t, hand: hand, events: events, tolerances: app.tolerances)
        report = r
        remarks = RhythmOnly.remarks(report: r, timeline: RhythmOnly.timeline(t, hand: hand), score: song.score)
        onFinished(r)
    }

    private func stop() {
        sequencer.stop()
        running = false
        countIn = nil
        app.practiceHandler = nil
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
