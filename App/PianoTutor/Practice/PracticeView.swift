import SwiftUI
import PianoCore

struct PracticeView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var model: PracticeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showLoop = false
    @State private var showResultDetails = false
    private let showsSteps: Bool

    init(app: AppModel, song: SongEntry, step: LearningStep? = nil, unassisted: Bool = false, hideHandGuide: Bool = false,
         onAttemptCompleted: ((AttemptReport, AttemptSpec) -> Void)? = nil,
         onExerciseFinished: ((AttemptReport, TechniqueReport?, AttemptSpec) -> Void)? = nil) {
        // Built inside the autoclosure, so it runs once per screen. A parent re-evaluates `PracticeView(...)` on every
        // key press (it observes AppModel); building the model here each time made a web view and a sequencer for nothing.
        _model = StateObject(wrappedValue: Self.makeModel(app: app, song: song, step: step, unassisted: unassisted,
                                                          hideHandGuide: hideHandGuide, onAttemptCompleted: onAttemptCompleted,
                                                          onExerciseFinished: onExerciseFinished))
        showsSteps = onExerciseFinished == nil
    }

    private static func makeModel(app: AppModel, song: SongEntry, step: LearningStep?, unassisted: Bool, hideHandGuide: Bool,
                                  onAttemptCompleted: ((AttemptReport, AttemptSpec) -> Void)?,
                                  onExerciseFinished: ((AttemptReport, TechniqueReport?, AttemptSpec) -> Void)?) -> PracticeViewModel {
        let viewModel = PracticeViewModel(app: app, song: song, step: step)
        viewModel.unassisted = unassisted
        viewModel.hideHandGuide = hideHandGuide
        viewModel.onAttemptCompleted = onAttemptCompleted
        viewModel.onExerciseFinished = onExerciseFinished
        return viewModel
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                NotationView(controller: model.notation)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Sheet music for \(model.song.title), \(passageText)")
                    .accessibilityHint("The keys with a dot on the keyboard are the ones to play.")
                NotationErrorOverlay(controller: model.notation)
                if let count = model.countInText {
                    Text(count)
                        .font(.system(size: 120, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                        .accessibilityLabel("Count in \(count)")
                }
            }
            ProgressView(value: model.progressFraction).tint(.blue).accessibilityLabel("Progress through the passage")
            if model.showSummary, let report = model.report {
                // After a run only: the result sits where the feedback line and keyboard were, so the music,
                // with its marks and the outlined measure, stays fully visible and undimmed.
                ResultPanel(model: model, report: report, showsSteps: showsSteps,
                            close: { dismiss() }, showDetails: { showResultDetails = true })
            } else {
                feedbackLine
                KeyboardView(lowest: model.keyboardRange.lowerBound, highest: model.keyboardRange.upperBound,
                             marks: model.keyMarks, labels: model.keyLabels, spans: model.handSpans)
                    .frame(height: 128)
                    .padding(.horizontal, 6)
                if app.progress.settings.handGuide == .full, !model.handSpans.isEmpty {
                    Text("Dashed outline: suggested hand position from the music. The app cannot see your hands.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 2)
                }
            }
            controls
        }
        .navigationTitle(model.song.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() }
        }
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
        .onChange(of: app.progress.settings.handGuide) { _, _ in model.handGuideChanged() }
        .onChange(of: app.progress.settings.musicSize) { _, _ in model.reloadNotation() }
        .onChange(of: dynamicTypeSize) { _, _ in model.reloadNotation() }
        // The full result, only on request from the panel.
        .sheet(isPresented: $showResultDetails) { SummaryView(model: model, showsSteps: showsSteps, close: { dismiss() }) }
        .onChange(of: model.showSummary) { _, shown in if !shown { showResultDetails = false } }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if let step = model.step {
                Label(step.title, systemImage: "figure.walk").font(.subheadline.weight(.semibold))
                if let mix = model.mix {
                    Text(mix.isFinished ? "Mix complete" : "Run \(mix.position + 1) of \(mix.order.count)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            } else {
                Label("Free practice", systemImage: "pianokeys").font(.subheadline.weight(.semibold))
            }
            Spacer()
            Text(passageText).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 6)
        .background(Color(.secondarySystemBackground))
    }

    private var passageText: String {
        let a = model.score.measures.indices.contains(model.firstMeasure) ? model.score.measures[model.firstMeasure].number : "1"
        let b = model.score.measures.indices.contains(model.lastMeasure) ? model.score.measures[model.lastMeasure].number : a
        return a == b ? "Measure \(a)" : "Measures \(a)–\(b)"
    }

    private var feedbackLine: some View {
        VStack(spacing: 4) {
            Text(model.feedback.isEmpty ? " " : model.feedback)
                .font(.title3.weight(.medium))
                .lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .center)
            // The hand guide: a quiet cue, with an icon so it isn't colour-only (wishlist item 0).
            if let hint = model.handHint {
                Label(hint, systemImage: "arrow.up.and.down.circle")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityLabel(hint)
            }
            if model.phase == .playing || model.phase == .countIn {
                Text("Tap an earlier measure to go back to its start.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { playButtons; Divider().frame(height: 36); optionControls; Spacer(minLength: 0); loopButton }
            VStack(spacing: 10) {
                HStack(spacing: 14) { playButtons; Spacer(minLength: 0); loopButton }
                HStack(spacing: 14) { optionControls; Spacer(minLength: 0) }
            }
            // Split view and other narrow widths: one control per row, still large enough to tap.
            VStack(alignment: .leading, spacing: 10) {
                playButtons
                optionControls
                loopButton
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Color(.secondarySystemBackground))
    }

    @ViewBuilder private var playButtons: some View {
        Button { model.isBusy ? model.stop() : model.playDemo() } label: {
            Label(model.phase == .demo ? "Stop" : "Listen", systemImage: model.phase == .demo ? "stop.fill" : "ear")
                .frame(minWidth: 96, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(model.isRunning || model.phase == .observing)

        Button { model.isRunning ? model.stop() : model.start() } label: {
            Label(model.isRunning ? "Stop" : "Start",
                  systemImage: model.isRunning ? "stop.fill" : "play.fill")
                .font(.title3.weight(.bold)).frame(minWidth: 130, minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        // During the short release tail the result is being finished: nothing to start or stop.
        .disabled(model.phase == .demo || model.phase == .observing)
    }

    @ViewBuilder private var optionControls: some View {
        if model.isRunning {
            playingSummary
        } else {
            handPicker
            modePicker
            tempoStepper
            if model.isFreePractice { freePracticeNote }
        }
    }

    private var playingSummary: some View {
        let hand = model.hand == .both ? "Both hands" : (model.hand == .right ? "Right hand" : "Left hand")
        let mode = model.mode == .wait ? "Wait for me" : "In time"
        return Text("\(hand) · \(mode) · Speed \(model.tempoPercent)%")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityLabel("While you play: \(hand), \(mode), speed \(model.tempoPercent) percent. Hand, mode and speed come back when you stop.")
    }

    private var handPicker: some View {
        Picker("Hand", selection: $model.hand) {
            Text("Left").tag(HandSelection.left)
            Text("Both").tag(HandSelection.both)
            Text("Right").tag(HandSelection.right)
        }
        .pickerStyle(.segmented).frame(width: 210)
        .disabled(model.isBusy)
        .onChange(of: model.hand) { _, _ in model.passageChanged() }
    }

    private var modePicker: some View {
        Picker("Mode", selection: $model.mode) {
            Text("Wait for me").tag(PracticeMode.wait)
            Text("In time").tag(PracticeMode.rhythm)
        }
        .pickerStyle(.segmented).frame(width: 220)
        .disabled(model.isBusy)
        .onChange(of: model.mode) { _, _ in model.passageChanged() }
    }

    private var tempoStepper: some View {
        Stepper(value: $model.tempoPercent, in: 40...120, step: 5) {
            Text("Speed \(model.tempoPercent)%").monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(width: 220)
        .disabled(model.isBusy)
        .accessibilityValue("\(model.tempoPercent) percent")
    }

    private var freePracticeNote: some View {
        // Review R1: the controls no longer match the step, so runs count as practice but do not complete it.
        Label {
            Text("Free practice: this is no longer the step you opened, so it will not be ticked off")
        } icon: {
            Image(systemName: "slider.horizontal.3").foregroundStyle(.orange)
        }
        .font(.footnote)
        .foregroundStyle(.primary)
        .accessibilityLabel("Free practice. The settings differ from the step, so this run will not complete it.")
    }

    private var loopButton: some View {
        HStack(spacing: 10) {
            Menu {
                Picker("Help while finding notes", selection: $app.progress.settings.helpLevel) {
                    ForEach(HelpLevel.allCases, id: \.self) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(app.progress.settings.helpLevel.explanation)
                Text("Used in Wait for me. In time does not show note names while you play.")
            } label: {
                Label(app.progress.settings.helpLevel.title, systemImage: "lifepreserver").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .disabled(model.isRunning)

            Button { showLoop = true } label: {
                Label("Loop", systemImage: "repeat").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .disabled(model.isBusy)
            .popover(isPresented: $showLoop) { loopEditor }
        }
    }

    private var loopEditor: some View {
        let last = max(model.score.measures.count - 1, 0)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Practise part of the piece").font(.headline)
            Stepper("From measure \(model.score.measures.indices.contains(model.firstMeasure) ? model.score.measures[model.firstMeasure].number : "1")",
                    value: $model.firstMeasure, in: 0...last)
            Stepper("To measure \(model.score.measures.indices.contains(model.lastMeasure) ? model.score.measures[model.lastMeasure].number : "1")",
                    value: $model.lastMeasure, in: 0...last)
            Button("Whole piece") { model.selectWholePiece() }
            Text("Before you press Start, tap a measure to loop just that measure, then tap a later measure to end the loop. While you are playing, tap a measure you have already reached to go back to its start. Tapping further ahead does nothing.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 340)
        .onChange(of: model.firstMeasure) { _, _ in model.step = nil; model.passageChanged() }
        .onChange(of: model.lastMeasure) { _, _ in model.step = nil; model.passageChanged() }
    }
}

struct NotationErrorOverlay: View {
    @ObservedObject var controller: NotationController
    var body: some View {
        if let error = controller.errorMessage {
            Text(error).padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12)).padding()
        }
    }
}

/// A small dot in the toolbar that shows whether the piano is connected.
struct ConnectionBadge: View {
    @EnvironmentObject private var app: AppModel
    @State private var showConnection = false

    var body: some View {
        Button { showConnection = true } label: {
            HStack(spacing: 6) {
                Image(systemName: app.isPianoConnected ? "pianokeys" : "exclamationmark.triangle.fill")
                    .foregroundStyle(app.isPianoConnected ? Color.green : Color.orange)
                    .accessibilityHidden(true)
                Text(app.isPianoConnected ? "Piano connected" : "Not connected")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background((app.isPianoConnected ? Color.green : Color.orange).opacity(0.18), in: Capsule())
        }
        .accessibilityHint("Opens the piano connection steps.")
        .sheet(isPresented: $showConnection) { NavigationStack { ConnectionView() } }
    }
}

/// The full result: every count and measurement of the run. Opened from the result panel's Details button.
struct SummaryView: View {
    @ObservedObject var model: PracticeViewModel
    let showsSteps: Bool
    let close: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let report = model.report {
                    Section {
                        HStack(spacing: 14) {
                            Image(systemName: SummaryView.icon(report)).font(.system(size: 40)).foregroundStyle(SummaryView.color(report))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(RunLabel(report).title).font(.title2.weight(.bold))
                                Text(model.suggestion?.message ?? "").foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                        GradeFlagButton(songId: model.song.id, report: report)
                    }
                    if !report.result.isGraded {
                        Section {
                            Text(SummaryView.ungradedNote(report))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Section("Notes") {
                        row("Notes from the music", "\(report.matchedCount) of \(report.scoredCount)",
                            hint: (report.wrongCount > 0 && report.matchedCount == report.scoredCount)
                                ? "Every written note was played. A wrong note is a slip on the way, not a missing note."
                                : nil)
                        if report.mode == .rhythm { row("On the beat", "\(report.onTimeCount) of \(report.matchedCount)") }
                        if report.missedCount > 0 { row("Missed", "\(report.missedCount)") }
                        if report.wrongCount > 0 { row("Wrong notes tried", "\(report.wrongCount)") }
                        if report.extraCount > 0 { row("Extra notes", "\(report.extraCount)") }
                        if report.excludedCount > 0 {
                            row("Not graded", "\(report.excludedCount)",
                                hint: report.rewound ? "These are the notes from before you went back. They are not counted." : nil)
                        }
                        if report.assisted { row("Hints", "Used") }
                        if !report.troubleMeasures.isEmpty {
                            let numbers = report.troubleMeasures.prefix(3).map { model.score.measures.indices.contains($0) ? model.score.measures[$0].number : "\($0 + 1)" }
                            row(numbers.count == 1 ? "Measure to work on" : "Measures to work on", numbers.joined(separator: ", "))
                        }
                    }
                    if let note = model.reviewNote {
                        Section { Label(note, systemImage: "moon.stars") }
                    }
                    if let pedal = model.pedalReport {
                        Section {
                            row("Clean pedal changes", "\(pedal.cleanChanges) of \(pedal.checkedChanges)")
                            ForEach(Array(pedal.details.enumerated()), id: \.offset) { _, detail in
                                Text(pedalText(detail)).font(.subheadline)
                            }
                        } header: { Text("Pedal") } footer: {
                            Text("Lift the pedal as the new bass note sounds and press it straight down again, so each chord rings without the last one.")
                        }
                    } else if model.pedalUnused {
                        Section("Pedal") {
                            Text("This piece sounds best with the right pedal, changed on each new bass note. Connect a pedal to the piano and the app will check your changes.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    if let t = model.technique, report.result != .inconclusive, t.timingSpreadMs != nil {
                        Section {
                            if let cue = model.cue {
                                Label(cue.message, systemImage: "music.note").font(.body.weight(.medium)).padding(.vertical, 4)
                            }
                            if let v = t.timingSpreadMs { row("Evenness of timing", String(format: "%.0f ms spread", v), hint: "Lower is more even.") }
                            // Loudness evenness only means something when the piece is meant at one level.
                            if model.song.intent.dynamics == .even, let v = t.velocitySpread { row("Evenness of loudness", String(format: "%.0f", v), hint: "Lower is more even.") }
                            if let share = t.legatoShare, let overlap = t.legatoOverlapMs {
                                row("Joined notes (legato)", String(format: "%.0f%% joined, %+.0f ms", share * 100, overlap), hint: "Counted only where the music asks for joined notes: not staccato, slur ends, breaths, rests or repeated keys. A small positive overlap is legato; negative means gaps.")
                            }
                            if let held = t.heldFullShare {
                                let where_ = t.shortNoteMeasures.compactMap { model.score.measures.indices.contains($0) ? model.score.measures[$0].number : nil }
                                row("Long notes held for their full length", String(format: "%.0f%%", held * 100),
                                    hint: where_.isEmpty ? "The pedal counts as holding a note." : "Cut short in measure\(where_.count > 1 ? "s" : "") \(where_.joined(separator: ", ")). The pedal counts as holding a note.")
                            }
                            if let v = t.handBalance {
                                let melody = model.song.intent.melody
                                row("Balance, right minus left", String(format: "%+.0f", v),
                                    hint: melody == .right ? "Positive means the right hand, which has the tune, was louder."
                                        : melody == .left ? "Negative means the left hand, which has the tune, was louder."
                                        : "Positive means the right hand was louder. Which hand should lead depends on the music.")
                            }
                            if let v = t.handSyncMs { row("Hands together", String(format: "%.0f ms apart", v), hint: "How far apart the hands landed when they should be together.") }
                            ForEach(t.outliers.prefix(3), id: \.self) { o in
                                Text("Measure \(model.score.measures.indices.contains(o.measureIndex) ? model.score.measures[o.measureIndex].number : "?"): a note was \(o.reason) than the rest.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        } header: { Text("How it sounded") } footer: {
                            Text("These figures come from the keys you pressed. They describe the sound, not your hand position, and they depend on your piano's Key Touch setting.")
                        }
                    }
                }
            }
            .navigationTitle("Result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Back to the music") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(model.suggestionButtonTitle) {
                        dismiss()
                        if model.suggestion?.action == .nextStep && (model.nextStep == nil || !showsSteps) { close() }
                        else { model.applySuggestion() }
                    }
                    .font(.headline)
                }
            }
        }
        // Opened on request, so it opens in full: half height hid most of the details.
        .presentationDetents([.large])
    }

    private func row(_ label: String, _ value: String, hint: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(label); Spacer(); Text(value).foregroundStyle(.secondary).monospacedDigit() }
            if let hint { Text(hint).font(.caption).foregroundStyle(.secondary) }
        }
    }
    private func pedalText(_ detail: String) -> String {
        let parts = detail.split(separator: ":")
        guard parts.count == 2, let m = Int(parts[1]) else { return detail }
        let number = model.score.measures.indices.contains(m) ? model.score.measures[m].number : "\(m + 1)"
        return "Measure \(number): " + TechniqueMetrics.pedalAdvice(String(parts[0]))
    }

    static func ungradedNote(_ report: AttemptReport) -> String {
        if report.result == .interrupted {
            return "This run was not graded and does not count in your progress. The notes you played before the drop are kept in the recording."
        }
        if report.rewound {
            return "You went back in the music, so this run is practice only. It does not count toward the step, a clean play-through, or the later check. Play the passage straight through when you want it to count."
        }
        return "This passage has notation the app does not check, so the run does not count either way."
    }

    static func icon(_ r: AttemptReport) -> String {
        if r.rewound { return "arrow.uturn.backward.circle.fill" }
        switch r.result {
        case .pass: return r.isErrorFree ? "checkmark.circle.fill" : "checkmark.circle"
        case .fail: return "arrow.counterclockwise.circle.fill"
        case .inconclusive: return "questionmark.circle.fill"
        case .interrupted: return "pause.circle.fill"
        }
    }
    static func color(_ r: AttemptReport) -> Color {
        switch r.result {
        case .pass: return .green
        case .fail: return .orange
        case .inconclusive, .interrupted: return .gray
        }
    }
}

/// "This grade seems wrong", under a graded run's headline (in the result panel and in the details).
struct GradeFlagButton: View {
    @EnvironmentObject private var app: AppModel
    let songId: String
    let report: AttemptReport
    @State private var flagging = false
    @State private var flagNote = ""

    init(songId: String, report: AttemptReport) {
        self.songId = songId
        self.report = report
    }

    var body: some View {
        if report.result.isGraded, let last = app.lastRecording, last.songId == songId {
            Group {
                if app.isFlagged(last.file) {
                    Label("Noted, with this run's recording. It stays on this iPad; it is only shared if you export diagnostics in Settings.", systemImage: "flag.fill")
                        .font(.subheadline)
                } else {
                    Button { flagNote = ""; flagging = true } label: {
                        Label("This grade seems wrong", systemImage: "flag").frame(minHeight: 44)
                    }
                }
            }
            .alert("What seemed wrong?", isPresented: $flagging) {
                TextField("Optional, for example: I played the last chord", text: $flagNote)
                Button("Save with the recording") { app.flagLastGrade(note: flagNote) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The recording of this run is kept so the grading can be checked. Nothing is sent anywhere.")
            }
        }
    }
}

/// The result after a run, docked under the music instead of a sheet over it, so the marks on the notes and the
/// outlined measure stay readable. It exists only after a run has ended (`showSummary`), never while one is going.
/// The full details (note counts, pedal, how it sounded, the review note) open in a sheet on request.
struct ResultPanel: View {
    @ObservedObject var model: PracticeViewModel
    let report: AttemptReport
    let showsSteps: Bool
    /// Leaves the practice screen (the last step is done, or the screen is a lesson exercise).
    let close: () -> Void
    let showDetails: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(model: PracticeViewModel, report: AttemptReport, showsSteps: Bool, close: @escaping () -> Void, showDetails: @escaping () -> Void) {
        self.model = model
        self.report = report
        self.showsSteps = showsSteps
        self.close = close
        self.showDetails = showDetails
    }

    private var headline: String { RunLabel(report).title }
    private var message: String { model.suggestion?.message ?? "" }

    /// The measure the result names to work on, and the others after it (at most three, as in the details).
    private var troubleText: String? {
        guard !report.troubleMeasures.isEmpty else { return nil }
        let numbers = report.troubleMeasures.prefix(3).map { model.score.measures.indices.contains($0) ? model.score.measures[$0].number : "\($0 + 1)" }
        return numbers.count == 1
            ? "Measure to work on: \(numbers[0]), outlined on the music"
            : "Measures to work on: \(numbers.joined(separator: ", ")). The first is outlined on the music"
    }

    /// A second, plain "Try again" beside a different suggestion. Not for a mix: it steps on to its next phrase
    /// by itself, so "Try again" there would not mean the same phrase.
    private var offersTryAgain: Bool {
        guard model.step?.kind != .mix, let action = model.suggestion?.action else { return false }
        return action != .repeatSame
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // The largest text sizes: keep most of the music on screen and scroll the panel instead.
                ScrollView { content }.frame(height: 300)
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground))
        .onAppear {
            // VoiceOver: say the result once the panel is on screen (a sheet used to move the focus to it).
            let text = message.isEmpty ? "Result: \(headline)." : "Result: \(headline). \(message)"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                UIAccessibility.post(notification: .announcement, argument: text)
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: SummaryView.icon(report))
                    .font(.system(size: 34))
                    .foregroundStyle(SummaryView.color(report))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(headline).font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    if !message.isEmpty {
                        Text(message).font(.body).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let troubleText {
                        Label(troubleText, systemImage: "scope")
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            GradeFlagButton(songId: model.song.id, report: report)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { mainButtons; Spacer(minLength: 0); smallButtons }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) { mainButtons }
                    HStack(spacing: 12) { smallButtons }
                }
                VStack(alignment: .leading, spacing: 10) { mainButtons; smallButtons }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    @ViewBuilder private var mainButtons: some View {
        Button {
            if model.suggestion?.action == .nextStep && (model.nextStep == nil || !showsSteps) { close() }
            else { model.applySuggestion() }
        } label: {
            Text(model.suggestionButtonTitle)
                .font(.title3.weight(.bold))
                .frame(minWidth: 150, minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        if offersTryAgain {
            Button { model.passageChanged() } label: {
                Label("Try again", systemImage: "arrow.counterclockwise")
                    .font(.title3.weight(.semibold))
                    .frame(minWidth: 130, minHeight: 50)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Clears the marks, ready to play the same passage again.")
        }
    }

    @ViewBuilder private var smallButtons: some View {
        Button(action: showDetails) {
            Label("Details", systemImage: "list.bullet.rectangle").frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Note counts, timing, pedal and how it sounded.")
        Button { model.showSummary = false } label: {
            Label("Close", systemImage: "xmark").frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Close the result")
        .accessibilityHint("Shows the keyboard again. The marks stay on the music until you start.")
    }
}
