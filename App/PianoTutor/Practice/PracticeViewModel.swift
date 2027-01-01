import Combine
import Foundation
import SwiftUI
import UIKit
import PianoCore

/// Runs one practice screen: demonstration, wait mode, rhythm mode, grading and the suggestion afterwards.
final class PracticeViewModel: ObservableObject {
    /// `observing`: scoring is over, but key releases and pedal are still recorded for a short tail so the last note can be measured.
    enum Phase: Equatable { case idle, demo, countIn, playing, paused, observing, betweenTakes, finished }

    let app: AppModel
    let song: SongEntry
    let notation = NotationController()
    /// When set, the screen is an exercise from a lesson and finishing reports back instead of saving song progress.
    /// The spec is what was actually played, frozen at Start, so the caller can check it against its task (review R1).
    var onExerciseFinished: ((AttemptReport, TechniqueReport?, AttemptSpec) -> Void)?
    /// Called after an ordinary attempt is saved, with exactly that attempt's result and spec (review R7).
    var onAttemptCompleted: ((AttemptReport, AttemptSpec) -> Void)?
    /// Opened on a step of "Teach me this song" (docs/TEACH-ME.md): its title and the strip of the pattern's boxes.
    var teach: TeachGuide?
    /// A plan's check (review T12): the least help whatever the setting, so the run counts as unassisted.
    var unassisted = false
    var hideHandGuide = false
    var focusStep: LearningStep?
    var guidedFocus: Bool { focusStep != nil }
    private var focusCoach = FocusCoach()
    private(set) var focusAction: FocusCoach.Action?
    private var tapReturn: AttemptSpec?
    /// An easier step (melody only, or melody and bass): only its kept notes are played, graded and heard in Listen.
    /// The rest stay on the music, greyed once after it is drawn. Fixed for the screen; nil for every ordinary screen.
    let easier: EasierStep?
    private let keptNoteIds: Set<String>?
    @Published private(set) var preset: PracticePreset = .custom
    var helpSettings: AppSettings { preset.applying(to: notedHints?.applied(to: app.progress.settings) ?? app.progress.settings) }
    /// Opened on a noted spot: the hints as they were then, on this screen only, until others are chosen here.
    @Published private var notedHints: NotedSpot.Screen?

    func selectPreset(_ value: PracticePreset) {
        guard !isBusy, !unassisted, !hideHandGuide, value != preset else { return }
        preset = value
        leadHintsChosen(true)
        handGuideChanged()
        refreshKeyboard()
    }

    /// A choice in the Hints or Hands menu ends the hints a noted spot was opened with.
    func hintsChosen() {
        leadHintsChosen(true)
        guard notedHints != nil else { return }
        notedHints = nil
        // After the setting itself is set: the same value as before would not redraw anything.
        DispatchQueue.main.async { [weak self] in self?.handGuideChanged(); self?.refreshKeyboard() }
    }

    /// "Let the lesson choose": the ordinary hints again, for the lesson to take away.
    func ordinaryHints() { if preset != .custom { preset = .custom } }

    var handGuideLevel: HandGuideLevel { hideHandGuide ? .off : helpSettings.handGuide }
    private var helpLevel: HelpLevel { unassisted ? .little : helpSettings.helpLevel }

    @Published var step: LearningStep?
    @Published var firstMeasure: Int
    @Published var lastMeasure: Int
    @Published var hand: HandSelection
    @Published var mode: PracticeMode
    /// The mode the passage was last set up for. The screen resets the passage when the mode changes, but not when
    /// the model changed it and set the passage up itself (Practise bar N starts its run at once).
    private(set) var passageMode: PracticeMode = .wait
    @Published var tempoPercent: Int
    @Published var phase: Phase = .idle
    /// The music is being drawn (`NotationController.isDrawing`): Start waits for it, so a run never begins over a blank
    /// page (audit finding 4, 16 December 2026; screenshot `44` showed a run under "Drawing the music…"). Changes twice
    /// a drawing, never during a run's notes.
    @Published private(set) var drawingMusic = false
    private var drawingWatch: AnyCancellable?
    /// Said when Start is pressed while the music is still being drawn.
    static let drawingLine = "The music is still being drawn. Press Start as soon as it shows."

    @Published private(set) var keyMarks: [Int: KeyMark] = [:]
    /// The hint box: the chord at the current measure, what it does in the key, and a memory tip.
    @Published private(set) var harmonyHint: HarmonyHint?
    /// Worked out once, on first use, on another thread (for a long piece it reads the whole score's hand positions),
    /// so opening the screen does not wait for it: a lookup per measure after that. Until it is ready the hint box is
    /// empty, then the current measure's hint shows. Cleared when the hand size setting changes.
    private var harmonyHintsCache: [Int: HarmonyHint]?
    /// Raised by each change that clears the hints, so an older piece of work still running is dropped.
    private var harmonyHintsGeneration = 0
    private var harmonyHintsPending = false
    private var harmonyHints: [Int: HarmonyHint] {
        if let harmonyHintsCache { return harmonyHintsCache }
        startHarmonyHints()
        return [:]
    }

    private func startHarmonyHints() {
        guard !harmonyHintsPending else { return }
        harmonyHintsPending = true
        let generation = harmonyHintsGeneration
        let score = song.score, chordNames = song.chordNames, level = song.hintLevel
        let handSize = app.progress.settings.handSize
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let made = HarmonyHints.make(score: score, chordNames: chordNames, handSize: handSize, level: level)
            DispatchQueue.main.async {
                guard let self, self.harmonyHintsGeneration == generation else { return }
                self.harmonyHintsCache = made
                self.harmonyHintsPending = false
                self.refreshHint()
            }
        }
    }
    /// Each pitch as the score spells it (B♭, not A♯), for the key labels and the messages.
    private lazy var spellings: [Int: SpelledPitch] = score.spellings()
    private lazy var noteSpellings: [String: SpelledPitch] = Dictionary(score.notes.map { ($0.id, $0.pitch) }, uniquingKeysWith: { a, _ in a })
    /// A note's name as the score writes it; `octave` adds the octave number ("B♭4").
    func noteName(_ midi: Int, octave: Bool = true) -> String {
        let p = spellings[midi] ?? SpelledPitch.from(midi: midi, preferFlats: score.prefersFlats)
        return octave ? p.description : p.name
    }
    /// A key's name for the notes due now, as the music spells them there and as the keys show them: "F♯".
    private func nameNow(_ midi: Int) -> String {
        let due = mode == .wait ? wait?.currentGroup?.attacks : dueCursor?.due
        if let note = due?.first(where: { $0.midi == midi }), let spelled = noteSpellings[note.noteId] { return spelled.name }
        return noteName(midi, octave: false)
    }
    private var hintMeasure: Int?
    /// The hand of each dotted key (right wins a key both hands play).
    @Published private(set) var keyHands: [Int: Hand] = [:]
    /// The finger of each dotted key, the one the music shows; empty with the hand guide off.
    @Published private(set) var keyFingers: [Int: Int] = [:]
    @Published private(set) var keyLabels: [Int: String] = [:]
    @Published var feedback = ""
    @Published private(set) var countInText: String?
    @Published private(set) var report: AttemptReport?
    @Published private(set) var suggestion: Suggestion?
    @Published private(set) var technique: TechniqueReport?
    @Published private(set) var progressFraction: Double = 0
    /// The result panel under the music, after a run. Closed by the next Start, Listen or change of passage.
    @Published var showSummary = false
    @Published private(set) var handsFree: HandsFreeSet?
    @Published private(set) var handsFreeResult: (summary: String, goalReached: Bool)?
    @Published var pitchLesson: PitchLessonPlayer?
    @Published var transitionLesson: TransitionLessonPlayer?
    /// "Hear the difference", open over the result.
    @Published var comparison: ComparisonPlayer?
    /// Practise pressed there: what to open once its sheet has gone.
    private var pendingComparisonPractice: (firstMeasure: Int, lastMeasure: Int, tempoPercent: Int)?
    private struct TransitionContext: Equatable {
        let spec: AttemptSpec
        let stepID: String?
        let tolerances: Tolerances
    }
    private var transitionContext: TransitionContext?
    private var transitionHistory = TransitionHistory()
    private var transitionOffer: (bar: Int, excerpt: TransitionExcerpt)?
    private var pendingTransitionReturn: Int?
    private var checkingTransition: Int?
    private(set) var transitionPraise: String?
    private(set) var pitchTarget: PitchCorrection?
    private(set) var pitchPraise: String?
    private var pendingReturn: PitchCorrection?
    private var returningNote: PitchCorrection?
    /// The song's finished steps, for the step strip. Refreshed when the screen opens and when a step can have been
    /// finished (after a run, after Listen), so the screen does not look them up on every key press.
    @Published private(set) var doneSteps: Set<String> = []
    /// Those without a tick that a finished one made pointless (`StepNeeds`). Set just before `doneSteps`.
    private(set) var notNeededSteps: Set<String> = []
    var stepsFar: StepsFar { StepsFar(done: song.steps.reduce(0) { $0 + (doneSteps.contains($1.id) ? 1 : 0) }, notNeeded: notNeededSteps.count, total: song.steps.count) }
    /// The short "well done" for the result panel, set only when a run has ended and completed a step or the song.
    @Published private(set) var wellDone: String?
    /// The mix step's whole round of phrases succeeded in the run just finished.
    private var mixJustCompleted = false
    /// Pedal changes checked against the piece's chord changes, when the piece has them and the pedal was used.
    @Published private(set) var pedalReport: PedalReport?
    /// True when the piece has chord changes but no pedal movement was received.
    @Published private(set) var pedalUnused = false
    /// What to do with the pedal at the chord to play next, in Wait for me ("Press", "Lift, press", "Lift"). Changes
    /// only at a chord change of a piece with pedal marks, so the small view showing it is rebuilt only then.
    @Published private(set) var pedalCue: PedalCue?
    /// The cue for each group of the current Wait for me run, by its index; empty when the piece has no chord changes.
    /// The first chord says "Lift, press" instead of "Press" when the foot is already down as it comes up (`PedalCueBox`).
    private var pedalCues = PedalCueBox()
    /// The piece has chord changes to pedal at, and this screen gives hints: the practice screen keeps room for the cue.
    var showsPedalCue: Bool { !song.chordChanges.isEmpty && !unassisted && preset != .play }
    /// A note about the next-day review, after a full-speed run of the whole piece.
    @Published private(set) var reviewNote: String?
    /// One thing to listen for next time, after a clean run.
    @Published private(set) var cue: MusicalCue?
    /// The first wrong key of a Wait for me run, named for the result panel: "You played F where E was due, bar 1."
    @Published private(set) var slipLine: String?
    /// The hand lines above the keys (`HandCaptions`), one per hand that plays, left hand first, when the hand guide is
    /// on: what each hand does for the notes due now and, behind "Then", its change on the very next ones. The keyboard
    /// marks where the hands are. Empty in a hidden bar and with nothing left to play.
    @Published private(set) var handCues: [HandCueLine] = []
    /// How many hand lines this passage has, none with the hand guide off. Their room is kept while there are none to
    /// show, so nothing on the screen moves.
    @Published private(set) var cueLines = 0
    /// Where the learner went back to in this run (a tap on an earlier bar): each hand's position is said in full again
    /// until it has played from there.
    private var wentBackTo: Int64?
    /// Wait for me: a wrong key was pressed for the notes due now, so a hand that stays is told its finger and key.
    private var slipped = false
    /// When the notes after those due now start, and whether they are hidden, as last shown (`showDue`).
    private var dueNext: (atUs: Int64?, hidden: Bool) = (nil, false)
    /// Which reasons for a move have been said on this screen, and the last one, left up long enough to be read.
    private var whySaid = HandWhy.Said()
    private var whyNow: (line: String, at: TimeInterval)?
    private static let whySeconds: TimeInterval = 3
    /// Pose and key assignments are published together, once per change of notes.
    @Published private(set) var drawnHands = PracticeHands.empty
    /// The prepared hand guide and hand-position hints, built once per passage, speed, hand and hand size
    /// (`PassagePrepKey`; audit finding 12). Each note looks them up instead of sorting the passage again.
    private var prep = PassagePrepCache()
    /// The passage and speed the stored timeline was made with (`makeTimeline`), nil while there is none.
    private var timelineMade: (first: Int, last: Int, tempo: Int)?
    /// The keyboard's range, worked out once per passage (audit finding 12).
    private var keyboardRangeMemo = KeyboardRangeMemo()
    /// The score's spelling of each note ("F♯"), for the hints' note names.
    private lazy var spelledNames: [String: String] = noteSpellings.mapValues(\.name)

    /// One attempt at a time, with a token; Stop, Listen, leaving and changes cancel it (review R1, R6).
    private var life = AttemptLifecycle()
    /// The task the current attempt can earn, frozen with it at Start.
    private var startedAssignment: TaskAssignment?
    var timeline: PassageTimeline?
    var wait: WaitModeSession?
    private var events: [PerformanceEvent] = []
    private var seq: Int64 = 0
    private(set) var startUs: Int64 = 0
    private let sequencer = Sequencer()
    private var coach = Coach()
    private var attemptBegan = Date()
    private var held: Set<Int> = []
    private var wrongHeld: Set<Int> = []
    private var correctHeld: Set<Int> = []
    private var expectedNow: Set<Int> = []
    /// Which hand plays each key of the current step, for the dot colours.
    private var expectedHands: [Int: Hand] = [:]
    private var expectedFingers: [Int: Int] = [:]
    private var litAttacks: Set<String> = []
    /// In time: which notes are due now (`DueNow.Cursor`), built once per run. Wait for me uses `wait.currentGroup`.
    private var dueCursor: DueNow.Cursor?
    private var soundingDemo: Set<Int> = []
    /// During "Hear my run": keys sounding from a press the grader counted wrong, shown red on the keyboard.
    private var replayWrong: Set<Int> = []
    /// The run just finished, kept for "Hear my run" and "Hear the difference" until the next run or a change of passage.
    private(set) var heardRun: HeardRun?
    struct HeardRun {
        let events: [PerformanceEvent]
        let report: AttemptReport
        let mode: PracticeMode
        let hand: HandSelection
        /// The speed chosen on screen: a Wait for me run is stored as 100%, but its Listen and its example use this one.
        let tempoPercent: Int
        let calibrationOffsetUs: Int64
    }
    /// "Hear my run" is playing: when it ends or is stopped, the result comes back.
    private var replayingRun = false

    /// Just play (docs/UX-PLAN.md, "Just play"): no step, and no result card unless asked for. The chosen bars go round
    /// until Stop. Set by the song page's Just play, and by choosing bars on a step's screen. Changes only between runs.
    @Published private(set) var justPlaying = false
    /// The step left by choosing bars, and the bars left by "Practise bar N": the way back in the bars strip.
    private(set) var leftStep: LearningStep?
    private(set) var widerPassage: AttemptSpec?
    /// Times the chosen bars were played through since the last change of passage or of anything else that ends the count.
    private var rounds = 0
    /// The last full round, for "How it went".
    private var lastRound: RoundResult?
    private struct RoundResult {
        let report: AttemptReport
        let suggestion: Suggestion
        let technique: TechniqueReport?
        let pedalReport: PedalReport?
        let pedalUnused: Bool
        let reviewNote: String?
        let cue: MusicalCue?
        let slipLine: String?
        let heardRun: HeardRun?
    }
    private var barsChosen: BarChoice?
    /// "Something's off" (docs/SOMETHING-OFF.md): the last moments the screen showed. Not published: remembering one
    /// redraws nothing.
    private var recent = RecentMoments()
    let flag = SpotFlag()
    /// Learn it by heart (docs/BY-HEART.md; `PracticeByHeart.swift`): what is hidden and what each time through changes.
    /// Nil on every other screen, where nothing below does any work. The rounds go as Just play's do.
    @Published var byHeart: ByHeartSession?
    /// The card when a part is known, or a check is over.
    @Published var byHeartCard: ByHeartSession.Outcome?
    /// The notes due now are in a hidden bar: nothing on the screen may name them or point at them.
    @Published var fromMemory = false
    var byHeartRun = ByHeartRun()
    /// A lesson, "The app leads" (docs/THE-APP-LEADS.md; `PracticeLead.swift`): the core decides what comes, this screen
    /// plays its turns. Nil on every other screen. What the lesson shows is `leadLook`, and changes between turns only.
    var lead: LeadSession?
    @Published var leadLook: LeadLook?
    /// Today's lesson, where this screen plays one turn of it (docs/WHOLE-LESSON.md); nil on every other screen.
    weak var whole: WholeLessonModel?
    var wholeTurn: WholeTurn?
    var leadRun = LeadRun()
    /// The bar the keys asked for are in.
    private(set) var dueBar: Int?
    /// Where an in-time count-in is heading. Nil means the count-in is the one at the start of the run.
    private var resumeAtUs: Int64?
    private var lastSeekMeasure: Int?
    private var lastSeekAt: TimeInterval = 0

    var score: Score { song.score }
    /// The header when no step is set: on an easier screen it keeps the version's name, since its notes are still left out.
    var freePracticeTitle: String { easier.map { "\($0.title) · just play" } ?? "Just play" }
    var isBusy: Bool { phase.isBusy }
    /// Keep Stop available between takes and even during a hands-free release tail.
    /// The same between two rounds of Just play, so the controls do not come and go each time round.
    var isRunning: Bool { phase.isRunning || ((handsFree != nil || justPlaying) && phase == .observing) }

    /// What the current step (or the current phrase of a mix) asks for. Nil for free practice.
    var assignment: TaskAssignment? {
        guard let step, step.kind != .listen else { return nil }
        if step.kind == .mix, let segments = step.segments, let i = mix?.current, segments.indices.contains(i) {
            return TaskAssignment(songId: song.id, firstMeasure: segments[i].lowerBound, lastMeasure: segments[i].upperBound,
                                  hand: step.hand, mode: step.mode, minTempoPercent: step.mode == .rhythm ? step.tempoPercent : 0)
        }
        return TaskAssignment(songId: song.id, step: step)
    }

    /// The attempt the controls describe right now.
    var currentSpec: AttemptSpec {
        AttemptSpec(songId: song.id, firstMeasure: firstMeasure, lastMeasure: lastMeasure, hand: hand, mode: mode, tempoPercent: tempoPercent,
                    helpLevel: helpLevel.rawValue, noteNamesShown: leadShowsNames ?? (helpSettings.showNoteNames && !unassisted))
    }

    /// The controls no longer match the step: runs are free practice and earn nothing for the step (review R1).
    var isFreePractice: Bool {
        guard let assignment else { return false }
        return !assignment.isSatisfied(by: currentSpec)
    }

    /// A lesson exercise's own loudness for Listen, by note; empty for every song.
    var listenLoudness: [String: Int] = [:]

    init(app: AppModel, song: SongEntry, step: LearningStep? = nil, easier: EasierStep? = nil, justPlay: Bool = false,
         byHeart: Bool = false, lead: LeadOpening? = nil) {
        self.app = app
        self.song = song
        self.easier = easier
        keptNoteIds = easier?.part.keptNoteIds
        let opened = easier?.learningStep ?? step
        self.step = opened
        let last = max(song.score.measures.count - 1, 0)
        firstMeasure = opened?.firstMeasure ?? 0
        lastMeasure = opened?.lastMeasure ?? last
        hand = opened?.hand ?? .both
        mode = opened?.mode ?? .wait
        passageMode = opened?.mode ?? .wait
        tempoPercent = opened?.tempoPercent ?? 100
        justPlaying = justPlay || byHeart
        if byHeart { openByHeart() }
        if let lead { openLead(lead) }
        // Greyed once, after each drawing of the score (see NotationController.load), never during a run.
        notation.droppedKeys = easier?.part.droppedMatchKeys ?? []
        notation.onMeasureTapped = { [weak self] measure in self?.measureTapped(measure) }
        startMixIfNeeded()
        drawingWatch = notation.$isDrawing.removeDuplicates().sink { [weak self] drawing in
            guard let self else { return }
            self.drawingMusic = drawing
            // The music is there now: the line about waiting for it gives way to the screen's usual first line.
            if !drawing && self.feedback == PracticeViewModel.drawingLine && self.phase == .idle { self.feedback = self.openingHint }
            // A turn that already waits for its first key shows its notes now.
            if !drawing, self.lead != nil { DispatchQueue.main.async { [weak self] in if self?.leadStage == .wait { self?.showOpening() } } }
        }
    }

    // MARK: Mixed-order practice

    /// The running order when the step mixes phrases.
    @Published private(set) var mix: MixPlan?

    private func startMixIfNeeded() {
        guard let step, step.kind == .mix, let segments = step.segments, !segments.isEmpty else { mix = nil; return }
        let plan = MixPlan(segmentCount: segments.count, rounds: 2, seed: UInt64(Date().timeIntervalSince1970))
        mix = plan
        if let first = plan.current { firstMeasure = segments[first].lowerBound; lastMeasure = segments[first].upperBound }
    }

    private func measureLabel(_ r: ClosedRange<Int>) -> String {
        let a = score.measures.indices.contains(r.lowerBound) ? score.measures[r.lowerBound].number : "\(r.lowerBound + 1)"
        let b = score.measures.indices.contains(r.upperBound) ? score.measures[r.upperBound].number : "\(r.upperBound + 1)"
        return a == b ? "bar \(a)" : "bars \(a)–\(b)"
    }

    /// After a mixed run: move on to the next phrase in the order, or finish the step.
    private func advanceMix(after result: AttemptReport) -> Suggestion? {
        guard var plan = mix, let step, let segments = step.segments else { return nil }
        guard result.result.isGraded else { return nil }   // an interrupted or ungradable run is simply played again
        plan.record(passed: result.result == .pass)
        mix = plan
        if let next = plan.current {
            let r = segments[next]
            firstMeasure = r.lowerBound; lastMeasure = r.upperBound
            let opener = result.result == .pass ? "Clean." : "Not quite, but keep the order going."
            return Suggestion(action: .repeatSame, message: "\(opener) Next in the mix: \(measureLabel(r)). \(plan.remaining) to go.",
                              firstMeasure: r.lowerBound, lastMeasure: r.upperBound)
        }
        if plan.succeeded(segmentCount: segments.count) {
            app.markStepDone(song: song, step: step)
            mixJustCompleted = true
            return Suggestion(action: .nextStep, message: "Mix done: the phrases held up in any order. That is a good sign they will still be there tomorrow.")
        }
        startMixIfNeeded()
        return Suggestion(action: .repeatSame, message: "Some phrases slipped when they came out of order. That is normal; it is what mixing reveals. Go round once more.",
                          firstMeasure: firstMeasure, lastMeasure: lastMeasure)
    }

    // MARK: Screen life cycle

    private static var posePreview: (bar: Int, group: Int)? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiPose"), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: ".").compactMap { Int($0) }
        return parts.count == 2 ? (parts[0], parts[1]) : nil
    }

    func appear() {
        if LaunchScreen.requested != nil, !unassisted, !hideHandGuide {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-uiTeach") { preset = .teach }
            if args.contains("-uiGuide") { preset = .guide }
            if args.contains("-uiPlay") { preset = .play }
        }
        reloadNotation()
        attachInput()
        coverBeforePlaying()
        feedback = openingHint
        presentLead()
        refreshDoneSteps()
        refreshHandPosition(atUs: nil)
        refreshKeyboard()
        showHarmonyHint(measure: firstMeasure)
        // Scripted runs start once the music is drawn, as Start now requires (audit finding 4).
        if LaunchScreen.autoPlay == "sideways-draw" { checkStartWaitsForTheMusic() }
        else if LaunchScreen.autoPlay?.hasPrefix("draw-") == true { checkNeverStuckDrawing() }
        else if whole != nil { /* played by `WholeRobot`, if by anyone */ }
        else if let script = LaunchScreen.autoPlay {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.autoPlayWhen({ !$0.drawingMusic }) { $0.runAutoPlay(script) }
            }
        } else if LaunchScreen.requested != nil, let moment = Self.posePreview {
            autoPlayWhen({ !$0.drawingMusic }) { model in
                let groups = DueNow.groups(model.prepTimeline().attacks(for: model.hand))
                let matches = groups.indices.filter { groups[$0].attacks.first?.measureIndex == moment.bar - 1 }
                guard matches.indices.contains(moment.group - 1) else { return }
                let i = matches[moment.group - 1], notes = groups[i].attacks
                model.phase = .playing
                model.feedback = "Play the numbered keys."
                model.showDue(notes, nextAtUs: i + 1 < groups.count ? groups[i + 1].timeUs : nil)
                model.expectedNow = Set(notes.map(\.midi))
                model.expectedHands = Self.hands(of: notes)
                model.refreshKeyboard()
            }
        } else if LaunchScreen.holdPlaying {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                self?.autoPlayWhen({ !$0.drawingMusic }) { $0.start() }
            }
        }
        if let flag = LaunchScreen.flag { autoPlayFlag(flag) }
        PerfProbe.shared?.attach(self)
        whole?.practice = self
    }

    /// The cloud build's check of a sideways drawing (`-uiAutoPlay sideways-draw`, audit finding 4): Start pressed while
    /// the music is still being drawn does nothing, and once it is drawn, how many drawings it took.
    private func checkStartWaitsForTheMusic() {
        let drawing = drawingMusic
        start()
        let refused = drawing && phase == .idle && feedback == PracticeViewModel.drawingLine
        autoPlayWhen({ !$0.drawingMusic }) { model in
            var fields: [String: Any] = ["script": "sideways-draw", "startRefused": refused]
            for (key, value) in model.notation.lastDrawing ?? [:] { fields[key] = value }
            model.app.writeAutoPlayResult(fields)
        }
    }

    /// The cloud build's checks that the music never leaves Start grey for good (16 December 2026; main's build of
    /// e260dda once waited 30 s and more): `-uiAutoPlay draw-lost-answer` loses the page's first answer, and
    /// `draw-lost-requests` every request (`NotationController`). Once the drawing is done or given up: how often it was
    /// asked for again, whether the music area gave up, and whether Start then works. `draw-replaced` asks for the music
    /// again just as it has been drawn: the first drawing's answer must not let Start go before the second is even sent.
    private func checkNeverStuckDrawing() {
        autoPlayWhen({ !$0.drawingMusic }) { model in
            let gaveUp = model.notation.errorMessage != nil
            model.start()
            var fields: [String: Any] = ["script": LaunchScreen.autoPlay ?? "", "resent": model.notation.drawResent,
                                         "gaveUp": gaveUp, "started": model.phase.isRunning]
            if LaunchScreen.autoPlay == "draw-replaced" {
                fields["replaced"] = NotationController.drawingReplaced
                fields["beforeSending"] = model.notation.lastDrawing?["beforeSending"] ?? NSNull()
            }
            model.app.writeAutoPlayResult(fields)
        }
    }

    /// Redraws the staff at the current music size, including the iPad's text size.
    func reloadNotation() {
        // A line taller than the music area is drawn smaller (not below 0.75) so the whole line fits, measured from
        // what is drawn: both staves, notes far above or below them, and finger numbers. "Larger" keeps its size and
        // scrolls, as its explanation says. The notation browser test checks every piece in five iPad window sizes.
        let size = app.progress.settings.musicSize
        let xml = notationXML
        let names = helpSettings.showChordNames
        // Which score this is, so a fit found before (here, or shipped with the app) draws it once (audit finding 4).
        // The shipped hints were measured from the music as `pianotool export-xml` writes it: a song that comes with
        // the app, with its finger numbers, for an average hand.
        let asShipped = song.origin == .bundled && handGuideLevel != .off && app.progress.settings.handSize == .average
        let fit = NotationController.FitName(key: "\(song.id)|\(names ? "chords" : "plain")|\(xml.utf8.count)",
                                             hints: !asShipped ? [] : names ? ["\(song.id)-chords", song.id] : [song.id])
        notation.load(xml: xml, zoom: NotationScale.zoom(for: size), fitFloor: size == .larger ? nil : 0.75, fit: fit)
        showRange()
        // A fresh drawing starts at the top of the page, above the first line's tempo mark; bring the passage's first
        // line back into view, or a redraw (turning the iPad, a settled layout) leaves its bass staff below the screen.
        if !phase.isRunning { notation.scrollToMeasure(firstMeasure) }
    }

    /// Settings changed the hand guide while this screen is open: redraw the fingers and the outline.
    func handGuideChanged() {
        if !isBusy { coverBeforePlaying() }
        refreshHandPosition(atUs: nil)
        reloadNotation()
        refreshHint()
    }

    /// Settings changed the hand size: chord fingers, the drawn hands and the moves all follow it.
    func handSizeChanged() {
        harmonyHintsCache = nil
        harmonyHintsGeneration += 1
        harmonyHintsPending = false
        prep.clear()   // the key has the hand size too; this only frees the old ones
        refreshHandPosition(atUs: nil)
        refreshHint()
        reloadNotation()   // the chord finger numbers on the music follow the hand size too
    }

    /// Shows the current measure's hint again, after something it depends on changed.
    private func refreshHint() {
        let measure = hintMeasure ?? firstMeasure
        hintMeasure = nil
        showHarmonyHint(measure: measure)
    }

    // MARK: Simulated piano (cloud build screenshots only)

    func press(_ pitch: Int, at delay: Double, hold: Double = 0.15) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, let on = MIDIDecoder.decode(status: 0x90, data1: UInt8(pitch), data2: 80) else { return }
            self.app.receive(on, timeUs: Clock.nowUs)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + hold) { [weak self] in
            guard let self, let off = MIDIDecoder.decode(status: 0x80, data1: UInt8(pitch), data2: 0) else { return }
            self.app.receive(off, timeUs: Clock.nowUs)
        }
    }

    /// The keys of one chord, down together and up together, at one time each. Pressed one by one, a stall of the
    /// simulator between two of them made a chord "not together", and the script played on without the app: "the whole
    /// piece" stood still in bar 13 (28 December 2026). A real piano's keys carry the time they were struck.
    func press(chord: some Sequence<Int>, at delay: Double, hold: Double = 0.15) {
        let keys = Array(chord)
        for (status, velocity, wait) in [(UInt8(0x90), UInt8(80), delay), (UInt8(0x80), UInt8(0), delay + hold)] {
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                let now = Clock.nowUs
                for key in keys {
                    guard let self, let message = MIDIDecoder.decode(status: status, data1: UInt8(key), data2: velocity) else { return }
                    self.app.receive(message, timeUs: now)
                }
            }
        }
    }

    private func runAutoPlay(_ script: String) {
        let t = makeTimeline(tempo: script.hasPrefix("rhythm") ? tempoPercent : 100)
        let groups = Dictionary(grouping: t.attacks(for: hand).strikes, by: { $0.timeUs }).sorted { $0.key < $1.key }.map { $0.value.map { $0.midi } }
        switch script {
        case "wait-one-slip", "wait-no-mistakes", "wait-disconnect", "wait-reconnect":
            mode = .wait
            start()
            // wait-disconnect: the piano drops out half way and stays away. wait-reconnect: it comes back 1.5 s later.
            let cutAt = script.hasPrefix("wait-dis") || script == "wait-reconnect" ? groups.count / 2 : Int.max
            let gap = script == "wait-reconnect" ? 2.0 : 600.0
            for (i, pitches) in groups.enumerated() {
                let delay = 0.3 + Double(i) * 0.22 + (i >= cutAt ? gap : 0)
                press(chord: pitches, at: delay)
                if i == cutAt {
                    let cutTime = 0.3 + Double(i) * 0.22 - 0.1
                    DispatchQueue.main.asyncAfter(deadline: .now() + cutTime) { [weak self] in self?.app.connectionChanged(false) }
                    if script == "wait-reconnect" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + cutTime + 1.5) { [weak self] in self?.app.connectionChanged(true) }
                    }
                }
            }
            if script == "wait-one-slip" {
                // One wrong note early on, so the screenshot shows how a slip is handled.
                press(61, at: 0.3 + 0.22 * 2 + 0.1)
            }
        case "rhythm-hands-free", "rhythm-hands-free-pedal":
            // Hands-free practice on the first measure, 80% to 85%: each take is played cleanly by startTake.
            // `-pedal`: the sustain pedal goes down just after the first take and stays down, so the next count-in must
            // wait; Stop in that pause then ends the set with the one take saved.
            mode = .rhythm
            step = nil
            firstMeasure = 0
            lastMeasure = 0
            tempoPercent = 80
            beginHandsFree(goal: 85)
            guard script == "rhythm-hands-free-pedal", let first = timeline else { break }
            let end = Double(startUs - Clock.nowUs) / 1_000_000 + Double(first.totalUs) / 1_000_000
            pedal(127, at: end + 0.2)
            // Without the pedal the next count-in would start about 2 s after the take. Stop 8 s after it, so the
            // screenshot (taken at 14 s) shows the pause.
            DispatchQueue.main.asyncAfter(deadline: .now() + end + 8.0) { [weak self] in
                guard let self else { return }
                let paused = "\(self.phase)", pausedLine = self.feedback
                self.stop()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    guard let self else { return }
                    let saved = self.app.songProgress(self.song.id)
                    self.app.writeAutoPlayResult(["script": script, "pausedPhase": paused, "pausedLine": pausedLine,
                                                  "phase": "\(self.phase)", "feedback": self.feedback, "summaryShown": self.showSummary,
                                                  "attempts": saved.attempts, "gradedRuns": saved.gradedRuns,
                                                  "recordings": self.app.traceStore.files(songId: self.song.id).count])
                    self.pedal(0, at: 0)
                }
            }
        case "touch-hint":
            // On the beat with every key let go early: clean, and the hint is about joining the notes.
            mode = .rhythm
            start()
            autoPlayRound()
        case "rhythm-mistake", "rhythm-one-slip":
            mode = .rhythm
            start()
            // The run starts after the count-in; play every note on time except wrong pitches in the second measure:
            // three (more than a slip or two: "Not yet"), or one (a slip: "Passed, with 1 slip").
            let lead = Double(startUs - Clock.nowUs) / 1_000_000
            let bar = score.measures.count > 1 ? 1 : 0
            let wrong = Set(t.attacks(for: hand).strikes.filter { $0.measureIndex == bar }.prefix(script == "rhythm-mistake" ? 3 : 1).map { $0.id })
            for a in t.attacks(for: hand).strikes {
                let pitch = wrong.contains(a.id) ? a.midi + 1 : a.midi
                press(pitch, at: lead + Double(a.timeUs) / 1_000_000, hold: max(0.08, Double(a.durationUs) / 1_000_000 * 0.9))
            }
        case "wait-hold-after-note", "wait-hold-before-shift":
            // Screenshots of one moment (hint timing): a few notes played right in Wait for me, then the hands rest, so
            // the screen holds. After-note: two notes played. Before-shift: played up to the notes just before a hand's
            // first change of place, so its line says "stay. Then …" while the dots are still on the notes due now.
            mode = .wait
            start()
            guard let session = wait else { break }
            var count = 2
            if script == "wait-hold-before-shift" {
                count = thens(session.groups).firstIndex { $0 > 0 } ?? 2
            }
            for (i, group) in session.groups.prefix(count).enumerated() {
                press(chord: group.pitches, at: 0.3 + Double(i) * 0.25)
            }
        case _ where script.hasPrefix("wait-slip-") && Int(script.dropFirst("wait-slip-".count)) != nil:
            // "wait-slip-5": as "wait-hold-5", and then the key beside the right one: the hand that stays is told its finger.
            let count = Int(script.dropFirst("wait-slip-".count)) ?? 0
            mode = .wait; passageChanged()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                self.start()
                let groups = self.wait?.groups ?? []
                for (i, group) in groups.prefix(count).enumerated() { self.press(chord: group.pitches, at: 0.3 + Double(i) * 0.25) }
                guard groups.indices.contains(count), let top = groups[count].pitches.max() else { return }
                self.press(top + 1, at: 0.8 + Double(count) * 0.25, hold: 0.3)
            }
        case _ where script.hasPrefix("wait-hold-") && Int(script.dropFirst("wait-hold-".count)) != nil:
            // Screenshots of the hand lines at one moment ("wait-hold-3"): Wait for me, whatever the step is, that many
            // groups of notes played right, then the hands rest.
            let count = Int(script.dropFirst("wait-hold-".count)) ?? 0
            mode = .wait; passageChanged()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                self.start()
                for (i, group) in (self.wait?.groups ?? []).prefix(count).enumerated() {
                    self.press(chord: group.pitches, at: 0.3 + Double(i) * 0.25)
                }
            }
        case "wait-pedal-back":
            // The pedal box ("Press", or "Lift, press" with the foot already down): Start with the pedal held; Start with it
            // up, the first bar played with the pedal down, then back to that bar. It stays there for the screenshot.
            mode = .wait
            var said: [String] = []
            pedal(127, at: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self else { return }
                self.start()
                said.append(self.pedalCue?.words ?? "")
                self.stop()
                self.pedal(0, at: 0)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self else { return }
                    self.start()
                    said.append(self.pedalCue?.words ?? "")
                    let first = self.wait?.groups.first?.attacks.first?.measureIndex ?? 0
                    let bar = (self.wait?.groups ?? []).prefix { $0.attacks.first?.measureIndex == first }
                    for (i, group) in bar.enumerated() { self.press(chord: group.pitches, at: 0.3 + Double(i) * 0.2) }
                    self.pedal(127, at: 0.4)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(bar.count) * 0.2 + 0.5) { [weak self] in
                        guard let self else { return }
                        said.append(self.pedalCue?.words ?? "")
                        self.measureTapped(first)
                        said.append(self.pedalCue?.words ?? "")
                        self.app.writeAutoPlayResult(["script": script, "said": said, "phase": "\(self.phase)", "feedback": self.feedback,
                                                      "attempts": self.app.songProgress(self.song.id).attempts])
                    }
                }
            }
        case "rhythm-hold-after-note":
            // Screenshot of one moment (hint timing): In time, the first notes played on the beat, then the run's clock
            // is stopped 0.1 s later, so the screen holds what it shows just after a correct note. Not graded.
            mode = .rhythm
            start()
            let lead = Double(startUs - Clock.nowUs) / 1_000_000
            guard let first = dueCursor?.current else { break }
            let at = lead + Double(first.timeUs) / 1_000_000
            press(chord: first.pitches, at: at, hold: 2)
            DispatchQueue.main.asyncAfter(deadline: .now() + at + 0.1) { [weak self] in
                guard let self else { return }
                self.sequencer.stop()
                // What the screen says once the music has started (audit finding 3: "Count in…" used to stay).
                self.app.writeAutoPlayResult(["script": script, "phase": "\(self.phase)", "feedback": self.feedback,
                                              "countIn": self.countInText ?? ""])
            }
        case "rhythm-pedal-held", "rhythm-late-disconnect":
            // Pedal held from before the first note to beyond the end, and the last key let go while it is still down:
            // the review's crash case. Or: every note right, then the piano drops out at 95% of the run.
            mode = .rhythm
            start()
            let lead = Double(startUs - Clock.nowUs) / 1_000_000
            let attacks = t.attacks(for: hand).strikes
            let total = Double(t.totalUs) / 1_000_000
            if script == "rhythm-pedal-held" {
                pedal(127, at: lead - 0.5)
                for a in attacks { press(a.midi, at: lead + Double(a.timeUs) / 1_000_000, hold: 0.1) }
            } else {
                for a in attacks where Double(a.timeUs) / 1_000_000 < total * 0.95 {
                    press(a.midi, at: lead + Double(a.timeUs) / 1_000_000, hold: max(0.08, Double(a.durationUs) / 1_000_000 * 0.9))
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + lead + total * 0.95) { [weak self] in self?.app.connectionChanged(false) }
            }
        case "just-play-rounds", "just-play-card", "just-play-in-time", "just-play-piece", "just-play-bars":
            autoPlayJustPlay(script)
        case _ where script.hasPrefix("by-heart"):
            autoPlayByHeart(script)
        case _ where script.hasPrefix("lead"):
            autoPlayLead(script)
        case "free-practice-pass":
            // Review R1: opened on "Whole piece, full speed", switched to the right hand and Wait, played perfectly.
            // The screen reacts to the picker changes on its next update (and, correctly, cancels anything running),
            // so start only once that has happened, as a learner would.
            hand = .right; mode = .wait; passageChanged()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                let easy = Dictionary(grouping: self.makeTimeline(tempo: 100).attacks(for: .right), by: { $0.timeUs }).sorted { $0.key < $1.key }.map { $0.value.map { $0.midi } }
                self.start()
                for (i, pitches) in easy.enumerated() { self.press(chord: pitches, at: 0.3 + Double(i) * 0.22) }
            }
        case "wait-hand-move":
            // The hand lines' screenshots: Wait for me, both hands, waiting on the notes before a change of hand place,
            // where "Then" shows (both hands at once where the piece has such a moment). The passage is the bar before
            // those notes to the bar after them.
            hand = .both; mode = .wait; step = nil
            firstMeasure = 0; lastMeasure = score.measures.count - 1
            passageChanged()
            let whole = DueNow.groups(makeTimeline(tempo: 100).attacks(for: .both)), found = thens(whole)
            // Three bars on their own can put a hand elsewhere than the whole piece does, and have no "Then": the next
            // such moment then (Minuet in G: not bars 1 and 2, but 1 to 3).
            var tried: Set<Int> = []
            for at in found.indices.filter({ found[$0] > 0 }).sorted(by: { (-found[$0], $0) < (-found[$1], $1) }) {
                let bar = whole[at].measureIndex
                guard tried.insert(bar).inserted else { continue }
                firstMeasure = max(0, bar - 1); lastMeasure = min(score.measures.count - 1, bar + 1)
                passageChanged()
                if thens(DueNow.groups(makeTimeline(tempo: 100).attacks(for: .both))).contains(where: { $0 > 0 }) { break }
            }
            guard !tried.isEmpty else { break }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                let groups = DueNow.groups(self.makeTimeline(tempo: 100).attacks(for: .both)), shown = self.thens(groups)
                guard let stopAt = shown.firstIndex(of: shown.max() ?? 0) else { return }
                self.start()
                for (i, group) in groups.prefix(stopAt).enumerated() { for a in group.attacks.strikes { self.press(a.midi, at: 0.3 + Double(i) * 0.22) } }
            }
        case "wait-easier-grey":
            // An easier step: the kept notes in order, each with the grey notes written at the same moment pressed
            // just before it. Grey notes must be neither mistakes nor credit.
            mode = .wait
            start()
            let grey = Dictionary(grouping: t.droppedAttacks, by: { $0.timeUs })
            let times = Dictionary(grouping: t.attacks(for: hand), by: { $0.timeUs }).keys.sorted()
            for (i, time) in times.enumerated() {
                let delay = 0.3 + Double(i) * 0.22
                for a in grey[time] ?? [] { press(a.midi, at: delay - 0.06, hold: 0.1) }
                press(chord: groups[i], at: delay)
            }
        case "stop-in-tail":
            // Review R6: a passing wait-mode run with the last key still held, then Stop during the release tail.
            mode = .wait
            start()
            for (i, pitches) in groups.enumerated() {
                let last = i == groups.count - 1
                press(chord: pitches, at: 0.3 + Double(i) * 0.22, hold: last ? 4.0 : 0.15)
            }
            let stopAt = 0.3 + Double(groups.count - 1) * 0.22 + 0.5
            DispatchQueue.main.asyncAfter(deadline: .now() + stopAt) { [weak self] in self?.stop() }
            // Well after the old 1.5 s deadline: record what was saved. Nothing should have been.
            DispatchQueue.main.asyncAfter(deadline: .now() + stopAt + 3.0) { [weak self] in
                guard let self else { return }
                let saved = self.app.songProgress(self.song.id)
                self.app.writeAutoPlayResult(["script": script, "attempts": saved.attempts, "gradedRuns": saved.gradedRuns,
                                              "summaryShown": self.showSummary, "phase": "\(self.phase)",
                                              "recordings": self.app.traceStore.files(songId: self.song.id).count])
            }
        case "rhythm-compare", "rhythm-compare-open", "rhythm-compare-choices", "wait-compare", "wait-compare-back", "wait-compare-open", "rhythm-compare-playing":
            autoPlayComparison(script, groups: groups)
        case "rhythm-transition", "rhythm-transition-narrow":
            autoPlayTransition(script)
        case "wait-help-me-fix", "wait-help-me-fix-open":
            // "Help me fix this": the one-slip run, then the drill from its result, skipping the demonstration (Play now).
            // `-open` presses one wrong key in the drill and stays there, for the screenshots of the sheet. The full script
            // plays the bar three times (the wrong key in the first take resets the count), lets the sheet bring back the
            // passage, and plays it without mistakes. Only the two real runs are saved; the drill saves nothing.
            mode = .wait
            start()
            for (i, pitches) in groups.enumerated() { press(chord: pitches, at: 0.3 + Double(i) * 0.22) }
            press(61, at: 0.3 + 0.22 * 2 + 0.1)
            autoPlayWhen({ $0.offersPitchLesson }) { model in
                model.openPitchLesson()
                model.autoPlayWhen({ $0.pitchLesson?.phase == .listening }) { model in
                    guard let player = model.pitchLesson else { return }
                    player.beginTake()
                    let bar = Dictionary(grouping: player.drill.attacks, by: { $0.timeUs }).sorted { $0.key < $1.key }
                        .map { $0.value.map { $0.midi } }
                    let written = Set(bar.joined())
                    let wrong = ((bar.first?.max() ?? 60) + 1...127).first { !written.contains($0) } ?? 127
                    if script.hasSuffix("-open") { model.press(wrong, at: 0.3); return }
                    let take = Double(bar.count) * 0.22 + 0.6
                    for t in 0..<3 {
                        let begin = 0.3 + Double(t) * take
                        for (i, pitches) in bar.enumerated() { model.press(chord: pitches, at: begin + Double(i) * 0.22, hold: 0.12) }
                        if t == 0 { model.press(wrong, at: begin + 0.08, hold: 0.06) }
                    }
                    // The sheet closes by itself after the second clean take and starts the passage again.
                    model.autoPlayWhen({ $0.pitchLesson == nil && $0.phase == .playing }) { model in
                        for (i, pitches) in groups.enumerated() { model.press(chord: pitches, at: 0.6 + Double(i) * 0.22) }
                    }
                }
            }
        default:
            break
        }
    }

    /// "Hear the difference" after a run with one wrong key and, in time, one late note. `-open` and `-playing` leave the
    /// sheet open for the screenshots. The full scripts play all three choices, stop one when the piano disconnects, and
    /// check that nothing was saved or changed before Practise opens the bars.
    /// Just play, opened as the song page opens it (`practice:<song>@play`), and from a step for `just-play-bars`.
    private func autoPlayJustPlay(_ script: String) {
        func result(_ extra: [String: Any]) {
            let saved = app.songProgress(song.id)
            var fields: [String: Any] = ["script": script, "bars": barsTitle, "phase": "\(phase)", "feedback": feedback,
                                         "cardShown": showSummary, "canAsk": canShowLastRound, "attempts": saved.attempts,
                                         "recordings": app.traceStore.files(songId: song.id).count]
            fields.merge(extra) { _, new in new }
            app.writeAutoPlayResult(fields)
        }
        /// The chords of the bars on screen, in order.
        func chords() -> [[Int]] {
            Dictionary(grouping: passageTimeline(tempo: 100).attacks(for: hand).strikes, by: \.timeUs).sorted { $0.key < $1.key }.map { $0.value.map(\.midi) }
        }
        switch script {
        case "just-play-rounds", "just-play-card":
            // Four bars, twice through and half of a third time, then Stop. The last notes of a round are let go only after
            // the next round's first ones are pressed, as when playing joined.
            chooseBars { $0.choose(bars: 4) }
            let round = chords()
            start()
            let keys: [[Int]] = round + round + Array(round.prefix(round.count / 2))
            for (i, chord) in keys.enumerated() {
                let after = i + 1 < keys.count ? keys[i + 1] : [], endsRound = (i + 1) % round.count == 0
                for p in chord { press(p, at: 0.3 + Double(i) * 0.25, hold: endsRound && !after.contains(p) ? 0.4 : 0.15) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(keys.count) * 0.25 + 0.6) { [weak self] in
                guard let self else { return }
                let played = "\(self.phase)", line = self.feedback
                self.stopPressed()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self else { return }
                    if script == "just-play-card" { self.showLastRound() }
                    result(["playedPhase": played, "playedLine": line, "rounds": self.rounds,
                            "result": self.report?.result.rawValue ?? "", "mistakes": self.report?.mistakeCount ?? -1])
                }
            }
        case "just-play-in-time":
            // One bar in time, twice, each round played on the beat; Stop in the third count-in.
            mode = .rhythm
            modeChanged()
            chooseBars { $0.choose(bars: 1) }
            start()
            autoPlayRound()
            autoPlayWhen({ $0.rounds == 1 && $0.phase == .countIn }) { model in
                model.autoPlayRound()
                model.autoPlayWhen({ $0.rounds == 2 && $0.phase == .countIn }) { model in
                    model.stopPressed()
                    result(["rounds": model.rounds])
                }
            }
        case "just-play-piece":
            // The whole piece once: it stops at the end by itself, still without a card.
            start()
            for (i, chord) in chords().enumerated() { press(chord: chord, at: 0.3 + Double(i) * 0.2) }
            autoPlayWhen({ $0.phase == .finished }, tries: 400) { model in result(["rounds": model.rounds]) }
        default:
            // Bars chosen by tapping on a step's screen: they stay four; a later tap ends them; a tap further on while
            // playing carries on from there; Back returns to the step.
            let opened = step?.id ?? ""
            measureTapped(4)
            let tapped = barsTitle, left = step == nil && justPlaying
            measureTapped(5)
            let ended = barsTitle
            start()
            measureTapped(8)
            let jumped = barsTitle, playing = phase == .playing
            stopPressed()
            let back = wayBackTitle ?? ""
            goBack()
            result(["tapped": tapped, "ended": ended, "jumped": jumped, "playing": playing, "leftStep": left, "backTitle": back,
                    "backOnStep": step?.id == opened && !justPlaying && !opened.isEmpty])
            // Then on screen for the screenshot: the bars tapped, with the way back.
            measureTapped(4)
        }
    }

    /// The In time round just counted in, played on the beat.
    func autoPlayRound(wrongIn bar: Int? = nil) {
        guard let t = timeline else { return }
        let lead = Double(startUs - Clock.nowUs) / 1_000_000
        for a in t.attacks(for: hand).strikes {
            press(a.midi + (a.measureIndex == bar ? 1 : 0), at: lead + Double(a.timeUs) / 1_000_000, hold: max(0.08, Double(a.durationUs) / 1_000_000 * 0.85))
        }
    }

    private func autoPlayComparison(_ script: String, groups: [[Int]]) {
        let waiting = script.hasPrefix("wait")
        mode = waiting ? .wait : .rhythm
        start()
        if waiting {
            for (i, pitches) in groups.enumerated() { press(chord: pitches, at: 0.3 + Double(i) * 0.22) }
            press((groups[min(2, groups.count - 1)].max() ?? 60) + 1, at: 0.3 + 0.22 * 2 - 0.1)
        } else {
            let t = makeTimeline(tempo: tempoPercent)
            let lead = Double(startUs - Clock.nowUs) / 1_000_000
            for (i, a) in t.attacks(for: hand).strikes.enumerated() {
                press(a.midi + (i == 2 ? 1 : 0), at: lead + Double(a.timeUs + (i == 5 ? 130_000 : 0)) / 1_000_000,
                      hold: max(0.08, Double(a.durationUs) / 1_000_000 * 0.8))
            }
        }
        autoPlayWhen({ $0.canCompareRun }) { model in
            let progress = model.app.progress, result = model.report, spec = model.currentSpec, stepId = model.step?.id
            let recordings = model.app.traceStore.files(songId: model.song.id).count
            model.openComparison()
            guard let player = model.comparison else { return }
            let unchanged = { (model: PracticeViewModel) in
                model.app.progress == progress && model.report == result && model.currentSpec == spec && model.step?.id == stepId
                    && model.app.traceStore.files(songId: model.song.id).count == recordings
            }
            model.autoPlayWhen({ _ in !player.notation.isDrawing }) { model in
                if script.hasSuffix("-open") || script.hasSuffix("-choices") { return }
                if script.hasSuffix("-playing") {
                    player.play(.mine)
                    model.autoPlayWhen({ _ in player.keyMarks.values.contains(.wrong) }) { _ in player.holdForScreenshot() }
                    return
                }
                if script.hasSuffix("-back") {
                    // Back to result while it plays: silent, and the run kept. A change of passage then drops the run for
                    // both buttons at once, so nothing can be compared with other settings.
                    player.play(.mine)
                    model.autoPlayWhen({ _ in !player.keyMarks.isEmpty }) { model in
                        player.stop()
                        model.comparison = nil
                        let silent = !player.isPlaying && player.keyMarks.isEmpty
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak model] in
                            guard let model else { return }
                            let kept = unchanged(model) && model.canHearRun && model.canCompareRun
                            model.hand = .right
                            model.passageChanged()
                            let dropped = model.heardRun == nil && !model.canHearRun && !model.canCompareRun
                            model.openComparison()
                            model.app.writeAutoPlayResult(["script": script, "silentOnBack": silent, "resultKept": kept,
                                                           "runDropped": dropped, "staysClosed": model.comparison == nil])
                        }
                    }
                    return
                }
                player.play(.compare)
                model.autoPlayWhen({ _ in player.state == .playing(.example) }) { model in
                    model.press(60, at: 0)
                    model.autoPlayWhen({ _ in !player.isPlaying }) { model in
                        player.play(.example)
                        model.autoPlayWhen({ _ in !player.keyMarks.isEmpty }) { model in
                            model.connectionChanged(false)
                            let silent = !player.isPlaying && player.keyMarks.isEmpty && player.stopLine != nil
                            let kept = unchanged(model) && model.showSummary
                            let wanted = player.practice, headline = player.comparison.headline
                            model.practiseFromComparison(player)
                            model.autoPlayWhen({ $0.comparison == nil && ($0.phase == .playing || $0.phase == .countIn) }) { model in
                                let opened = model.firstMeasure == wanted.firstMeasure && model.lastMeasure == wanted.lastMeasure
                                    && model.tempoPercent == wanted.tempoPercent && model.mode == spec.mode && model.hand == spec.hand
                                let dropped = model.heardRun == nil && !model.canCompareRun
                                model.stop()
                                model.app.writeAutoPlayResult([
                                    "script": script, "headline": headline, "stoppedOnDisconnect": silent, "nothingChanged": kept,
                                    "practiceOpened": opened, "runDropped": dropped, "practiceSpeed": wanted.tempoPercent,
                                    "savedNothing": model.app.progress == progress
                                        && model.app.traceStore.files(songId: model.song.id).count == recordings,
                                    "gradedRuns": model.app.songProgress(model.song.id).gradedRuns,
                                ])
                            }
                        }
                    }
                }
            }
        }
    }

    private func autoPlayTransition(_ script: String) {
        start()
        autoPlayTransitionNotes(in: makeTimeline(tempo: tempoPercent), starting: startUs, late: true)
        autoPlayWhen({ $0.showSummary }) { model in
            let noOfferOnFirstRun = model.offeredTransitionBar == nil
            model.tryAgain()
            model.autoPlayTransitionNotes(in: model.makeTimeline(tempo: model.tempoPercent), starting: model.startUs, late: true)
            model.autoPlayWhen({ $0.offeredTransitionBar == 4 }) { model in
                let before = model.app.progress
                let beforeRecordings = model.app.traceStore.files(songId: model.song.id).count
                model.openTransitionLesson()
                guard let player = model.transitionLesson else { return }
                if script == "rhythm-transition-narrow" {
                    model.autoPlayWhen({ _ in player.phase == .listening }) { model in
                        player.pause()
                        model.app.writeAutoPlayResult(["script": script, "firstRunHadNoOffer": noOfferOnFirstRun,
                                                       "arrivalBar": player.rightBar, "slowSpeed": player.speed,
                                                       "shortAttacks": player.drill.timeline.attacks(for: player.spec.hand).count,
                                                       "exerciseSavedNothing": model.app.progress == before])
                    }
                    return
                }
                // Cancel a take during the count-in, then check the original result and replay before reopening it.
                model.autoPlayWhen({ _ in
                    if case .countIn = player.phase { return true }
                    return false
                }) { model in
                    player.pause()
                    model.transitionLesson = nil
                    model.autoPlayWhen({ $0.transitionLesson == nil && $0.showSummary }) { model in
                        let keptResult = model.canHearRun && model.app.progress == before
                        // Let the dismissed sheet finish its transition before opening it again.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak model] in
                            guard let model else { return }
                            model.openTransitionLesson()
                            guard let player = model.transitionLesson else { return }
                            model.autoPlayTransitionTake(player, after: 0, remaining: 4)
                            model.autoPlayWhen({ _ in player.canReturn }) { model in
                                let noExerciseSaves = model.app.progress == before
                                    && model.app.traceStore.files(songId: model.song.id).count == beforeRecordings
                                model.finishTransitionLesson(player)
                                model.autoPlayWhen({ $0.phase == .countIn && $0.transitionLesson == nil }) { model in
                                    let restored = model.currentSpec == player.spec
                                    model.autoPlayTransitionNotes(in: model.makeTimeline(tempo: model.tempoPercent), starting: model.startUs)
                                    model.autoPlayWhen({ $0.showSummary }) { model in
                                        let progress = model.app.songProgress(model.song.id)
                                        model.app.writeAutoPlayResult([
                                            "script": script, "firstRunHadNoOffer": noOfferOnFirstRun, "cancellationKeptResult": keptResult,
                                            "arrivalBar": player.rightBar, "exerciseSavedNothing": noExerciseSaves, "restoredTask": restored,
                                            "result": model.report?.result.rawValue ?? "", "praise": model.transitionPraise ?? "",
                                            "gradedRuns": progress.gradedRuns,
                                            "recordings": model.app.traceStore.files(songId: model.song.id).count,
                                        ])
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func autoPlayTransitionTake(_ player: TransitionLessonPlayer, after prior: Int64, remaining: Int) {
        guard remaining > 0 else { return }
        autoPlayWhen({ _ in
            if case .countIn = player.phase { return player.startUs > prior }
            return false
        }) { model in
            let start = player.startUs
            model.autoPlayTransitionNotes(in: player.drill.timeline, starting: start)
            model.autoPlayTransitionTake(player, after: start, remaining: remaining - 1)
        }
    }

    private func autoPlayTransitionNotes(in timeline: PassageTimeline, starting start: Int64, late: Bool = false) {
        let lead = Double(start - Clock.nowUs) / 1_000_000
        let lateAt = late && timeline.measureStartsUs.count > 4 ? timeline.measureStartsUs[4] : -1
        for note in timeline.attacks(for: hand).strikes {
            let delay = Double(note.timeUs + (note.timeUs == lateAt ? 120_000 : 0)) / 1_000_000
            press(note.midi, at: max(0, lead + delay), hold: 0.10)
        }
    }

    /// Scripted runs only: checks four times a second until `ready`, then acts. Gives up after a minute.
    func autoPlayWhen(_ ready: @escaping (PracticeViewModel) -> Bool, tries: Int = 240,
                              then act: @escaping (PracticeViewModel) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { return }
            if ready(self) { act(self) } else if tries > 0 { self.autoPlayWhen(ready, tries: tries - 1, then: act) }
        }
    }

    private func pedal(_ value: Int, at delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, delay)) { [weak self] in
            guard let self, let m = MIDIDecoder.decode(status: 0xB0, data1: 64, data2: UInt8(value)) else { return }
            self.app.receive(m, timeUs: Clock.nowUs)
        }
    }

    /// The notation to draw. Bundled songs and songs made from chords show their draft finger numbers, with the hand guide's suggested fingers on
    /// chords (at the chosen hand size); with the hand guide off, the app's own fingering is left out. Imported files
    /// keep the fingering they came with.
    private var notationXML: String {
        let names = helpSettings.showChordNames
        let hideFingers = handGuideLevel == .off
            && (song.origin != .imported || (hideHandGuide && song.score.notes.contains(where: { $0.finger != nil })))
        return song.notation(chordNames: names, fingering: !hideFingers, handSize: app.progress.settings.handSize)
    }

    /// The app went to the background (home screen, another app). iOS pauses it, so an in-time run or Listen cannot
    /// keep the beat: stop it like the Stop button, which records nothing. Without this, the paused stretch came back
    /// as a burst of clicks and notes and was graded as missed notes and saved. Wait for me simply waits.
    func appLeft() {
        tapReturn = nil
        leadLeftApp()
        if handsFree != nil { stop(); return }
        pendingReturn = nil
        pitchLesson?.pause()
        transitionLesson?.pause()
        comparison?.stop("Stopped when you left the app.")
        let inTime = mode == .rhythm && (phase == .countIn || phase == .playing || phase == .betweenTakes)
        guard inTime || phase == .demo else { return }
        stop()
        if inTime && justPlaying { feedback = "Stopped when you left the app. Press Start to go on."; return }
        feedback = inTime ? "Stopped when you left the app. Nothing was saved. Press Start to play again." : "Listening stopped when you left the app."
    }

    /// Piano keys and the connection come to this screen.
    private func attachInput() {
        app.practiceHandler = { [weak self] message, timeUs in self?.handle(message, timeUs: timeUs) }
        app.practiceConnectionHandler = { [weak self] connected in self?.connectionChanged(connected) }
    }

    func disappear() {
        leadCloses()
        tapReturn = nil
        pendingReturn = nil
        pitchLesson?.pause()
        transitionLesson?.pause()
        comparison?.stop()
        stop()
        app.practiceHandler = nil
        app.practiceConnectionHandler = nil
    }

    var openingHint: String {
        if let byHeart, app.isPianoConnected { return byHeart.openingLine }
        if justPlaying && step == nil {
            guard app.isPianoConnected else { return "Connect your piano to play. You can still listen to the demonstration." }
            return barsHint
        }
        if !app.isPianoConnected { return "Connect your piano to be graded. You can still listen to the demonstration." }
        if step?.kind == .listen { return "Press Listen to hear the piece." }
        if easier != nil {
            return "Grey notes are left out and not graded. Press Start; the music waits for you."
        }
        return mode == .wait ? "Press Start. The music waits until you play the right notes." : "Press Start. After the count-in, play in time with the beat."
    }

    func apply(step newStep: LearningStep) {
        stop()
        endJustPlay()
        step = newStep
        firstMeasure = newStep.firstMeasure; lastMeasure = newStep.lastMeasure
        hand = newStep.hand; mode = newStep.mode; tempoPercent = newStep.tempoPercent
        coach.reset()
        startMixIfNeeded()
        passageChanged()
        feedback = newStep.detail
    }

    /// The step's own hand, mode and speed, after the controls were changed away from them. The passage and a mix's
    /// order stay as they are.
    func restoreStepSettings() {
        guard let step, !isBusy else { return }
        hand = step.hand; mode = step.mode; tempoPercent = step.tempoPercent
        passageChanged()
        feedback = step.detail
    }

    /// `keepsMarks`: in a lesson the last turn's marks stay on the music until the next one begins to sound.
    func passageChanged(keepsMarks: Bool = false) {
        if transitionContext != transitionContextNow { resetTransitionHistory() }
        transitionOffer = nil
        checkingTransition = nil
        if handsFreeResult != nil { handsFreeResult = nil }
        rounds = 0
        lastRound = nil
        // A change of passage, hand, mode or speed ends any attempt in progress; its callbacks become stale.
        if isBusy { stop() }
        life.cancel()
        if lastMeasure < firstMeasure { lastMeasure = firstMeasure }
        passageMode = mode
        hideResult()
        if !keepsMarks { notation.clearMarks() }
        showRange()
        notation.scrollToMeasure(firstMeasure)
        report = nil; suggestion = nil; technique = nil; heardRun = nil
        phase = .idle
        timeline = nil
        timelineMade = nil
        byHeartPassageChanged()
        refreshHandPosition(atUs: nil)
        refreshKeyboard()
        hintMeasure = nil   // a new hand or passage can change which fingering tip applies
        showHarmonyHint(measure: firstMeasure)
    }

    /// Changes only when the measure does: a dictionary lookup, nothing per key press.
    private func showHarmonyHint(measure: Int) {
        guard hintMeasure != measure, byHeart == nil else { return }
        hintMeasure = measure
        var hint = harmonyHints[measure]
        let tip = fingeringTip(in: hint)
        hint?.showFingering(tip)
        if harmonyHint != hint { harmonyHint = hint }
    }

    /// The fingering line for the strip: nothing when the hand guide is off; otherwise the first tip for the hand
    /// being practised, leaving out a change of hand place that this passage's own lines do not say in the same words
    /// (its first note, for one), so the strip and the hand line never disagree.
    private func fingeringTip(in hint: HarmonyHint?) -> FingeringTip? {
        guard let hint, handGuideLevel != .off else { return nil }
        let captions = captionsPrepared()
        return hint.fingeringTips.first { tip in
            (hand == .both || (hand == .right) == (tip.hand == .right)) && (tip.moveNoteId.map { captions.says(tip.text, onNote: $0) } ?? true)
        }
    }

    private func measureTapped(_ measure: Int) {
        guard score.measures.indices.contains(measure) else { return }
        if byHeart != nil, byHeartTapped(measure) { return }
        // The lesson chooses the bars: a tap only goes back, during a turn.
        if lead != nil, phase != .playing && phase != .countIn { return }
        if phase == .playing || phase == .countIn || (justPlaying && phase == .betweenTakes) {
            seekWhilePlaying(to: measure)
            return
        }
        // Before a run, a tap chooses where to start and keeps the number of bars (`BarChoice`); a tap on a later bar
        // then ends the passage there. During a demonstration or a disconnect it does not.
        guard !isBusy else { return }
        // While the result shows, a tap on the music (to look at a mark, say) must not throw away the result and the
        // step. Choosing bars works again once the result is closed, or after the next Start.
        guard !showSummary else { return }
        chooseBars { $0.tap(measure) }
    }

    /// Passage time the run has reached. During a count-in this is where the notes will come back in.
    private func musicalPlayheadUs() -> Int64 {
        if phase == .countIn { return resumeAtUs ?? 0 }
        if mode == .wait { return wait?.currentGroup?.timeUs ?? timeline?.totalUs ?? 0 }
        return max(0, Clock.nowUs - startUs)
    }

    private func seekWhilePlaying(to measure: Int) {
        guard let t = timeline else { return }
        if phase == .betweenTakes { return playOn(from: measure) }
        let decision = ScoreSeek.decide(tappedMeasure: measure, playing: true, passageFirst: firstMeasure, passageLast: lastMeasure,
                                        playheadUs: musicalPlayheadUs(), timeline: t, hand: hand,
                                        waitingAtUs: mode == .wait ? wait?.currentGroup?.timeUs : nil)
        switch decision {
        case .ignore(let reason):
            if byHeart != nil {
                if reason == .outsideStep || reason == .ahead { feedback = "Tap a bar you have just played to go back to it." }
                return
            }
            // Just play: a tap further on, or outside the bars chosen, plays on from there. Nothing is being passed.
            if justPlaying, reason == .outsideStep || reason == .ahead { return playOn(from: measure) }
            switch reason {
            case .outsideStep:
                feedback = lead != nil ? "That bar is not in this turn. Tap a bar you have played to go back to it."
                    : "That bar is outside this step. Tap inside the highlighted part to go back."
            case .ahead:
                feedback = "Tap an earlier bar to go back. Tapping ahead won't skip the music."
            case .notPlaying, .alreadyThere, .noSuchMeasure:
                break
            }
        case .jump(let jump):
            let now = ProcessInfo.processInfo.systemUptime
            if lastSeekMeasure == jump.measureIndex, now - lastSeekAt < 0.45 { return }
            lastSeekMeasure = jump.measureIndex
            lastSeekAt = now
            jumpBack(to: jump)
        }
    }

    /// Snap to the start of `jump` and carry on. The attempt stays the same one: going back does not start a new grade.
    private func jumpBack(to jump: ScoreSeek.Jump) {
        if mode == .wait {
            guard var session = wait, session.rewind(toTimeUs: jump.timeUs) else { return }
            wait = session
        }
        seq += 1
        events.append(PerformanceEvent(seq: seq, type: .seek, timeUs: jump.timeUs))
        wentBackTo = jump.timeUs
        slipped = false
        recent.startOver()
        notation.clearMarks()
        litAttacks = []
        wrongHeld = []
        correctHeld = []
        expectedNow = []
        setPedalCue(nil)
        pedalCues.startOver()
        byHeartWentBack()
        for note in soundingDemo { app.noteOff(note) }
        soundingDemo = []
        if let t = timeline, t.totalUs > 0 { progressFraction = min(1, Double(jump.timeUs) / Double(t.totalUs)) }
        let number = score.measures[jump.measureIndex].number
        if mode == .wait {
            feedback = "Back to bar \(number). \(waitLine)"
            updateWaitCursor()
            refreshKeyboard()
        } else {
            sequencer.stop()
            resumeAtUs = jump.timeUs
            feedback = "Back to bar \(number)."
            refreshKeyboard()
            beginRhythm(fromUs: jump.timeUs, countMeasure: jump.measureIndex)
        }
    }

    // MARK: Just play

    /// The bars on screen as a choice of a start and a number of bars. Kept while the passage is the one it chose, so a
    /// start tapped near the end still remembers how many bars were asked for.
    var bars: BarChoice {
        if let barsChosen, barsChosen.first == firstMeasure, barsChosen.last == lastMeasure { return barsChosen }
        return BarChoice(first: firstMeasure, last: lastMeasure, measureCount: score.measures.count,
                         hasPickup: score.measures.first?.isPickup ?? false)
    }

    /// Screens whose runs belong to someone else (a lesson's exercise, a plan, a check, today's focus) keep their result
    /// after every run. Bars can still be chosen there.
    var allowsJustPlay: Bool {
        onExerciseFinished == nil && onAttemptCompleted == nil && !unassisted && !hideHandGuide && !guidedFocus
    }

    func measureNumber(_ index: Int) -> String {
        score.measures.indices.contains(index) ? score.measures[index].number : "\(index + 1)"
    }

    /// "Bars 5–8", "Whole piece".
    var barsTitle: String {
        JustPlay.title(first: measureNumber(firstMeasure), last: measureNumber(lastMeasure), wholePiece: bars.isWholePiece)
    }

    /// The line under the music before playing: which bars Start plays, and how to end them elsewhere.
    private var barsHint: String {
        bars.choosingEnd && firstMeasure < score.measures.count - 1
            ? "\(barsTitle). Press Start, or tap a later bar to end there."
            : (mode == .wait ? "\(barsTitle). Press Start; the music waits for you." : "\(barsTitle). Press Start and play after the count-in.")
    }

    /// Leaves the step for good or for now; the bars strip offers the way back.
    private func leaveStep() {
        if let step, allowsJustPlay { leftStep = step }
        step = nil
        mix = nil
        if allowsJustPlay && !justPlaying { justPlaying = true }
    }

    private func endJustPlay() {
        leftStep = nil
        widerPassage = nil
        barsChosen = nil
        if justPlaying { justPlaying = false }
    }

    /// "Just play" on a step's screen: the same bars, hand, mode and speed, without the step.
    func justPlay() {
        guard allowsJustPlay, !isBusy else { return }
        leaveStep()
        passageChanged()
        feedback = openingHint
    }

    /// Every way of choosing bars: a tap on the music, the strip, the Loop panel. Leaves the step.
    func chooseBars(_ change: (inout BarChoice) -> Void) {
        guard !isBusy else { return }
        var choice = bars
        change(&choice)
        leaveStep()
        widerPassage = nil
        firstMeasure = choice.first; lastMeasure = choice.last
        barsChosen = choice
        passageChanged()
        feedback = app.isPianoConnected ? barsHint : openingHint
    }

    /// During Just play, a tap further on: carry on from there with the same number of bars.
    private func playOn(from measure: Int) {
        var choice = bars
        choice.start(at: measure)
        firstMeasure = choice.first; lastMeasure = choice.last
        barsChosen = choice
        widerPassage = nil
        passageChanged()
        start()
        if phase.isRunning { feedback = "From bar \(measureNumber(measure))." }
    }

    /// One bar, or a few, taken out of the passage to practise (from the result or "Hear the difference"). The strip
    /// keeps the way back to the passage they came from.
    private func narrow(to first: Int, _ last: Int) {
        let before = currentSpec
        let wasStep = step != nil
        leaveStep()
        if !wasStep && allowsJustPlay && widerPassage == nil { widerPassage = before }
        firstMeasure = first; lastMeasure = last
    }

    /// The strip's way back: the wider passage first, then the step that was left.
    var wayBackTitle: String? {
        if let widerPassage {
            let whole = widerPassage.firstMeasure == 0 && widerPassage.lastMeasure == score.measures.count - 1
            let title = JustPlay.title(first: measureNumber(widerPassage.firstMeasure), last: measureNumber(widerPassage.lastMeasure),
                                       wholePiece: whole)
            return "Back to \(title.prefix(1).lowercased())\(title.dropFirst())"
        }
        return leftStep == nil ? nil : "Back to the step"
    }

    func goBack() {
        guard !isBusy else { return }
        if let wide = widerPassage {
            widerPassage = nil
            firstMeasure = wide.firstMeasure; lastMeasure = wide.lastMeasure
            hand = wide.hand; mode = wide.mode; tempoPercent = wide.tempoPercent
            barsChosen = nil
            passageChanged()
            feedback = openingHint
        } else if let leftStep {
            apply(step: leftStep)
        }
    }

    /// "How it went": the last full round can be looked at whenever nothing is playing.
    var canShowLastRound: Bool { lastRound != nil && !isBusy && !showSummary }

    /// The last full round's result, as its card and its marks on the music would have been.
    func showLastRound() {
        guard let round = lastRound, !isBusy else { return }
        notation.clearMarks()
        markMusic(round.report)
        report = round.report; suggestion = round.suggestion; technique = round.technique
        pedalReport = round.pedalReport; pedalUnused = round.pedalUnused; reviewNote = round.reviewNote
        cue = round.cue; slipLine = round.slipLine; heardRun = round.heardRun
        notation.outlineMeasure(round.report.troubleMeasures.first)
        phase = .finished
        feedback = round.suggestion.message
        showSummary = true
    }

    /// A round was just saved like any run. Goes round again, or stops with a line; no card either way.
    private func continueJustPlay(after result: AttemptReport, spec: AttemptSpec, advice: Suggestion) -> Bool {
        guard justPlaying, step == nil, handsFreeResult == nil else { return false }
        if byHeart != nil { return continueByHeart(after: result, spec: spec) }
        // No bar to work on is pointed out unasked.
        notation.outlineMeasure(nil)
        showHarmonyHint(measure: firstMeasure)
        if result.result != .interrupted && heardRun != nil {
            rounds += 1
            lastRound = RoundResult(report: result, suggestion: advice, technique: technique, pedalReport: pedalReport,
                                    pedalUnused: pedalUnused, reviewNote: reviewNote, cue: cue, slipLine: slipLine, heardRun: heardRun)
        }
        if stoppingInTail {
            phase = .finished
            feedback = JustPlay.stoppedLine(rounds: rounds)
            return true
        }
        switch JustPlay.next(after: result, length: bars.length, heardNotes: heardRun != nil) {
        case .stop(let why):
            phase = .finished
            feedback = JustPlay.line(why)
        case .again where spec.mode == .wait:
            start(silencing: false)
            if phase == .playing { feedback = againLine }
        case .again:
            phase = .betweenTakes
            feedback = againLine
            checkRoundPause(HandsFreePause(now: Self.now), token: attemptToken, played: spec)
        }
        return true
    }

    /// The Stop button. Pressed just as a round ends, with the last note still down, it keeps that round.
    func stopPressed() {
        guard justPlaying, handsFree == nil, phase == .observing else { return stop() }
        stoppingInTail = true
        endTail()
        stoppingInTail = false
    }
    private(set) var stoppingInTail = false

    private var againLine: String { byHeart != nil ? byHeartRun.news ?? "" : JustPlay.againLine(bar: measureNumber(firstMeasure)) }

    /// In time: the next count-in waits until the keys and the pedal are up, as in hands-free practice.
    func checkRoundPause(_ pause: HandsFreePause, token: Int, played: AttemptSpec) {
        guard phase == .betweenTakes, attemptToken == token, handsFree == nil else { return }
        var gate = pause
        switch gate.check(now: Self.now, valid: canStart && justPlaying && currentSpec == played && !showSummary,
                          released: app.readyForCountIn) {
        case .cancel:
            finishPause()
            return
        case .start:
            start()
            return
        case .release:
            let line = "Lift the keys and pedal for the next count-in."
            if feedback != line { feedback = line }
        case .wait:
            if feedback != againLine { feedback = againLine }
        }
        let next = gate
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.checkRoundPause(next, token: token, played: played)
        }
    }

    /// The range of piano keys worth drawing for this passage (`KeyboardRange.forPassage`), worked out again only when
    /// the passage changes: the screen reads it on every update, which includes every key press during a run.
    var keyboardRange: ClosedRange<Int> {
        // A lesson's keyboard stays the same from turn to turn.
        if let bars = leadRun.keyboard { return keyboardRangeMemo.range(score, firstMeasure: bars.lowerBound, lastMeasure: bars.upperBound) }
        return keyboardRangeMemo.range(score, firstMeasure: firstMeasure, lastMeasure: lastMeasure)
    }

    /// The passage placed in time. In an easier step, only its kept notes are left to play (worked out once per run).
    private func passageTimeline(tempo: Int) -> PassageTimeline {
        let t = score.timeline(passage: score.passage(measures: firstMeasure, lastMeasure), tempoPercent: tempo)
        guard let keptNoteIds else { return t }
        return t.keeping(noteIds: keptNoteIds)
    }

    private func makeTimeline(tempo: Int) -> PassageTimeline {
        let t = passageTimeline(tempo: tempo)
        timeline = t
        timelineMade = (firstMeasure, lastMeasure, tempo)
        refreshHandPosition(atUs: nil)
        return t
    }

    /// What the guide and hints are worked out from now: the stored timeline's passage and speed, or, when the passage
    /// has not been started, the passage chosen at the speed chosen, as `prepTimeline` places it.
    private var prepKey: PassagePrepKey {
        let made = timelineMade ?? (firstMeasure, lastMeasure, tempoPercent)
        return PassagePrepKey(firstMeasure: made.first, lastMeasure: made.last, tempoPercent: made.tempo, hand: hand,
                              handSize: app.progress.settings.handSize)
    }

    /// The timeline `prepKey` names. Read only when the guide or hints for that key are not stored.
    private func prepTimeline() -> PassageTimeline {
        timeline ?? passageTimeline(tempo: tempoPercent)
    }

    /// The prepared guide for the stored timeline, or for the passage chosen when it has not been started; built once
    /// per `prepKey`, so a change of hand, loop, speed or hand size builds it again and nothing else does.
    private func guidePrepared() -> HandGuide.Prepared {
        let handSize = app.progress.settings.handSize
        return prep.guide(for: prepKey) {
            HandGuide.Prepared(attacks: prepTimeline().attacks(for: hand), handSize: handSize, chordNumbers: notationFingers())
        }
    }

    // The chord fingers the music shows, worked out over the whole piece: the drawn hands, the keys and the hints of any
    // passage of it use the same ones (docs/FINGERING.md, "One finger number everywhere"). The score is fixed for this
    // screen, so once for each hand size, with the first passage prepared, never during a run.
    private var chordNumbers: [HandSize: [String: Int]] = [:]
    private func notationFingers() -> [String: Int] {
        let size = app.progress.settings.handSize
        if let numbers = chordNumbers[size] { return numbers }
        let numbers = ChordFingers.suggested(for: score, size: size)
        chordNumbers[size] = numbers
        return numbers
    }

    func refreshHandPosition(atUs time: Int64?, due: [ExpectedAttack] = [], nextAtUs: Int64? = nil) {
        if time == nil {
            let count = handGuideLevel == .off ? 0 : captionsPrepared().startLines.count
            if cueLines != count { cueLines = count }
        }
        if fromMemory {
            hideHands()
            if time == nil { remember(openingNotes(), beforeStart: true) }
            return
        }
        var lines: [HandCueLine]
        if handGuideLevel == .off { lines = [] }
        else if let time { lines = captionsPrepared().lines(atUs: time, nextAtUs: nextAtUs, wentBackTo: wentBackTo, slipped: slipped) }
        else { lines = captionsPrepared().startLines }
        // In a lesson, the hands of a bar the learner knows show less, or nothing.
        let less = lead == nil ? nil : leadLess(in: (time == nil ? openingNotes() : due).first?.measureIndex)
        if let less {
            lines.removeAll { less.gone.contains($0.hand) }
            lines = lines.map { less.bare.contains($0.hand) ? $0.withoutMark : $0 }
        }
        // The arrows in the music: not for a hand whose help is gone in that bar.
        notation.setMoves(handGuideLevel == .off ? [] : captionsPrepared().nextMoves(atUs: time ?? 0).filter { move in
            lead == nil || leadLess(in: move.measureIndex)?.gone.contains(move.hand) != true
        })
        guard handGuideLevel == .full else {
            if !drawnHands.parts.isEmpty { drawnHands = .empty }
            setHandCues(lines)
            if time == nil { remember(openingNotes(), beforeStart: true) }
            return
        }
        let guide = guidePrepared()
        let at = time ?? guide.openingUs
        let notes = time == nil ? prepTimeline().attacks(for: hand).filter { $0.timeUs == at } : due
        var frame = PracticeHands(shapes: guide.shapes(atUs: at), due: notes, cues: lines,
                                  chordNumbers: notationFingers())
        if let less { frame = frame.showing(bare: less.bare, gone: less.gone) }
        if frame != drawnHands { drawnHands = frame }
        setHandCues(frame.cues)
        if time == nil { remember(notes, beforeStart: true) }
    }

    /// The passage's first notes, as the drawn hands' opening position has them.
    private func openingNotes() -> [ExpectedAttack] {
        let attacks = prepTimeline().attacks
        func plays(_ a: ExpectedAttack) -> Bool { hand == .both || a.hand == (hand == .left ? .left : .right) }
        guard let i = attacks.firstIndex(where: plays) else { return [] }
        return attacks[i...].prefix { $0.timeUs == attacks[i].timeUs }.filter(plays)
    }

    /// What every display has just been set to, for a note: the values themselves, no text and nothing published.
    private func remember(_ due: [ExpectedAttack], beforeStart: Bool = false, nextHidden: Bool = false) {
        let made = timelineMade ?? (firstMeasure, lastMeasure, tempoPercent)
        recent.add(.init(kind: beforeStart ? .beforeStart : phase == .demo ? .listening : .playing, due: due, lines: handCues, hands: drawnHands,
                         passage: .init(first: made.first, last: made.last, hand: hand, tempoPercent: made.tempo, inTime: mode == .rhythm || phase == .demo),
                         wentBackToUs: beforeStart ? nil : wentBackTo, hidden: fromMemory, nextHidden: nextHidden, slipped: slipped, cameUpUs: Clock.nowUs))
    }

    /// Learn it by heart, in a hidden bar: no drawn hands and no hint of where they go.
    private func hideHands() {
        if !drawnHands.parts.isEmpty { drawnHands = .empty }
        setHandCues([])
        notation.setMoves([])
    }

    /// Published only when they change: every set redraws the screen's observers, and this runs on every note.
    private func setHandCues(_ lines: [HandCueLine]) {
        if lines != handCues { handCues = lines }
    }

    /// The hand lines for the same passage as `guidePrepared`, built once per `prepKey`: those of a run with the beat and
    /// of Listen stay up long enough to be read, those of Wait for me change with every step.
    private func captionsPrepared() -> HandCaptions {
        let handSize = app.progress.settings.handSize, names = spelledNames, numbers = notationFingers()
        let level = song.hintLevel, flats = score.prefersFlats, inTime = mode == .rhythm || phase == .demo
        // Worked out from the drawn hands of the same key, so the words say what the picture shows and nothing is
        // worked out twice.
        return prep.captions(for: prepKey, inTime: inTime, buildGuide: {
            HandGuide.Prepared(attacks: prepTimeline().attacks(for: hand), handSize: handSize, chordNumbers: numbers)
        }, build: { guide in
            let t = prepTimeline(), attacks = t.attacks(for: hand)
            let places = HandPlaces(attacks: attacks, handSize: handSize, names: names, guide: guide, level: level, preferFlats: flats)
            return HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: level, preferFlats: flats,
                                barStartsUs: t.measureStartsUs, inTime: inTime)
        })
    }

    /// For the scripted runs: how many hands' lines say "Then" at each of these notes.
    private func thens(_ groups: [OnsetGroup]) -> [Int] {
        let captions = captionsPrepared()
        return groups.indices.map { i in
            captions.lines(atUs: groups[i].timeUs, nextAtUs: i + 1 < groups.count ? groups[i + 1].timeUs : nil).filter { $0.then != nil }.count
        }
    }

    /// Shows the notes due now on every display at once: the cursor on the music, the drawn hands, the hand lines
    /// and the bar's hint, all from one `DueNow.View`, so they never disagree. The keyboard's dots are set by the
    /// caller (Wait for me shows only the keys of a chord still to play). Each display publishes only on a change.
    private func showDue(_ due: [ExpectedAttack], nextAtUs: Int64?, scroll: Bool = true) {
        var nextAtUs = nextAtUs, nextHidden = false
        if byHeart != nil, phase != .demo {
            byHeartMoved(to: due, scroll: scroll)
            if fromMemory {
                hideHands()
                return remember(due)
            }
            let next = byHeartNext(nextAtUs)
            nextHidden = nextAtUs != nil && next == nil
            nextAtUs = next
        }
        dueNext = (nextAtUs, nextHidden)
        // A warm-up from memory: the bars are off the page, and nothing may point at the notes. Listening may.
        if byHeart == nil, fromMemory {
            if let bar = due.first?.measureIndex, bar != dueBar { dueBar = bar; notation.markBar(bar, scroll: scroll) }
            hideHands()
            return remember(due)
        }
        let view = DueNow.view(of: due)
        if let teach, let first = view.attacks.first { teach.due(first) }
        dueBar = view.measureIndex
        notation.setCurrent(view.matchKeys, scroll: scroll)
        showHandHint(view, nextAtUs: nextAtUs)
        if let m = view.measureIndex { showHarmonyHint(measure: m) }
        remember(due, nextHidden: nextHidden)
    }

    /// The drawn hands at the notes due now, and each hand's line about them (`HandCaptions`). `nextAtUs`: when the notes
    /// after them start, for "Then …"; nil when they are hidden. Looked up in lists built once per passage.
    private func showHandHint(_ view: DueNow.View, nextAtUs: Int64?) {
        if let at = view.handsAtUs {
            refreshHandPosition(atUs: at, due: view.attacks, nextAtUs: nextAtUs)
        } else {
            nothingLeftToPlay()
        }
    }

    /// A lesson's turn waits for its first key: the first notes, on every display, as the run will ask for them.
    func showOpening() {
        if fromMemory { notation.setCurrent([], scroll: false); hideHands(); refreshKeyboard(); return }
        let due = openingNotes(), view = DueNow.view(of: due)
        dueBar = view.measureIndex
        if let first = view.attacks.first { teach?.due(first) }
        notation.setCurrent(view.matchKeys, scroll: false)
        refreshHandPosition(atUs: nil)
        expectedNow = Set(due.map(\.midi))
        expectedHands = Self.hands(of: due)
        expectedFingers = fingers(of: due)
        refreshKeyboard()
    }
    /// The keys asked for now.
    var keysNow: Set<Int> { expectedNow }
    /// The keys that begin the turn.
    var openingKeys: Set<Int> { Set(openingNotes().map(\.midi)) }

    /// A lesson's shapes to find: these keys, whatever the music has. `found`: the ones just found, still down.
    func showKeys(_ keys: [Int], hand: Hand, found: Set<Int> = []) {
        dueBar = nil
        hideHands()
        expectedNow = Set(keys)
        expectedHands = Dictionary(uniqueKeysWithValues: expectedNow.map { ($0, hand) })
        expectedFingers = [:]
        correctHeld = found.intersection(held)
        refreshKeyboard()
    }

    /// Key names came on in the middle of a run: it is saved as one with names shown.
    func namesCameOn() { life.namesShown() }

    /// After the last notes: the last instruction goes away, its room stays (`cueLines`), and the drawn hands stay where
    /// those notes left them.
    private func nothingLeftToPlay() {
        setHandCues([])
        notation.setMoves([])
        if !drawnHands.cues.isEmpty { drawnHands = drawnHands.withoutCues }
    }

    /// The passage the music shows undimmed, as last sent to the page.
    private var shownRange: ClosedRange<Int>?

    /// Dims the music outside the current passage.
    private func showRange() {
        notation.setRange(first: firstMeasure, last: lastMeasure)
        shownRange = firstMeasure...max(firstMeasure, lastMeasure)
    }

    /// A mix moves on to its next phrase when a run ends, but the old phrase stays undimmed while the result shows,
    /// so its marks stay readable. The next Listen or Start brings the dimming up to date (no redraw of the score).
    private func syncRange() {
        if shownRange != firstMeasure...max(firstMeasure, lastMeasure) { showRange() }
    }

    private func refreshDoneSteps() {
        let done = app.songProgress(song.id).completedSteps
        guard done != doneSteps else { return }
        notNeededSteps = StepNeeds.of(song).notNeeded(done)
        doneSteps = done
    }

    /// Closes the result panel. Only publishes when it was open, so Start does not cause an extra update.
    private func hideResult() {
        if showSummary { showSummary = false }
        if wellDone != nil { wellDone = nil }
    }

    // MARK: Stop

    /// `silencing` false: the next Just play round starts at once in Wait for me, and a last note still held rings on.
    func stop(silencing: Bool = true) {
        let stoppedRound = justPlaying && phase != .demo && isBusy
        let cutOff = stoppedRound && phase != .betweenTakes
        checkingTransition = nil
        let endingSet = handsFree
        if endingSet != nil { handsFree = nil }
        // Stopped while the last notes were still being listened to: the band said "…"; say what happened instead.
        let stoppedInTail = phase == .observing
        resumeAtUs = nil
        wentBackTo = nil
        slipped = false
        // Discards the current attempt, including one in its release tail: nothing is saved and no summary appears.
        life.cancel()
        if pendingResult != nil { report = nil; pendingResult = nil }
        sequencer.stop()
        for note in soundingDemo { app.noteOff(note) }
        soundingDemo = []
        replayWrong = []
        if silencing { app.silence() }
        countInText = nil
        if phase != .finished || pendingResult != nil { phase = .idle }
        notation.setCurrent([], scroll: false)
        expectedNow = []
        setPedalCue(nil)
        byHeartStopped(cutOff: cutOff)
        refreshHandPosition(atUs: nil)
        if let set = endingSet {
            feedback = "Hands-free practice stopped. Completed runs saved: \(set.takes)."
        } else if stoppedRound {
            feedback = byHeart?.openingLine ?? JustPlay.stoppedLine(rounds: rounds)
        } else if stoppedInTail { feedback = "Stopped. Nothing was saved. Press Start to play again." }
        if replayingRun {
            // Back to the result the replay came from, as if it had never closed.
            replayingRun = false
            if report != nil { phase = .finished; showSummary = true }
            if let advice = suggestion?.message { feedback = advice }
        }
        refreshKeyboard()
        app.keepNotes()
    }

    // MARK: Something's off

    /// The flag was tapped (docs/SOMETHING-OFF.md). Notes what the screen shows and has shown, and nothing else: the run,
    /// its grade, the recording and the sound go on as they are. Copies references here; the note is written out on
    /// another thread, and kept when the run is over (`AppModel.noted`).
    func noteSpot() {
        let now = Clock.nowUs, id = UUID().uuidString, date = Date()
        let song = self.song, recent = self.recent, events = self.events, startUs = self.startUs
        let line = StepStripLabel.line(of: step, in: song.steps) ?? step?.title
        func bar(_ i: Int) -> String { measureNumber(i) }
        var place = NotedSpot.Place(songId: song.id, title: song.title, first: firstMeasure, last: lastMeasure, firstBar: bar(firstMeasure),
                                    lastBar: bar(lastMeasure), hand: hand, mode: mode, tempoPercent: tempoPercent)
        place.stepId = step?.id; place.stepTitle = line
        place.justPlay = justPlaying && step == nil && byHeart == nil
        place.byHeart = byHeart != nil
        place.easierId = easier?.id
        place.exercise = onExerciseFinished != nil
        place.lesson = lead?.lesson.number
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first?.bounds.size ?? .zero
        let textSize = UIApplication.shared.preferredContentSizeCategory.rawValue.replacingOccurrences(of: "UICTContentSizeCategory", with: "")
        let screen = NotedSpot.Screen(width: Int(window.width), height: Int(window.height), textSize: textSize, hints: preset.rawValue,
                                      shown: helpSettings, hands: handGuideLevel)
        let message = feedback, inTime = mode == .rhythm, opened = place
        // Worked out with the first passage prepared, except with the hand guide off; then there, not here.
        let size = app.progress.settings.handSize, numbers = chordNumbers[size]
        let shown = recent.all.last?.due.first.map { bar($0.measureIndex) }
        flag.tap()
        if !isBusy { flag.asksAbout = .init(id: id, heading: "\(song.title), bar \(shown ?? opened.firstBar)") }
        if LaunchScreen.flag == "run" { app.flagTappedIn = "\(phase)" }
        DispatchQueue.global(qos: .utility).async { [weak self, app] in
            let score = song.score
            var place = opened
            place.scoreHash = Replay.hash(score)
            let names = Dictionary(score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a })
            let spot = NotedSpot(id: id, date: date, place: place,
                                 moments: recent.noted(atUs: now, bars: score.measures, names: names,
                                                       chordNumbers: numbers ?? ChordFingers.suggested(for: score, size: size)),
                                 keys: NotedSpot.keys(in: events, startUs: startUs, nowUs: now, inTime: inTime),
                                 message: message, screen: screen, app: AppModel.version)
            let kept = KeptSpot(spot)
            DispatchQueue.main.async { [weak self] in app.noted(kept, running: self?.isBusy ?? false) }
        }
    }

    /// Opens a noted spot: the same bars, hand, mode, speed and hints. Before the screen appears.
    func open(_ spot: NotedSpot) {
        guard let place = spot.place, !score.measures.isEmpty else { return }
        let end = score.measures.count - 1
        firstMeasure = min(max(place.first, 0), end)
        lastMeasure = min(max(place.last, firstMeasure), end)
        hand = place.hand; mode = place.mode; passageMode = place.mode; tempoPercent = place.tempoPercent
        preset = spot.screen.flatMap { PracticePreset(rawValue: $0.hints) } ?? .custom
        notedHints = preset == .custom ? spot.screen : nil
    }

    /// The cloud build's taps: the same as a finger's on the flag.
    private func autoPlayFlag(_ when: String) {
        autoPlayWhen({ model in
            switch when {
            case "run": return model.phase == .playing && (model.byHeart != nil ? model.fromMemory : model.progressFraction >= 0.4)
            case "tick": return model.phase == .playing && (model.byHeart == nil || model.fromMemory)
            default: return !model.drawingMusic && model.phase == .idle
            }
        }) { $0.noteSpot() }
    }

    // MARK: Demonstration

    func playDemo() {
        stop()
        hideResult()
        syncRange()
        notation.clearMarks()
        byHeartListens()
        let t = makeTimeline(tempo: tempoPercent)
        timeline = t
        var items: [Sequencer.Item] = []
        let attacks = t.attacks(for: hand)
        let groups = DueNow.groups(attacks)
        for (k, group) in groups.enumerated() {
            let due = group.attacks, next = k + 1 < groups.count ? groups[k + 1].timeUs : nil
            items.append(.init(timeUs: group.timeUs) { [weak self] in self?.showDue(due, nextAtUs: next) })
        }
        for a in attacks {
            let velocity = ListenLoudness.velocity(a, written: listenLoudness)
            items.append(.init(timeUs: a.timeUs, skippableWhenLate: true) { [weak self] in self?.demoNote(a.midi, on: true, velocity: velocity) })
            items.append(.init(timeUs: a.timeUs + max(a.durationUs - 30_000, 40_000)) { [weak self] in self?.demoNote(a.midi, on: false, velocity: 0) })
        }
        items.append(.init(timeUs: t.totalUs + 200_000) { [weak self] in self?.demoFinished() })
        phase = .demo
        refreshHandPosition(atUs: nil)   // the lines for listening, before the first note
        feedback = "Listening…"
        sequencer.start(items: items, startUs: Clock.nowUs + 250_000)
    }

    private func demoNote(_ note: Int, on: Bool, velocity: Int, wrong: Bool = false) {
        if on { app.noteOn(note, velocity: velocity); soundingDemo.insert(note) } else { app.noteOff(note); soundingDemo.remove(note) }
        if on && wrong { replayWrong.insert(note) } else { replayWrong.remove(note) }
        refreshKeyboard()
    }

    // MARK: Hear my run

    /// "Hear my run" in the result: the run just finished can be played back.
    var canHearRun: Bool { showSummary && heardRun != nil }

    /// Plays back the keys of the run just finished, as they were pressed (with the pedal's held sound), the cursor
    /// following the notes they counted as and wrong keys red on the keyboard. A Wait for me run's long waits are
    /// shortened. Nothing is graded or saved; the marks stay on the music and the result comes back at the end.
    func playMyRun() {
        guard let run = heardRun else { return }
        let items = RunReplay.items(events: run.events, report: run.report, shortenPauses: run.mode == .wait)
        guard !items.isEmpty else { return }
        stop()
        hideResult()
        var steps: [Sequencer.Item] = []
        // Keys pressed together move the cursor together: a chord's notes arrive a few milliseconds apart.
        var chordStart: Int64 = -1_000_000, chordKeys: [String] = []
        for item in items {
            let pitch = item.pitch
            if item.isOn {
                if !item.matchKeys.isEmpty {
                    if item.timeUs - chordStart > 80_000 { chordStart = item.timeUs; chordKeys = [] }
                    chordKeys += item.matchKeys
                    let keys = chordKeys
                    steps.append(.init(timeUs: item.timeUs) { [weak self] in self?.notation.setCurrent(keys) })
                }
                let velocity = item.velocity, wrong = item.verdict == .wrong
                steps.append(.init(timeUs: item.timeUs, skippableWhenLate: true) { [weak self] in
                    self?.demoNote(pitch, on: true, velocity: velocity, wrong: wrong)
                })
            } else {
                steps.append(.init(timeUs: item.timeUs) { [weak self] in self?.demoNote(pitch, on: false, velocity: 0) })
            }
        }
        steps.append(.init(timeUs: RunReplay.durationUs(items) + 300_000) { [weak self] in self?.stop() })
        replayingRun = true
        phase = .demo
        let anyWrong = items.contains { $0.verdict == .wrong }
        feedback = (run.mode == .wait ? "Your run as you played it, long waits shortened." : "Your run as you played it.")
            + (anyWrong ? " Wrong keys show red." : "")
        sequencer.start(items: steps, startUs: Clock.nowUs + 250_000)
    }

    // MARK: Hear the difference

    /// Offered for a graded run: only then is there something to say about it. Without a restart in the middle, whose
    /// keys belong to more than one time through.
    var canCompareRun: Bool {
        guard showSummary, let heardRun else { return false }
        return PerformanceComparison.isOffered(heardRun.report)
    }

    func openComparison() {
        guard canCompareRun, !isBusy, let run = heardRun,
              let made = PerformanceComparison(score: score, timeline: passageTimeline(tempo: run.tempoPercent), hand: run.hand,
                                               events: run.events, report: run.report, calibrationOffsetUs: run.calibrationOffsetUs)
        else { return }
        // A lesson's own exercise, a plan's check and a mix keep their passage: there is nothing else to practise there.
        let offers = canStart && onExerciseFinished == nil && !unassisted && focusAction == nil && step?.kind != .mix
        comparison = ComparisonPlayer(comparison: made, app: app, offersPractice: offers)
    }

    func practiseFromComparison(_ player: ComparisonPlayer) {
        guard comparison === player, player.offersPractice else { return }
        pendingComparisonPractice = player.practice
        player.stop()
        comparison = nil
    }

    /// Closed: the result is as it was. After Practise, those bars open in the same mode and with the same hand, slower,
    /// and start at once unless a key or the pedal is still down. Free practice, like "Practise bar N".
    func comparisonClosed() {
        held = app.heldNotes
        wrongHeld = []
        correctHeld = []
        refreshKeyboard()
        guard let wanted = pendingComparisonPractice else { return }
        pendingComparisonPractice = nil
        narrow(to: wanted.firstMeasure, wanted.lastMeasure)
        tempoPercent = wanted.tempoPercent
        passageChanged()
        guard app.readyForCountIn else {
            feedback = "Release the keys and pedal, then press Start."
            return
        }
        start()
    }

    private func demoFinished() {
        stop()
        if leadDemoEnded() { return }
        if let step, step.kind == .listen, onExerciseFinished == nil {
            let doneBefore = app.songProgress(song.id).completedSteps
            app.markStepDone(song: song, step: step)
            refreshDoneSteps()
            feedback = "That is the whole piece. Move on to the first phrase."
            suggestion = Suggestion(action: .nextStep, message: feedback)
            // Listen is not a run, so it gets no "Step done", but when it is the last step left the song is finished.
            let line = StepCelebration.message(stepId: step.id, steps: song.steps, completedNow: true,
                                               doneBefore: doneBefore, doneAfter: doneSteps, settled: StepNeeds.of(song).settled)
            if let line, line != StepCelebration.stepDone {
                wellDone = line
                let spoken = "\(line). \(feedback)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    UIAccessibility.post(notification: .announcement, argument: spoken)
                }
            }
        } else {
            feedback = "Now you try."
        }
    }

    // MARK: Start an attempt

    /// A piano is there to grade against (or the cloud build's simulated one).
    var canStart: Bool { app.isPianoConnected || LaunchScreen.simulatedPiano || LaunchScreen.holdPlaying }

    func start(silencing: Bool = true) {
        if handsFreeResult != nil { handsFreeResult = nil }
        returningNote = nil
        // Without a piano a run could only end as all mistakes, saved to the song's history. Listen still works.
        guard canStart else {
            feedback = "Connect your piano first: press Connect piano. You can still press Listen."
            return
        }
        // Not over a blank page: Start waits until the music is drawn (audit finding 4). The button is greyed meanwhile.
        guard !drawingMusic else {
            feedback = PracticeViewModel.drawingLine
            return
        }
        guard byHeartCanStart() else { return }
        if barsChosen != nil { barsChosen?.settle() }
        stop(silencing: silencing)
        hideResult()
        syncRange()
        notation.clearMarks()
        notation.runStarted()
        events = []; seq = 0; litAttacks = []; wrongHeld = []; correctHeld = []; pendingResult = nil; pedalDownNow = false
        report = nil; suggestion = nil; technique = nil; pedalReport = nil; pedalUnused = false; reviewNote = nil; cue = nil; slipLine = nil
        heardRun = nil
        attemptBegan = Date()
        // Freeze what this attempt is and which task it can earn (review R1).
        startedAssignment = assignment
        let context = transitionContextNow
        if transitionContext != context {
            resetTransitionHistory()
            transitionContext = context
        }
        attemptToken = life.begin(currentSpec)
        recent.startOver()
        byHeartBegins()
        if mode == .wait { startWait() } else { startRhythm() }
    }

    /// The grading settings for the current attempt, fixed when it starts.
    private var gradingTolerances = Tolerances()
    private(set) var attemptToken = 0

    private func startWait() {
        let t = makeTimeline(tempo: 100)
        timeline = t
        gradingTolerances = app.tolerances
        gradingTolerances.hintAfterWrongNotes = leadShowsNames == nil ? helpLevel.hintAfterWrongNotes : LeadRun.wrongKeysToShow
        wait = WaitModeSession(timeline: t, hand: hand, tolerances: gradingTolerances)
        dueCursor = nil
        // Worked out once per run, before the first note: the run itself only looks the cue up.
        pedalCues = PedalCueBox(showsPedalCue ? PedalCue.cues(groups: wait?.groups ?? [], changes: song.chordChanges, tasks: song.pedalTasks) : [:])
        startUs = Clock.nowUs
        phase = .playing
        slipped = false
        whyNow = nil
        feedback = waitLine
        updateWaitCursor()
    }

    /// The message while Wait for me waits, and while an In time run plays.
    private var waitLine: String { lead == nil ? "Play the keys with a dot." : leadRun.line }

    func updateWaitCursor() {
        guard let wait else { return }
        if let group = wait.currentGroup {
            showDue(group.attacks, nextAtUs: wait.groups.indices.contains(wait.index + 1) ? wait.groups[wait.index + 1].timeUs : nil)
            expectedNow = wait.keysToPlay
            setPedalCue(fromMemory ? nil : pedalCues.cue(at: wait.index, pedalDown: app.pedalIsDown))
            expectedHands = Self.hands(of: group.attacks)
            expectedFingers = fingers(of: group.attacks)
            progressFraction = wait.groups.isEmpty ? 0 : Double(wait.index) / Double(wait.groups.count)
        } else {
            expectedNow = []
            setPedalCue(nil)
            progressFraction = 1
        }
        refreshKeyboard()
    }

    /// Publishes the pedal cue only when it changes, so a note without a change redraws nothing for it.
    private func setPedalCue(_ cue: PedalCue?) {
        if cue != pedalCue { pedalCue = cue }
    }

    private func startRhythm() {
        let t = makeTimeline(tempo: tempoPercent)
        timeline = t
        liveMatch = LiveMatch(timeline: t, hand: hand)
        gradingTolerances = app.tolerances
        gradingTolerances.hintAfterWrongNotes = leadShowsNames == nil ? helpLevel.hintAfterWrongNotes : LeadRun.wrongKeysToShow
        dueCursor = DueNow.Cursor(attacks: t.attacks(for: hand), leadUs: gradingTolerances.acceptUs)
        wait = nil
        resumeAtUs = nil
        feedback = "Count in…"
        let bar = min(max(firstMeasure, 0), max(score.measures.count - 1, 0))
        beginRhythm(fromUs: 0, countMeasure: bar)
    }

    /// Schedule the in-time run from `fromUs` (0 at the start, or a measure start after a tap), with a count-in first.
    private func beginRhythm(fromUs: Int64, countMeasure: Int) {
        guard let t = timeline else { return }
        let bar = score.measures[min(max(countMeasure, 0), max(score.measures.count - 1, 0))]
        let beatUs = rhythmBeatUs(in: t, fromUs: fromUs)
        let countBeats = ScoreSeek.countInBeats(for: bar)
        var items: [Sequencer.Item] = []
        for i in 0..<countBeats {
            let time = fromUs - Int64(countBeats - i) * beatUs
            let number = i + 1
            items.append(.init(timeUs: time) { [weak self] in self?.countInText = "\(number)" })
            items.append(.init(timeUs: time, skippableWhenLate: true) { [weak self] in self?.app.sound.click(accent: number == 1) })
        }
        items.append(.init(timeUs: fromUs) { [weak self] in
            guard let self else { return }
            self.countInText = nil
            self.phase = .playing
            // "Count in…" (or "Back to measure N.") ends with the count-in, once (audit finding 3: it stayed for the
            // whole run). A hands-free set keeps its own line ("Run 2 · 85% · Goal 90%").
            if self.handsFree == nil { self.feedback = self.lead != nil ? self.leadRun.line : self.byHeart == nil ? PracticeViewModel.inTimeLine : self.byHeartRun.line }
        })
        if app.progress.settings.metronomeOn {
            for beat in t.beatTimesUs where beat >= fromUs {
                let accent = t.downbeatTimesUs.contains(beat)
                items.append(.init(timeUs: beat, skippableWhenLate: true) { [weak self] in self?.app.sound.click(accent: accent) })
            }
        }
        // The notes due now: from the count-in, the first notes to play; then each group as soon as the notes before it
        // are played (`handleRhythmLive`), or shortly before its beat if they were not (`DueNow.showTimes`).
        dueCursor?.seek(toUs: fromUs)
        if let cursor = dueCursor {
            for k in cursor.groups.indices where k > cursor.index {
                let at = cursor.showTimesUs[k]
                items.append(.init(timeUs: at) { [weak self] in
                    guard let self, self.dueCursor?.reached(at) == true else { return }
                    self.showInTimeDue()
                })
            }
        }
        if app.progress.settings.accompanyOtherHand {
            for a in t.otherHandAttacks(for: hand) where a.timeUs >= fromUs {
                items.append(.init(timeUs: a.timeUs, skippableWhenLate: true) { [weak self] in self?.demoNote(a.midi, on: true, velocity: 55) })
                items.append(.init(timeUs: a.timeUs + max(a.durationUs - 30_000, 40_000)) { [weak self] in self?.demoNote(a.midi, on: false, velocity: 0) })
            }
        }
        let token = attemptToken
        items.append(.init(timeUs: t.totalUs + 450_000) { [weak self] in
            guard let self, self.life.isCurrent(token) else { return }
            self.finishRhythm()
        })
        startUs = Clock.nowUs + 300_000 + Int64(countBeats) * beatUs - fromUs
        phase = .countIn
        countInText = nil
        // The count-in already shows the first notes to play, on every display.
        showInTimeDue(scroll: fromUs == 0)
        if fromUs > 0 { notation.scrollToMeasure(countMeasure) }
        sequencer.start(items: items, startUs: startUs)
    }

    /// The message under the music while an In time run plays, after the count-in.
    static let inTimeLine = "Play in time with the beat."

    /// In time: shows the notes the cursor says are due now, on every display (keyboard dots included).
    func showInTimeDue(scroll: Bool = true) {
        guard let cursor = dueCursor, let t = timeline else { return }
        let due = cursor.due
        showDue(due, nextAtUs: cursor.index + 1 < cursor.groups.count ? cursor.groups[cursor.index + 1].timeUs : nil, scroll: scroll)
        expectedNow = Set(due.map(\.midi))
        expectedHands = Self.hands(of: due)
        expectedFingers = fingers(of: due)
        if let at = cursor.current?.timeUs, t.totalUs > 0 { progressFraction = max(0, Double(at) / Double(t.totalUs)) }
        refreshKeyboard()
    }

    /// Length of one counted beat. At the start of a run this is the first two clicks, as before.
    private func rhythmBeatUs(in t: PassageTimeline, fromUs: Int64) -> Int64 {
        if fromUs == 0 {
            return t.beatTimesUs.count > 1 ? max(t.beatTimesUs[1] - t.beatTimesUs[0], 100_000) : 500_000
        }
        if let i = t.beatTimesUs.firstIndex(where: { $0 >= fromUs }) {
            if i + 1 < t.beatTimesUs.count { return max(t.beatTimesUs[i + 1] - t.beatTimesUs[i], 100_000) }
            if i > 0 { return max(t.beatTimesUs[i] - t.beatTimesUs[i - 1], 100_000) }
        }
        return t.beatTimesUs.count > 1 ? max(t.beatTimesUs[1] - t.beatTimesUs[0], 100_000) : 500_000
    }

    // MARK: Input

    private func handle(_ message: MIDIDecoder.Message, timeUs: Int64) {
        if let transitionLesson {
            transitionLesson.receive(message, at: timeUs)
            return
        }
        if let pitchLesson {
            pitchLesson.receive(message, at: timeUs)
            return
        }
        // Listening only: keys pressed meanwhile are the learner's own, and count for nothing.
        if comparison != nil { return }
        switch message.type {
        case .noteOn: if let p = message.pitch { held.insert(p) }
        case .noteOff: if let p = message.pitch { held.remove(p); wrongHeld.remove(p); correctHeld.remove(p) }
        case .allNotesOff: held = []; wrongHeld = []; correctHeld = []
        default: break
        }
        defer { refreshKeyboard() }
        // A lesson: before a turn, only its first key does anything. That key begins it, and is its first note.
        if lead != nil, !phase.isRunning, phase != .observing {
            if leadHears(message, held: held) { return }
            if phase == .playing { startUs = min(startUs, timeUs) }
        }
        // Just play in Wait for me: the first key of the next round can come before the last note is let go. It ends the
        // tail, the next round starts, and the key counts there.
        if phase == .observing, justPlaying, mode == .wait, handsFree == nil, message.type == .noteOn {
            endTail()
            // Pressed a moment before the round it belongs to was started: that is where the round begins.
            if phase == .playing { startUs = min(startUs, timeUs) }
        }
        if phase == .observing {
            // After scoring: keep releases and pedal for the measurements, never as new scored notes.
            guard message.type == .noteOff || message.type == .pedal || message.type == .allNotesOff else { return }
            seq += 1
            events.append(PerformanceEvent(seq: seq, type: message.type, pitch: message.pitch, velocity: message.velocity, channel: message.channel,
                                           pedalValue: message.pedalValue, timeUs: timeUs - startUs, source: app.inputSource))
            if message.type == .pedal { pedalDownNow = (message.pedalValue ?? 0) >= 64 }
            if held.isEmpty && !pedalDownNow { endTail() }
            return
        }
        guard phase == .playing || phase == .countIn else { return }
        if message.type == .pedal { pedalDownNow = (message.pedalValue ?? 0) >= 64 }
        seq += 1
        let event = PerformanceEvent(seq: seq, type: message.type, pitch: message.pitch, velocity: message.velocity, channel: message.channel,
                                     pedalValue: message.pedalValue, timeUs: timeUs - startUs, source: app.inputSource)
        events.append(event)
        guard message.type == .noteOn, let pitch = message.pitch else { return }
        notation.keyStampUs = timeUs
        defer { notation.keyStampUs = nil }
        if mode == .wait { handleWait(event, pitch: pitch) } else { handleRhythmLive(event, pitch: pitch) }
    }

    /// The last line about a wrong key in Wait for me, to take it away once the next key is right.
    private var wrongKeyLine: String?

    private func handleWait(_ event: PerformanceEvent, pitch: Int) {
        // Graded in place: copying the session out and back copied its growing list of results on every chord (S3).
        guard wait != nil else { return }
        let groupBefore = wait?.currentGroup
        guard let result = wait?.handle(event), let session = wait else { return }
        switch result {
        case .correct(_, let complete):
            correctHeld.insert(pitch)
            if let group = groupBefore {
                notation.mark(group.attacks.filter { $0.midi == pitch }.map { $0.matchKey }, state: "correct")
            }
            if complete { slipped = false }
            let why = complete ? whyComing(session) : nil
            if complete, byHeart != nil { if feedback != byHeartRun.line { feedback = byHeartRun.line } }
            else if complete, lead != nil { let line = session.isFinished ? "" : why ?? waitLine; if feedback != line { feedback = line } }
            else if complete { feedback = (session.isFinished || !helpLevel.describesEachSlip) ? "" : why ?? "Good." }
            // Part of a chord, played right after a wrong key: "Not E. The notes are …" is over.
            else if let line = wrongKeyLine, feedback == line { feedback = waitLine }
            updateWaitCursor()
            if session.isFinished { finishWait() }
        case .wrong(_, let octave):
            wrongHeld.insert(pitch)
            if fromMemory { byHeartWrongKey(session, says: helpLevel.describesEachSlip); break }
            slippedHere(session)
            if lead != nil { leadWrongKey(session) }
            if !helpLevel.describesEachSlip { feedback = ""; break }
            feedback = session.wrongKeyLine(pitch, octave: octave, dots: leadShowsDots, name: nameNow)
            wrongKeyLine = feedback
        case .chordTooSpread:
            correctHeld.insert(pitch)
            feedback = fromMemory || !leadShowsDots ? "Play the notes of the chord at the same time." : "Play all the notes of the chord at once: every key with a dot."
            updateWaitCursor()
        case .otherHand, .leftOut, .ignored, .paused, .finished:
            break
        }
    }

    /// The line after the notes just played: why a hand is about to move, the first time a move of that kind comes on this
    /// screen and again after a slip on one. It stays up for a few seconds, as the next key often comes at once.
    private func whyComing(_ session: WaitModeSession) -> String? {
        guard byHeart == nil, !fromMemory, handGuideLevel != .off, lead != nil || helpLevel.describesEachSlip, let group = session.currentGroup else { return nil }
        let next = session.groups.indices.contains(session.index + 1) ? session.groups[session.index + 1].timeUs : nil
        let gone = leadLess(in: group.attacks.first?.measureIndex)?.gone ?? []
        let now = ProcessInfo.processInfo.systemUptime
        if let new = whySaid.say(captionsPrepared().whys(atUs: group.timeUs, nextAtUs: next).filter { !gone.contains($0.hand) }) { whyNow = (new.words, now) }
        if let why = whyNow, now - why.at < Self.whySeconds { return why.line }
        whyNow = nil
        return nil
    }

    /// A wrong key: the hand lines say the finger and key again, and why a hand moves here may be said again.
    private func slippedHere(_ session: WaitModeSession) {
        whyNow = nil
        guard handGuideLevel != .off, lead != nil || helpLevel.describesEachSlip, let group = session.currentGroup else { return }
        whySaid.slipped(on: captionsPrepared().whys(onUs: group.timeUs))
        guard !slipped else { return }
        slipped = true
        showHandHint(DueNow.view(of: group.attacks), nextAtUs: dueNext.atUs)
        remember(group.attacks, nextHidden: dueNext.hidden)
    }

    private func handleRhythmLive(_ event: PerformanceEvent, pitch: Int) {
        guard let live = liveMatch else { return }
        let tolerances = gradingTolerances
        let time = event.timeUs - tolerances.calibrationOffsetUs
        // A key during the count-in, before the first notes' acceptance window (or the bar tapped back to), is not
        // graded (grader eval-3, audit finding 1): no mark on the music and no red key. A little early still counts.
        if time < (resumeAtUs ?? 0) - tolerances.acceptUs { return }
        if let best = live.nearest(pitch: pitch, timeUs: time, windowUs: tolerances.acceptUs, excluding: litAttacks) {
            litAttacks.insert(best.id)
            correctHeld.insert(pitch)
            notation.mark([best.matchKey], state: abs(best.timeUs - time) <= tolerances.onTimeUs ? "correct" : "late")
            // The notes due now are all played: show the next ones at once, as Wait for me does.
            if dueCursor?.played(best.id) == true { showInTimeDue() }
        } else if !live.isSetAside(pitch: pitch, timeUs: time, windowUs: tolerances.acceptUs) {
            // A note of the other hand, or a greyed note of an easier version, is not wrong either.
            wrongHeld.insert(pitch)
        }
    }

    /// The In time run's notes indexed by pitch, built once when the run starts (pre-audit S3).
    private var liveMatch: LiveMatch?

    private func connectionChanged(_ connected: Bool) {
        if !connected {
            if phase == .betweenTakes { finishPause() }
            if handsFree != nil { handsFree = nil }
            pendingReturn = nil
            pitchLesson?.pause()
            transitionLesson?.pause("Practice paused when the piano disconnected.")
            comparison?.stop("Stopped when the piano disconnected.")
            checkingTransition = nil
            pendingTransitionReturn = nil
        }
        // Before a run, the opening line says whether Start can be used.
        if phase == .idle && !showSummary { feedback = openingHint }
        defer { leadConnectionChanged() }
        if !connected && phase == .observing { held = []; pedalDownNow = false; endTail(); return }
        if connected {
            // Wait mode carries on exactly where it stopped. The reconnect is recorded so a replay grades the same way.
            guard phase == .paused, var session = wait else { return }
            seq += 1
            let event = PerformanceEvent(seq: seq, type: .reconnect, timeUs: Clock.nowUs - startUs)
            events.append(event)
            _ = session.handle(event)
            wait = session
            phase = .playing
            feedback = lead != nil ? "Reconnected. \(waitLine)" : byHeart == nil ? "Reconnected. Carry on from the keys with a dot." : "Reconnected. \(byHeartRun.line)"
            updateWaitCursor()
            return
        }
        guard phase == .playing || phase == .countIn else { return }
        seq += 1
        let event = PerformanceEvent(seq: seq, type: .disconnect, timeUs: Clock.nowUs - startUs)
        events.append(event)
        held = []; wrongHeld = []; correctHeld = []
        if mode == .wait {
            if var session = wait { _ = session.handle(event); wait = session }
            phase = .paused
            expectedNow = []
            setPedalCue(nil)
            pedalCues.startOver()
            app.writeAutoPlayResult(["script": LaunchScreen.autoPlay ?? "", "state": "paused", "attempts": app.songProgress(song.id).attempts])
            feedback = "Piano disconnected. Paused; nothing is marked wrong. Reconnect to carry on."
            refreshKeyboard()
        } else {
            // In time mode the beat cannot wait, so the run stops. It is not graded, so nothing counts against you.
            sequencer.stop()
            finishRhythm()
        }
    }

    // MARK: Finish

    private func finishWait() {
        guard let session = wait, let t = timeline else { return }
        finish(session.report(), timeline: t)
    }

    private func finishRhythm() {
        guard let t = timeline, phase == .playing || phase == .countIn || phase == .paused else { return }
        sequencer.stop()
        for note in soundingDemo { app.noteOff(note) }
        soundingDemo = []
        let result = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events, tolerances: gradingTolerances)
        notation.clearMarks()
        markNotes(result)
        finish(result, timeline: t)
    }

    /// Worst last: a chord is drawn as one shape and takes the last colour it is given.
    private func markNotes(_ result: AttemptReport) {
        for group in ResultMarks.make(result) { notation.mark(group.keys, state: group.state) }
    }

    /// A round's marks again, for "How it went": the next round had cleared them. In Wait for me every note was played in
    /// the end, so the notes are green and each wrong key is the × on the note that was due, as during the run.
    private func markMusic(_ result: AttemptReport) {
        guard result.mode == .wait else { return markNotes(result) }
        let played = result.evaluations.filter { $0.classification == .hit || $0.classification == .onTime }.compactMap(\.matchKey)
        notation.mark(Array(Set(played)), state: "correct")
        notation.mark(Array(Set(SlipMarks.make(result).map(\.matchKey))), state: "slip")
    }

    /// Longest time to keep listening for releases and pedal after scoring ends.
    static let observationTail: TimeInterval = AttemptLifecycle.tailSeconds
    private var pendingResult: (AttemptReport, PassageTimeline)?
    private var pedalDownNow = false
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Scoring is decided. Interrupted or ungradable runs finish at once; graded runs keep listening briefly
    /// so that the last held note and the final pedal can be measured. The tail belongs to this attempt's token only.
    private func finish(_ result: AttemptReport, timeline t: PassageTimeline) {
        let token = attemptToken
        switch life.scoringFinished(token, report: result, stillSounding: !(held.isEmpty && !pedalDownNow), now: PracticeViewModel.now) {
        case .stale:
            return
        case .complete(let done):
            showScored(result, t)
            completeObservation(done, timeline: t)
        case .observe(let deadline):
            showScored(result, t)
            phase = .observing
            feedback = lead != nil || justPlaying && handsFree == nil ? "" : "…"
            DispatchQueue.main.asyncAfter(deadline: .now() + max(0, deadline - PracticeViewModel.now) + 0.01) { [weak self] in
                guard let self, let done = self.life.timerFired(token, now: PracticeViewModel.now) else { return }
                self.completeObservation(done, timeline: t)
            }
        }
    }

    private func showScored(_ result: AttemptReport, _ t: PassageTimeline) {
        countInText = nil
        expectedNow = []
        setPedalCue(nil)
        nothingLeftToPlay()
        notation.setCurrent([], scroll: false)
        // Wait for me: a wrong key is shown on the note that was due (a × badge), once, when the result opens. In time
        // marks wrong notes already. A few elements recoloured, no redraw.
        if result.mode == .wait {
            let slips = SlipMarks.make(result)
            if !slips.isEmpty { notation.mark(Array(Set(slips.map(\.matchKey))), state: "slip") }
            slipLine = slips.first.map { slip in
                let bar = score.measures.indices.contains(slip.measureIndex) ? score.measures[slip.measureIndex].number : "\(slip.measureIndex + 1)"
                let due = slip.expectedMidi.map { " where \(noteName($0, octave: false)) was due" } ?? ""
                let more = slips.count > 1 ? " (\(slips.count) wrong keys, each marked × on the music)" : ", marked × on the music"
                return "You played \(noteName(slip.playedMidi, octave: false))\(due), bar \(bar)\(more)."
            }
        } else {
            slipLine = nil
        }
        byHeartPlayedThrough()
        report = result
        progressFraction = 1
        pendingResult = (result, t)
    }

    /// Keys and pedal are up, or the piano dropped out: end the tail of the current attempt now.
    private func endTail() {
        guard let done = life.tailEnded(attemptToken), let (_, t) = pendingResult else { return }
        completeObservation(done, timeline: t)
    }

    /// The one faster try of a lesson: its slips and its speed do not count, so nothing of it is kept but the minutes. No run
    /// of the song, no step, review, skill, advice or recording (docs/GRADING.md).
    private func finishTry(_ result: AttemptReport, timeline t: PassageTimeline) {
        pendingResult = nil
        phase = .finished
        heardRun = nil
        technique = nil; cue = nil; suggestion = nil
        feedback = ""
        let seconds = Date().timeIntervalSince(attemptBegan)
        app.progress.recordTry(seconds: seconds)
        refreshKeyboard()
        refreshDoneSteps()
        _ = continueLead(after: result, timeline: t, seconds: seconds)
    }

    private func completeObservation(_ done: AttemptLifecycle.Completed, timeline t: PassageTimeline) {
        let result = done.report, spec = done.spec
        app.keepNotes()
        if leadTurn?.ask.isOnlyATry == true { return finishTry(result, timeline: t) }
        updatePitchTarget(result, spec)
        updateTransitionOffer(result, spec: spec, timeline: t)
        pendingResult = nil
        phase = .finished
        heardRun = events.contains { $0.type == .noteOn }
            ? HeardRun(events: events, report: result, mode: spec.mode, hand: spec.hand, tempoPercent: tempoPercent,
                       calibrationOffsetUs: gradingTolerances.calibrationOffsetUs) : nil
        // Credit only the task actually played, judged from what was frozen at Start (review R1).
        let credited = startedAssignment?.isSatisfied(by: spec) ?? false
        if let focusStep {
            let assigned = TaskAssignment(songId: song.id, step: focusStep).isSatisfied(by: spec)
            focusAction = focusCoach.record(result, spec: spec, assigned: assigned, repeatedPitch: pitchTarget?.repeated == true)
        }
        // Advice only where the music's intent is known (review T9): the song's stated melody hand, touch and dynamics.
        let measured = TechniqueMetrics.measure(timeline: t, report: result, events: events, intent: song.intent)
        technique = result.result.isGraded ? measured : nil
        cue = result.result == .pass ? TechniqueMetrics.cue(for: measured, intent: song.intent, bothHands: spec.hand == .both) : nil
        if !song.chordChanges.isEmpty && result.result.isGraded {
            if TechniqueMetrics.usedPedal(events) {
                let changes = TechniqueMetrics.pedalChanges(timeline: t, report: result, events: events, changes: song.chordChanges, tasks: song.pedalTasks)
                let checked = TechniqueMetrics.pedal(changes: changes, events: events, passageEndUs: t.totalUs)
                pedalReport = checked.checkedChanges > 0 ? checked : nil
            } else {
                pedalUnused = true
            }
        }
        let context = spec.runContext
        let doneBefore = app.songProgress(song.id).completedSteps
        mixJustCompleted = false
        var celebration: String?
        // What the run earned, so a free-practice pass is never sent on to the next step (audit finding 2).
        let runCredit: RunCredit = credited ? .step : (startedAssignment == nil ? .noStep : .offStep)
        let advice = (credited ? advanceMix(after: result) : nil)
            ?? coach.record(result, score: score, firstMeasure: spec.firstMeasure, lastMeasure: spec.lastMeasure, hand: spec.hand,
                            tempoPercent: spec.tempoPercent, credit: runCredit)
        suggestion = advice
        feedback = advice.message
        // The recording freezes everything needed to grade it again the same way (review T7); it is made and written
        // off the main thread (audit finding 11).
        let trace = TraceDraft(songId: song.id, passage: t.passage, hand: spec.hand, mode: spec.mode, tempoPercent: spec.tempoPercent,
                               inputName: app.midi.sourceNames.first ?? "", tolerances: gradingTolerances,
                               helpLevel: spec.helpLevel, score: song.score,
                               originalReport: result, source: app.inputSource, intent: song.intent,
                               keptNoteIds: easier?.keptNoteIds, events: events)
        if let onExerciseFinished {
            onExerciseFinished(result, measured, spec)
        } else if let easier {
            // An easier step has its own tick. It never touches the song's steps, runs, reviews, skills or practice log.
            let newlyDone = app.recordEasierAttempt(song: song, step: easier, report: result, credited: credited, trace: trace)
            celebration = newlyDone ? "\(StepCelebration.stepDone): \(easier.title)" : nil
            if let script = LaunchScreen.autoPlay, !script.hasPrefix("rhythm-hands-free"), !script.hasPrefix("rhythm-transition"),
               !script.contains("-compare"), !script.hasPrefix("just-play"), !script.hasPrefix("by-heart"), !script.hasPrefix("lead"), !script.hasPrefix("whole") {
                app.writeAutoPlayResult(["script": script, "result": result.result.rawValue, "errorFree": result.isErrorFree,
                                         "mistakes": result.mistakeCount, "matched": result.matchedCount, "scored": result.scoredCount,
                                         "credited": credited, "easierDone": app.progress.easierStepsDone[song.id]?.sorted() ?? [],
                                         "attempts": app.songProgress(song.id).attempts, "songsSaved": app.progress.songs.count])
            }
        } else {
            // A mix step is completed by its whole run of phrases, not by one clean phrase. Free practice earns no step.
            defer { onAttemptCompleted?(result, spec) }
            let curriculumStep = credited && step?.kind != .mix ? song.steps.first { $0.id == step?.id } : nil
            reviewNote = app.recordAttempt(song: song, step: curriculumStep, report: result, context: context,
                                           technique: measured, seconds: Date().timeIntervalSince(attemptBegan), trace: trace)
            celebration = StepCelebration.message(stepId: step?.id, steps: song.steps,
                                                  completedNow: (curriculumStep != nil && result.result == .pass) || mixJustCompleted,
                                                  doneBefore: doneBefore, doneAfter: app.songProgress(song.id).completedSteps,
                                                  settled: StepNeeds.of(song).settled)
            if let script = LaunchScreen.autoPlay, !script.hasPrefix("rhythm-hands-free"), !script.hasPrefix("rhythm-transition"),
               !script.contains("-compare"), !script.hasPrefix("just-play"), !script.hasPrefix("by-heart"), !script.hasPrefix("lead"), !script.hasPrefix("whole"), !script.hasPrefix("touch") {
                let saved = app.songProgress(song.id)
                var fields: [String: Any] = [
                    "script": script, "result": result.result.rawValue, "errorFree": result.isErrorFree, "mistakes": result.mistakeCount,
                    "matched": result.matchedCount, "scored": result.scoredCount, "label": RunLabel(result).title,
                    "attempts": saved.attempts, "gradedRuns": saved.gradedRuns, "passedRuns": saved.passedRuns,
                    "errorFreeRuns": saved.errorFreeRuns, "interruptedRuns": saved.interruptedRuns, "reviewBox": saved.reviewBox,
                    "recordings": app.traceStore.files(songId: song.id).count, "tailEvents": events.filter { $0.timeUs > t.totalUs }.count,
                    "credited": credited, "stepId": step?.id ?? "", "completedSteps": saved.completedSteps.count,
                    "playedHand": spec.hand.rawValue, "playedMode": spec.mode.rawValue, "praised": pitchPraise != nil,
                    "suggestion": advice.action.rawValue, "button": suggestionButtonTitle,
                ]
                if let held = measured.heldFullShare { fields["heldFullShare"] = held }
                app.writeAutoPlayResult(fields)
            }
        }
        refreshKeyboard()
        // The measure the result names to work on, outlined on the music. The next run's clearMarks removes it.
        notation.outlineMeasure(result.troubleMeasures.first)
        // The strip shows the hint for that measure, so its tip is about the bar to work on.
        if let trouble = result.troubleMeasures.first { showHarmonyHint(measure: trouble) }
        refreshDoneSteps()
        if continueLead(after: result, timeline: t, seconds: Date().timeIntervalSince(attemptBegan)) { return }
        if continueHandsFree(after: result, spec: spec) { return }
        if continueJustPlay(after: result, spec: spec, advice: advice) { return }
        wellDone = celebration
        showSummary = true
    }

    // MARK: Hands-free practice

    var allowsHandsFree: Bool {
        !unassisted && onExerciseFinished == nil && step?.kind != .mix && step?.kind != .listen
            && (onAttemptCompleted == nil || (mode == .rhythm && assignment?.isSatisfied(by: currentSpec) == true))
    }

    func beginHandsFree(goal: Int) {
        guard allowsHandsFree, canStart, !isBusy, !showSummary, pitchLesson == nil, tapRhythm == nil,
              let set = HandsFreeSet(start: currentSpec, goal: goal) else { return }
        guard app.readyForCountIn else {
            feedback = "Release the keys and pedal, then start hands-free practice again."
            return
        }
        pitchTarget = nil
        startTake(set)
    }

    private func startTake(_ set: HandsFreeSet) {
        // start() uses stop() for cleanup. Only attach the set after the normal count-in is scheduled.
        handsFree = nil
        tempoPercent = set.next.tempoPercent
        passageChanged()
        start()
        guard phase == .countIn else { return }
        handsFree = set
        feedback = "Run \(set.takes + 1) · \(tempoPercent)% · Goal \(set.goal)%"
        if LaunchScreen.autoPlay?.hasPrefix("rhythm-hands-free") == true, let t = timeline {
            let lead = Double(startUs - Clock.nowUs) / 1_000_000
            for attack in t.attacks(for: hand).strikes {
                press(attack.midi, at: lead + Double(attack.timeUs) / 1_000_000,
                      hold: max(0.08, Double(attack.durationUs) / 1_000_000 * 0.85))
            }
        }
    }

    /// A real run has just been saved through the normal path. Keep the result available
    /// during the break but don't put a card over the score before the next count-in.
    private func continueHandsFree(after result: AttemptReport, spec: AttemptSpec) -> Bool {
        guard var set = handsFree else { return false }
        set.record(result, played: spec, heardNotes: heardRun != nil, repeatedPitch: pitchTarget?.repeated == true)
        if set.end != nil {
            handsFree = nil
            handsFreeResult = (set.message, set.end == .goal)
            if let script = LaunchScreen.autoPlay, script.hasPrefix("rhythm-hands-free") {
                let saved = app.songProgress(song.id)
                app.writeAutoPlayResult(["script": script, "result": result.result.rawValue, "errorFree": result.isErrorFree,
                                         "speed": spec.tempoPercent, "goalReached": set.end == .goal,
                                         "attempts": saved.attempts, "gradedRuns": saved.gradedRuns,
                                         "recordings": app.traceStore.files(songId: song.id).count])
            }
            feedback = set.message
            return false
        }
        handsFree = set
        phase = .betweenTakes
        feedback = set.message
        checkPause(HandsFreePause(now: Self.now), token: attemptToken, played: spec)
        return true
    }

    private func finishPause() {
        guard phase == .betweenTakes else { return }
        if justPlaying && handsFree == nil {
            phase = .finished
            feedback = byHeart?.openingLine ?? JustPlay.stoppedLine(rounds: rounds)
            return
        }
        handsFree = nil
        phase = .finished
        feedback = "Hands-free practice ended. Start again when ready."
        handsFreeResult = (feedback, false)
        showSummary = true
    }

    /// No timers while playing. The attempt token and phase make old callbacks harmless
    /// after Stop, a settings change, leaving the app, or starting a different set.
    private func checkPause(_ pause: HandsFreePause, token: Int, played: AttemptSpec) {
        guard phase == .betweenTakes, attemptToken == token, let set = handsFree else { return }
        var gate = pause
        let valid = canStart && allowsHandsFree && currentSpec == played && !showSummary
        switch gate.check(now: Self.now, valid: valid, released: app.readyForCountIn) {
        case .cancel: finishPause(); return
        case .start: startTake(set); return
        case .release:
            let line = "Lift the keys and pedal for the next count-in."
            if feedback != line { feedback = line }
        case .wait:
            if feedback != set.message { feedback = set.message }
        }
        let next = gate
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.checkPause(next, token: token, played: played)
        }
    }

    // MARK: Isolated pitch practice

    private func updatePitchTarget(_ result: AttemptReport, _ spec: AttemptSpec) {
        pitchPraise = nil
        if let note = returningNote, note.fixed(in: result, playing: spec),
           score.measures.indices.contains(note.bar) {
            pitchPraise = "You got \(noteName(note.expected)) in bar \(score.measures[note.bar].number) this time."
        }
        returningNote = nil
        // A mix has already queued its next phrase. Checks and exercises keep their own help rules.
        guard !unassisted, onExerciseFinished == nil, step?.kind != .mix, step?.kind != .listen else {
            pitchTarget = nil
            return
        }
        pitchTarget = PitchCorrection.choose(result, spec: spec, previous: pitchTarget)
    }

    var offersPitchLesson: Bool {
        showSummary && canStart && pitchTarget?.spec == currentSpec
    }

    func openPitchLesson() {
        guard offersPitchLesson, let target = pitchTarget,
              let drill = PitchDrill(score: score, target: target, tolerances: gradingTolerances, kept: keptNoteIds) else { return }
        pendingReturn = nil
        pitchLesson = PitchLessonPlayer(drill: drill, owner: self)
    }

    func finishPitchLesson(_ player: PitchLessonPlayer) {
        guard pitchLesson === player, player.drill.finished, canStart, app.heldNotes.isEmpty else { return }
        pendingReturn = player.drill.target
        pitchLesson = nil
    }

    func pitchLessonClosed() {
        held = app.heldNotes
        wrongHeld = []
        correctHeld = []
        refreshKeyboard()
        defer { pendingReturn = nil }
        guard let target = pendingReturn, target.spec == currentSpec, canStart,
              showSummary, app.heldNotes.isEmpty else { return }
        // The child only touched its own timeline. Preserve the step, speed, hand, loop and plan callback.
        tryAgain()
        returningNote = target
    }

    // MARK: Transition practice

    private var transitionContextNow: TransitionContext {
        TransitionContext(spec: currentSpec, stepID: step?.id, tolerances: app.tolerances)
    }

    private func resetTransitionHistory() {
        transitionHistory = TransitionHistory()
        transitionContext = nil
    }

    private func updateTransitionOffer(_ result: AttemptReport, spec: AttemptSpec, timeline: PassageTimeline) {
        transitionOffer = nil
        transitionPraise = nil
        let retry = checkingTransition
        checkingTransition = nil
        guard spec.mode == .rhythm, result.result.isGraded, !result.rewound,
              !unassisted, onExerciseFinished == nil, easier == nil, handsFree == nil, focusStep == nil,
              step?.kind != .mix, step?.kind != .listen, transitionContext == transitionContextNow,
              spec == currentSpec, result.matchedCount > 0 else { return }
        let observation = TransitionDetector.inspect(report: result, timeline: timeline, hand: spec.hand, phrases: song.phrases,
                                                score: score, tolerance: gradingTolerances)
        if let retry, observation.onTime.contains(retry) {
            transitionPraise = "You came into bar \(score.measures[retry].number) on time."
            transitionHistory.clear(retry)
        }
        let candidates = transitionHistory.record(observation.late)
        guard pitchTarget?.repeated != true else { return }
        for bar in candidates {
            let speed = max(40, spec.tempoPercent - 15)
            if let excerpt = TransitionExcerpt(score: score, approach: bar - 1, hand: spec.hand, tempoPercent: speed) {
                transitionOffer = (bar, excerpt)
                break
            }
        }
    }

    var offeredTransitionBar: Int? {
        guard showSummary, canStart, transitionContext == transitionContextNow else { return nil }
        return transitionOffer?.bar
    }

    func openTransitionLesson() {
        guard let bar = offeredTransitionBar, let offer = transitionOffer else { return }
        transitionLesson = TransitionLessonPlayer(owner: self, arrival: bar, excerpt: offer.excerpt, tolerances: gradingTolerances)
    }

    func finishTransitionLesson(_ player: TransitionLessonPlayer) {
        guard transitionLesson === player, player.canReturn, player.spec == currentSpec else { return }
        pendingTransitionReturn = offeredTransitionBar
        player.pause()
        transitionLesson = nil
    }

    func transitionLessonClosed() {
        held = app.heldNotes
        wrongHeld = []
        correctHeld = []
        refreshKeyboard()
        defer { pendingTransitionReturn = nil }
        guard let bar = pendingTransitionReturn, bar == offeredTransitionBar,
              app.readyForCountIn, !drawingMusic else { return }
        tryAgain()
        if phase == .countIn { checkingTransition = bar }
    }

    // MARK: After an attempt

    var nextStep: LearningStep? {
        // A plan or Continue practice owns the next assignment. Done returns to its presenter.
        guard onAttemptCompleted == nil else { return nil }
        guard let step, let index = song.steps.firstIndex(where: { $0.id == step.id }), index + 1 < song.steps.count else { return nil }
        // The next one still needed; the last steps of a song can all be past that.
        return song.steps[(index + 1)...].first { !notNeededSteps.contains($0.id) } ?? song.steps[index + 1]
    }

    func applySuggestion() {
        guard let s = suggestion else { return }
        switch s.action {
        case .nextStep:
            if let next = nextStep { apply(step: next) }
        case .speedUp, .slowDown:
            if let tempo = s.tempoPercent { tempoPercent = tempo }
            passageChanged()
        case .shortenLoop:
            if let a = s.firstMeasure, let b = s.lastMeasure {
                if justPlaying { narrow(to: a, b) } else { firstMeasure = a; lastMeasure = b }
            }
            passageChanged()
        case .oneHand:
            hand = s.hand ?? .right
            passageChanged()
        case .repeatSame, .checkConnection:
            passageChanged()
        case .backToStep:
            // Free practice passed on a step's screen (audit finding 2): the step's own bars, hand, mode and speed come
            // back, for a run that counts. A mix keeps its order; its phrase is already the step's.
            if let step {
                if step.kind != .mix && (firstMeasure != step.firstMeasure || lastMeasure != step.lastMeasure) { apply(step: step) }
                else { restoreStepSettings() }
            }
        }
        showSummary = false
        // Another go at the same kind of run starts at once, with its count-in: no second tap on Start. Not a new step
        // (its instructions are read first), a change of hand (the screen's hand observer restarts the passage), a
        // mix (it moves on by itself) or after a disconnect.
        let again: Bool
        switch s.action {
        case .repeatSame, .speedUp, .slowDown, .shortenLoop: again = true
        case .nextStep, .oneHand, .checkConnection, .backToStep: again = false
        }
        if again && step?.kind != .mix && step?.kind != .listen && canStart { start() }
    }

    /// The screen's mode observer: a mode chosen on screen resets the passage; one the model set up already did.
    func modeChanged() {
        guard mode != passageMode else { return }
        passageChanged()
    }

    /// "Practise bar N" in the result: the bar the result names to work on, offered while the result shows. Not when the
    /// main button already loops that bar in Wait for me, or after a Listen step.
    var practiseBarMeasure: Int? {
        guard showSummary, let report, step?.kind != .listen, canStart, suggestion?.tapFirstMeasure == nil else { return nil }
        guard let bar = PractiseBar.target(report, loop: min(firstMeasure, lastMeasure)...max(firstMeasure, lastMeasure)) else { return nil }
        if mode == .wait, suggestion?.action == .shortenLoop, suggestion?.firstMeasure == bar, suggestion?.lastMeasure == bar { return nil }
        return bar
    }

    /// That one bar in Wait for me, starting at once. The step is left, so the run does not count towards it; where Just
    /// play is allowed the bar goes round until Stop, and the bars strip has the way back.
    func practiseBar() {
        guard let bar = practiseBarMeasure else { return }
        narrow(to: bar, bar)
        mode = .wait
        passageChanged()
        start()
    }

    /// Measures to tap the rhythm of, after a run whose trouble was timing.
    struct TapRhythm: Identifiable, Hashable { let first: Int; let last: Int; var id: String { "\(first)-\(last)" } }
    @Published var tapRhythm: TapRhythm?

    /// "Tap the rhythm of measure N" in the result, when the advice is about timing.
    var tapRhythmOffer: TapRhythm? {
        if guidedFocus, focusAction == .rhythm, showSummary, canStart {
            let bar = report?.troubleMeasures.first ?? firstMeasure
            let index = min(lastMeasure, max(firstMeasure, bar))
            return TapRhythm(first: index, last: index)
        }
        guard showSummary, let s = suggestion, let a = s.tapFirstMeasure, let b = s.tapLastMeasure, canStart else { return nil }
        return TapRhythm(first: min(a, b), last: max(a, b))
    }

    /// Opens rhythm-only tapping for those measures, at this speed, for this hand. Free practice: it saves no run.
    func openTapRhythm() {
        tapReturn = nil
        tapRhythm = tapRhythmOffer
    }

    func finishedTap(_ result: AttemptReport) {
        if lead != nil { return leadTapped(result) }
        guard guidedFocus, focusAction == .rhythm, result.result.isGraded else { return }
        tapReturn = currentSpec
        tapRhythm = nil
    }

    /// The tapping sheet took the piano's keys; give them back to this screen. On the next turn of the main loop: the
    /// sheet's own disappear step lets go of the keys, and it can run after this.
    func tapRhythmClosed() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.attachInput()
            if self.lead != nil { return self.leadTapClosed() }
            defer { self.tapReturn = nil }
            guard self.tapReturn == self.currentSpec, self.showSummary, self.canStart,
                  self.app.readyForCountIn, !self.isBusy else { return }
            self.tryAgain()
        }
    }

    func takeFocusAction(_ action: FocusCoach.Action) {
        guard guidedFocus, !isBusy, showSummary, action == focusAction else { return }
        switch action {
        case .pitch:
            openPitchLesson()
            if pitchLesson == nil { tryAgain() }
        case .rhythm: openTapRhythm()
        case .slower(let speed), .faster(let speed):
            tempoPercent = speed
            tryAgain()
        case .isolate(let bar):
            firstMeasure = bar
            lastMeasure = bar
            tryAgain()
        case .restore:
            if let focusStep { apply(step: focusStep) }
        case .retry: tryAgain()
        case .lessHelp, .proceed: break // The presenter opens the unassisted check.
        }
    }

    /// The result panel's plain "Try again": the same passage once more, starting at once.
    func tryAgain() {
        passageChanged()
        if step?.kind != .listen && canStart { start() }
    }

    var suggestionButtonTitle: String {
        // Only while a mix step is still the step: a tapped loop or the whole piece is free practice, not the next phrase.
        if step?.kind == .mix, let mix, suggestion?.action == .repeatSame, !mix.isFinished { return "Next phrase" }
        switch suggestion?.action {
        case .nextStep:
            guard let next = nextStep else { return "Done" }
            // The next step by name when it is in the same phrase: "Next: In time, slowly" (UX plan 8.4).
            let label = StepStripLabel(next)
            if let step, label.heading != nil, label.heading == StepStripLabel(step).heading { return "Next: \(label.title)" }
            return "Next step"
        case .speedUp: return "Try it faster"
        case .slowDown: return "Slow down"
        case .shortenLoop: return "Loop the hard spot"
        case .oneHand: return "One hand"
        case .checkConnection: return "OK"
        case .backToStep: return "Back to the step"
        // "Once more" after a pass: "Try again" read as if the run had failed (UX plan 8.4).
        case .repeatSame, .none: return report?.result == .pass ? "Once more" : "Try again"
        }
    }

    // MARK: Keyboard picture

    func refreshKeyboard() {
        var marks: [Int: KeyMark] = [:]
        var labels: [Int: String] = [:]
        let showNames = leadShowsNames ?? (!unassisted && (helpSettings.showNoteNames || (wait?.needsHint ?? false)))
        if (phase == .playing || phase == .countIn || leadAsksForKeys) && !fromMemory {
            // In a lesson, no dots for a hand whose bar is known.
            let less = lead == nil ? nil : leadLess(in: dueBar)
            for note in expectedNow where less?.has(expectedHands[note]) != true { marks[note] = .expected; if showNames { labels[note] = nameNow(note) } }
        }
        // By heart, the other hand's part is heard and not shown: its keys would be read, not remembered.
        for note in soundingDemo where byHeart == nil || phase == .demo { marks[note] = replayWrong.contains(note) ? .wrong : .shown }
        for note in held {
            if wrongHeld.contains(note) { marks[note] = .wrong }
            else if correctHeld.contains(note) { marks[note] = .correct }
            else if marks[note] == nil { marks[note] = .neutral }
        }
        var hands: [Int: Hand] = [:], fingers: [Int: Int] = [:]
        for (note, mark) in marks where mark == .expected { hands[note] = expectedHands[note]; fingers[note] = expectedFingers[note] }
        if keyMarks != marks { keyMarks = marks }
        if keyLabels != labels { keyLabels = labels }
        if keyHands != hands { keyHands = hands }
        if keyFingers != fingers { keyFingers = fingers }
    }

    /// The finger numbers the music shows for these notes; none with the hand guide off.
    private func fingers(of attacks: [ExpectedAttack]) -> [Int: Int] {
        guard handGuideLevel != .off else { return [:] }
        let chords = notationFingers()
        var out: [Int: Int] = [:]
        for a in attacks { if let f = a.finger ?? chords[a.noteId] { out[a.midi] = f } }
        return out
    }

    private static func hands(of attacks: [ExpectedAttack]) -> [Int: Hand] {
        var out: [Int: Hand] = [:]
        for a in attacks where out[a.midi] != .right { out[a.midi] = a.hand }
        return out
    }
}

extension PracticeViewModel.Phase {
    /// Something is going: a demonstration, a run (counting in, playing, paused by a disconnect) or its release tail.
    var isBusy: Bool { self == .demo || self == .countIn || self == .playing || self == .paused || self == .observing || self == .betweenTakes }
    /// Includes the pause between hands-free takes.
    var isRunning: Bool { self == .playing || self == .countIn || self == .paused || self == .betweenTakes }
}
