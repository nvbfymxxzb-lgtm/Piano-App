import SwiftUI
import PianoCore

/// One hard part of a song (docs/UX-PLAN.md, "Learn the hard parts first"): what it is, why it is hard, and its steps.
/// Each step opens the existing practice screen (or the rhythm tap) on the step's notes with its hand, mode and speed
/// set, as "Practise bar N" does; there is no second player. A step's tick follows `HardParts.credit` (docs/GRADING.md,
/// "Learn the hard parts first"): a pass of its bars, hand and mode, at its speed, or slower down to 50% as "done at N%".
struct HardPartView: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let plan: HardPartsPlan
    let part: HardPart
    /// The step opened, at the speed chosen for it.
    @State private var opened: HardPartStageTarget?
    /// The speed chosen for each in-time step (its own speed until the player picks a slower one).
    @State private var speeds: [String: Int] = [:]
    /// The part's own little piece, for chord and jump steps: worked out once, when the page opens.
    @State private var drill: SongEntry?

    private var done: Set<String> { app.progress.hardPartsDone[song.id] ?? [] }
    private var index: Int { (plan.parts.firstIndex { $0.id == part.id } ?? 0) + 1 }

    var body: some View {
        let next = HardParts.nextStage(part, done: done)
        List {
            Section { header }
            Section {
                ForEach(Array(part.stages.enumerated()), id: \.element.id) { i, stage in
                    stageRow(stage, number: i + 1, isNext: stage.id == next?.id)
                }
            } header: {
                Text("Steps").font(.headline).foregroundStyle(Color.ink).textCase(nil)
            }
            if let drill, part.stages.contains(where: { $0.source == .drill }) {
                Section {
                    // One staff, the part's hand only, with its finger numbers: what the drill's steps play.
                    NotationSnippet(xml: MusicXMLWriter.write(drill.score, singleStaff: true, showTempo: false,
                                                              clef: part.hand == .left ? "bass" : "treble"),
                                    height: 200)
                        .frame(maxWidth: .infinity)
                    Text(part.kind == .jump ? "What \"Land it\" plays: the two places in turn, as half notes."
                                            : "What steps 1 and 2 play: the chord four times, then the change, as half notes.")
                        .font(.footnote).foregroundStyle(Color.readableSecondary)
                }
            }
            if let next {
                Section {
                    Button { open(next) } label: {
                        Text("Start step \((part.stages.firstIndex(of: next) ?? 0) + 1): \(next.title)")
                            .font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .primaryButton()
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                }
            }
        }
        .paperPage()
        .navigationTitle("Hard parts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .task(id: part.id) {
            guard drill == nil else { return }
            let part = self.part, song = self.song
            drill = await Task.detached(priority: .userInitiated) { HardParts.drillEntry(for: part, in: song) }.value
        }
        .navigationDestination(item: $opened) { target in
            HardPartStageScreen(song: song, part: part, stage: target.stage, tempoPercent: target.tempoPercent, drill: drill)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Part \(index) of \(plan.parts.count) · \(HardPartsWords.kindWord(part.kind))")
                .font(.caption.weight(.semibold)).foregroundStyle(Color.readableSecondary).textCase(.uppercase)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(part.title.barsTogether).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                DraftTag()
                InfoButton(info: HardPartsWords.draftInfo)
            }
            whereLine.font(.subheadline)
            if part.kind == .chord, let keys = part.keys.first {
                keysBox(keys, caption: HardPartsWords.keysSentence(keys) + " (1 is the thumb)")
            } else if part.kind == .jump, part.keys.count == 2 {
                keysBox(part.keys[0] + part.keys[1], caption: "From \(HardPartsWords.keysSentence(part.keys[0])) to \(HardPartsWords.keysSentence(part.keys[1]))")
            }
            Text(part.why.barsTogether).font(.body).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }

    /// The hand in its colour, then where the part is.
    private var whereLine: Text {
        let hand = part.hand == .left ? "Left hand" : part.hand == .right ? "Right hand" : "Both hands"
        let place = part.kind == .join ? "the phrases that hold the hard parts" : HardParts.barsText(part.first, part.last, in: song.score)
        return Text(hand).fontWeight(.semibold).foregroundColor(Color.hand(part.hand))
            + Text(" · \(place)".barsTogether).foregroundColor(Color.readableSecondary)
    }

    private func keysBox(_ keys: [DrillKey], caption: String) -> some View {
        VStack(spacing: 6) {
            // As large as fits: narrower keys at one-third width.
            ViewThatFits(in: .horizontal) {
                KeysPicture(keys: keys, hand: part.hand == .left ? .left : .right, whiteWidth: 40, height: 130, fingerSize: 22)
                KeysPicture(keys: keys, hand: part.hand == .left ? .left : .right, whiteWidth: 26, height: 96, fingerSize: 18)
                KeysPicture(keys: keys, hand: part.hand == .left ? .left : .right, whiteWidth: 18, height: 70, fingerSize: 14)
            }
            .frame(maxWidth: .infinity)
            Text(caption).font(.footnote).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
    }

    @ViewBuilder private func stageRow(_ stage: HardPartStage, number: Int, isNext: Bool) -> some View {
        let credit = HardParts.stageCredit(stage, done: done)
        HStack(alignment: .top, spacing: 14) {
            StageNumber(number: number, credit: credit, isNext: isNext)
            VStack(alignment: .leading, spacing: 3) {
                Text(stage.title).font(.headline)
                Text(stage.detail).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                Text(HardPartsWords.stageLine(stage, credit: credit)).font(.footnote).foregroundStyle(Color.readableSecondary)
                if stage.mode == .rhythm { speedPicker(stage) }
            }
            Spacer(minLength: 8)
            // A fixed-size button of its own drawing: inside a list row the bordered style stretched to the row's height
            // and dropped its word (cloud screenshot 57d, 15 December).
            Button { open(stage) } label: {
                HStack(spacing: 6) {
                    Image(systemName: stage.kind == .tap ? "hand.tap" : "play.fill")
                    Text(stage.kind == .tap ? "Tap" : "Play")
                }
                .font(.headline)
                .foregroundStyle(Color.brand)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(Color.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
            }
            .buttonStyle(.borderless)
            .fixedSize()
            .accessibilityLabel("\(stage.kind == .tap ? "Tap" : "Play"): \(stage.title)")
        }
        .padding(.vertical, 6)
    }

    /// The owner's "option to go slower": the step's own speed, or slower in steps of 10 down to 50%.
    private func speedPicker(_ stage: HardPartStage) -> some View {
        let choices = [stage.tempoPercent] + stride(from: stage.tempoPercent - 10, through: HardParts.slowestTick, by: -10).map { $0 }
        let chosen = Binding(get: { speeds[stage.id] ?? stage.tempoPercent }, set: { speeds[stage.id] = $0 })
        return Picker("Speed", selection: chosen) {
            ForEach(choices, id: \.self) { p in
                Text(p == 100 ? "Full speed" : "\(p)%\(p == stage.tempoPercent ? "" : ", slower")").tag(p)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .padding(.leading, -12)
        .accessibilityHint("A slower pass still ticks the step, as done at that speed.")
    }

    private func open(_ stage: HardPartStage) {
        opened = HardPartStageTarget(stage: stage, tempoPercent: speeds[stage.id] ?? stage.tempoPercent)
    }
}

struct HardPartStageTarget: Hashable {
    let stage: HardPartStage
    let tempoPercent: Int
}

/// A step's number in a ring: a tick when done, blue when it is next.
struct StageNumber: View {
    let number: Int
    let credit: HardPartCredit?
    let isNext: Bool

    var body: some View {
        ZStack {
            Circle().fill(credit != nil ? Color.correct : Color.clear)
            Circle().stroke(credit != nil ? Color.correct : (isNext ? Color.brand : Color.readableSecondary.opacity(0.5)), lineWidth: 2.5)
            if credit != nil {
                Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(Color.white)
            } else {
                Text("\(number)").font(.subheadline.weight(.bold)).foregroundStyle(isNext ? Color.brand : Color.readableSecondary)
            }
        }
        .frame(width: 34, height: 34)
        .accessibilityLabel(credit != nil ? "Step \(number), done" : "Step \(number)")
    }
}

/// A step on the screen it is practised on: the practice screen on the piece or the part's drill, or the rhythm tap.
/// Played as an exercise (like a "New in this piece" spot before): no run, step, review or skill of the song is saved;
/// only the step's tick (`AppProgress.markHardPartStage`).
struct HardPartStageScreen: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let part: HardPart
    let stage: HardPartStage
    let tempoPercent: Int
    /// What the step is played on: the piece, or the part's drill (worked out once, when the screen is first made).
    @State private var entry: SongEntry?

    init(song: SongEntry, part: HardPart, stage: HardPartStage, tempoPercent: Int, drill: SongEntry?) {
        self.song = song; self.part = part; self.stage = stage; self.tempoPercent = tempoPercent
        let made: SongEntry? = stage.kind == .tap ? nil
            : stage.source == .piece ? song : (drill ?? HardParts.drillEntry(for: part, in: song))
        _entry = State(initialValue: made)
    }

    var body: some View {
        if stage.kind == .tap {
            RhythmTapView(song: song, first: stage.first, last: stage.last, hand: stage.hand, tempoPercent: tempoPercent) { report in
                record(HardParts.creditTap(stage, report: report, tempoPercent: tempoPercent), report: report)
            }
        } else if let entry {
            PracticeView(app: app, song: entry,
                         step: LearningStep(id: "hardpart.\(stage.id)", kind: .phrase, title: "\(part.title): \(stage.title)",
                                            detail: stage.detail, firstMeasure: stage.first, lastMeasure: stage.last,
                                            hand: stage.hand, mode: stage.mode, tempoPercent: tempoPercent),
                         onExerciseFinished: { report, _, spec in
                             record(HardParts.credit(stage, part: part, song: song, report: report, spec: spec), report: report)
                         })
        }
    }

    /// Saves the step's tick (keeping the best) and, for the cloud build's scripted runs, what was saved.
    private func record(_ credit: HardPartCredit?, report: AttemptReport) {
        if let credit { app.progress.markHardPartStage(songId: song.id, stage: stage, credit: credit) }
        guard let script = LaunchScreen.autoPlay else { return }
        let creditWord: String
        switch credit {
        case .full?: creditWord = "full"
        case .slower(let p)?: creditWord = "slower \(p)"
        case nil: creditWord = "none"
        }
        app.writeAutoPlayResult(["script": script, "result": report.result.rawValue, "credit": creditWord,
                                 "hardPartsDone": (app.progress.hardPartsDone[song.id] ?? []).sorted(),
                                 "attempts": app.songProgress(song.id).attempts, "songsSaved": app.progress.songs.count])
    }
}

/// Opens one part directly, for the cloud build's screenshots and scripted runs (`-uiScreen hardpart:<song>@<n>`, and
/// `hardpart:<song>@<n>#<step>` straight on a step): works the plan out first, off the main thread.
struct HardPartLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let partNumber: Int
    let stageName: String?
    @State private var plan: HardPartsPlan?

    var body: some View {
        Group {
            if let plan, plan.parts.indices.contains(partNumber - 1) {
                let part = plan.parts[partNumber - 1]
                if let stageName, let stage = part.stages.first(where: { $0.id.hasSuffix("#" + stageName) }) {
                    HardPartStageScreen(song: song, part: part, stage: stage, tempoPercent: stage.tempoPercent, drill: nil)
                } else {
                    HardPartView(song: song, plan: plan, part: part)
                }
            } else {
                ProgressView()
            }
        }
        .task {
            let song = self.song, handSize = app.progress.settings.handSize
            let familiar = HardParts.familiarChords(progress: app.progress, except: song.id)
            plan = await Task.detached(priority: .userInitiated) { HardParts.plan(for: song, familiarChords: familiar, handSize: handSize) }.value
        }
    }
}

extension HardPartsWords {
    static func kindWord(_ kind: HardPart.Kind) -> String {
        switch kind {
        case .chord: return "chord"
        case .jump: return "hand jump"
        case .rhythm: return "rhythm"
        case .passage: return "hardest bars"
        case .join: return "putting it together"
        }
    }

    /// "Wait for me · about 1 min", "In time · full speed · about 1 min · done at 80%".
    static func stageLine(_ stage: HardPartStage, credit: HardPartCredit?) -> String {
        var parts: [String] = []
        switch (stage.kind, stage.mode) {
        case (.tap, _): parts.append("Tap · \(stage.tempoPercent)%")
        case (_, .wait): parts.append("Wait for me")
        default: parts.append(stage.tempoPercent == 100 ? "In time · full speed" : "In time · \(stage.tempoPercent)%")
        }
        parts.append("about \(stage.minutes) min")
        switch credit {
        case .full?: parts.append("done")
        case .slower(let p)?: parts.append("done at \(p)%")
        case nil: break
        }
        return parts.joined(separator: " · ")
    }
}
