import SwiftUI
import PianoCore

struct PracticeView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var model: PracticeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var showResultDetails = false
    /// The step strip's height, measured while no run is going, for the plain line that replaces it during a run.
    @State private var headerSize: CGSize = .zero
    /// The practice screen's size, measured only while no run is going (as RememberSize does elsewhere).
    @State private var screenSize: CGSize = .zero
    /// A short screen (an iPad held sideways): the feedback keeps one line, the keyboard is a little shorter and the
    /// controls and the bands around the music are tighter, so a whole line of music, both hands, has room above at a
    /// larger size (UX plan 6.5).
    private var compact: Bool { screenSize.height > 0 && screenSize.height < 900 }
    @State private var inspectHands = false

    @ViewBuilder private var practiceKeyboard: some View {
        let range = model.keyboardRange
        let height: CGFloat = compact ? 100 : 128
        // By heart, a hidden bar shows the keys without hands: the same keyboard, so that nothing moves from bar to bar.
        // So does a lesson, once a bar is known.
        if drawsHands && (!model.drawnHands.parts.isEmpty || model.byHeart != nil || model.leadLook != nil) {
            // Keep the same total space below the music. Use more of it for the palm.
            let rest = CGFloat(HandPicture.restHeight(compact: compact))
            let palm = rest + (compact ? 4 : 12)
            DrawnKeyboard(frame: model.drawnHands, range: range, marks: model.keyMarks,
                          labels: model.keyLabels, rest: palm)
                .equatable()
                .frame(height: height + rest)
                .padding(.horizontal, 6)
            HStack(spacing: 12) {
                Button {
                    inspectHands = true
                } label: {
                    Label("Hand positions", systemImage: "hand.raised")
                        .font(.subheadline.weight(.semibold))
                }
                .disabled(model.fromMemory || model.isBusy && model.phase != .paused && !(model.mode == .wait && model.phase == .playing))
                Spacer()
                DraftInfoTag(info: Self.drawnHandsDraft).disabled(model.isRunning)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
            .sheet(isPresented: $inspectHands) { HandInspection(frame: model.drawnHands) }
            .onChange(of: model.drawnHands) { _, _ in
                inspectHands = LaunchScreen.requested != nil && model.phase == .playing
                    && ProcessInfo.processInfo.arguments.contains("-uiInspectPose")
            }
        } else {
            KeyboardView(lowest: range.lowerBound, highest: range.upperBound, marks: model.keyMarks,
                         labels: model.keyLabels, keyHands: model.keyHands, keyFingers: model.keyFingers, handCues: model.handCues)
                .frame(height: height)
                .padding(.horizontal, 6)
        }
    }

    /// Hand guide set to Drawn hands, and this screen shows the guide.
    private var drawsHands: Bool { model.handGuideLevel == .full }
    /// What the drawn hands' "Draft" tag says (UX plan 8.7).
    private static let drawnHandsDraft = SettingInfo(title: "The drawn hands", lines: [
        "Suggested hand positions, worked out from the music's finger numbers. A teacher has not checked them.",
        "The app can't see your hands: it hears only the keys you play."])
    /// One line of the hint strip, at the current text size.
    @ScaledMetric(relativeTo: .subheadline) private var hintLine: CGFloat = 20
    private var narrow: Bool { screenSize.width > 0 && screenSize.width < 700 }
    /// A narrow window with the text size turned up: the message may take more, smaller lines in the same height, and the
    /// step's line leaves out its name. At the ordinary text size nothing here changes.
    private var tight: Bool { narrow && dynamicTypeSize.isTurnedUp }
    /// Hints, Hands and Loop go up beside the connection pill where the window is wide enough for them next to the
    /// title (an iPad held sideways), so the controls under the keyboard fit one row and the music gets that row
    /// (UX plan 8.1a). Upright and in Split View they stay at the end of the controls. Measured only while idle.
    private var toolsUp: Bool { screenSize.width >= 1100 }
    /// "Something's off" beside the flag only where the title, the pill and the tools leave room for it (upright on a large
    /// iPad, the widest windows sideways, by heart sideways); elsewhere the flag alone.
    private var flagWords: Bool {
        dynamicTypeSize <= .xLarge && (screenSize.width >= 1300 || screenSize.width >= 1000 && !(toolsUp && model.byHeart == nil))
    }
    private var hintLayout: ChordHintBox.Layout {
        if compact { return .oneLine }
        if narrow || dynamicTypeSize.isAccessibilitySize { return .stacked }
        return .columns
    }
    private var hintHeight: CGFloat {
        switch hintLayout {
        case .oneLine: return hintLine + 10
        case .stacked: return hintLine * 2 + 12
        case .columns: return hintLine * 2 + 26
        }
    }
    /// Height of the feedback area's second line, at the current text size.
    @ScaledMetric(relativeTo: .subheadline) private var secondaryLineHeight: CGFloat = 22
    /// One line of the feedback message, at the current text size (title 2, to be read from the bench: UX plan 8.1b).
    @ScaledMetric(relativeTo: .title2) private var feedbackLineHeight: CGFloat = 28
    /// One line of the full-sentence hand hints: the hint's type is title 3 upright, headline on a short screen.
    @ScaledMetric(relativeTo: .title3) private var sentenceLineTall: CGFloat = 26
    @ScaledMetric(relativeTo: .headline) private var sentenceLineShort: CGFloat = 22
    private var handHints: HandHintStyle { app.progress.settings.handHints }
    /// A sentence may take two lines in a narrow window (Split View) or at the large text sizes; otherwise one.
    private var sentenceWraps: Bool { narrow || dynamicTypeSize.isAccessibilitySize }
    /// Sideways, with both hands in the passage: the two sentences side by side, the left hand's on the left, one line
    /// in all and in the larger type (UX plan 8.1b). Not in a narrow window or with large text, where a sentence may
    /// need two lines. Fixed for the passage, like the band's height.
    private var sentencesSideBySide: Bool { compact && !sentenceWraps && cueLines == 2 }
    /// A lesson keeps the room for both hands, whichever plays: its turns come one after the other.
    private var cueLines: Int { model.leadLook != nil ? 2 : model.cueLines }
    /// The room the full sentences take: a line (or two) per hand that plays in the passage, or one line for both side
    /// by side. Fixed while the passage lasts, so the music never moves during a run.
    private var sentenceBandHeight: CGFloat {
        let line = min(compact && !sentencesSideBySide ? sentenceLineShort : sentenceLineTall, compact ? 34 : 40)
        let hands: CGFloat = sentencesSideBySide ? 1 : CGFloat(max(1, cueLines))
        return hands * line * (sentenceWraps ? 2 : 1) + (hands - 1) * 2
    }
    /// The hint strip leaves out its finger symbols for a hand's place or move when the full sentences under the music
    /// already say it (UX plan 8.1b); a chord's fingers, which the sentences do not give, stay.
    private var hintHidesHandMoves: Bool { model.cueLines > 0 }
    private let showsSteps: Bool
    /// The step strip: only when the screen was opened on one of the song's own steps (not free practice,
    /// a lesson exercise, or a step made up for the screen such as Today's focus).
    private let showsStepStrip: Bool
    /// Plan, Continue practice and check screens show the strip for orientation, but keep the step they were opened
    /// on: their callbacks and help settings belong to that step.
    private let stepStripSwitches: Bool

    /// `justPlay`: opened to play, not to learn a step: any bars, no result card unless asked for (UX plan, "Just play").
    /// `byHeart`: opened to learn the song by heart (docs/BY-HEART.md). `spot`: opened on something noted there.
    /// `lead`: a lesson, in which the app says what comes next (docs/THE-APP-LEADS.md).
    init(app: AppModel, song: SongEntry, step: LearningStep? = nil, easier: EasierStep? = nil, justPlay: Bool = false, byHeart: Bool = false, unassisted: Bool = false, hideHandGuide: Bool = false, guidedFocus: Bool = false,
         spot: NotedSpot? = nil,   // before the closures: callers pass the last one after the brackets
         lead: LeadOpening? = nil, whole: (lesson: WholeLessonModel, turn: WholeTurn)? = nil,
         listenLoudness: [String: Int] = [:],
         onAttemptCompleted: ((AttemptReport, AttemptSpec) -> Void)? = nil,
         onExerciseFinished: ((AttemptReport, TechniqueReport?, AttemptSpec) -> Void)? = nil) {
        // Built inside the autoclosure, so it runs once per screen. A parent re-evaluates `PracticeView(...)` on every
        // key press (it observes AppModel); building the model here each time made a web view and a sequencer for nothing.
        _model = StateObject(wrappedValue: Self.makeModel(app: app, song: song, step: step, easier: easier, justPlay: justPlay, byHeart: byHeart, unassisted: unassisted,
                                                          hideHandGuide: hideHandGuide, guidedFocus: guidedFocus, onAttemptCompleted: onAttemptCompleted,
                                                          onExerciseFinished: onExerciseFinished, spot: spot, lead: lead, whole: whole, listenLoudness: listenLoudness))
        showsSteps = onExerciseFinished == nil
        showsStepStrip = onExerciseFinished == nil && step.map { s in song.steps.contains { $0.id == s.id } } == true
        stepStripSwitches = onAttemptCompleted == nil && !unassisted && !hideHandGuide
    }

    private static func makeModel(app: AppModel, song: SongEntry, step: LearningStep?, easier: EasierStep?, justPlay: Bool, byHeart: Bool, unassisted: Bool, hideHandGuide: Bool, guidedFocus: Bool,
                                  onAttemptCompleted: ((AttemptReport, AttemptSpec) -> Void)?,
                                  onExerciseFinished: ((AttemptReport, TechniqueReport?, AttemptSpec) -> Void)?, spot: NotedSpot?, lead: LeadOpening?,
                                  whole: (lesson: WholeLessonModel, turn: WholeTurn)?, listenLoudness: [String: Int]) -> PracticeViewModel {
        let viewModel = PracticeViewModel(app: app, song: song, step: step, easier: easier, justPlay: justPlay, byHeart: byHeart, lead: lead)
        viewModel.unassisted = unassisted
        viewModel.listenLoudness = listenLoudness
        viewModel.hideHandGuide = hideHandGuide
        viewModel.focusStep = guidedFocus ? step : nil
        viewModel.onAttemptCompleted = onAttemptCompleted
        viewModel.onExerciseFinished = onExerciseFinished
        if let spot { viewModel.open(spot) }
        if let whole { viewModel.openWhole(whole.lesson, whole.turn) }
        return viewModel
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                NotationView(controller: model.notation)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Sheet music for \(model.song.title), \(passageText)")
                    .accessibilityHint(model.byHeart != nil ? "The notes you play from memory are left out." : model.preset == .play ? "Follow the score. The keyboard is hidden." : "Play the highlighted keys on the keyboard.")
                // Upright, the music area ends partway through the line after the current one: a short fade to the
                // page's white instead of a staff cut off in mid-air at the hint strip (UX plan 7.7). Sideways the
                // music is fitted to whole lines, so there is none.
                if !compact { MusicBottomFade() }
                NotationDrawingOverlay(controller: model.notation)
                NotationErrorOverlay(controller: model.notation, retry: { model.reloadNotation() }, back: { dismiss() })
                if let count = model.countInText {
                    Text(count)
                        .font(.system(size: 120, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 4)
                        // Solid, not frosted: a blur over the music's web view costs frames, and the number reads better.
                        .background(Color(.systemBackground).opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.secondary.opacity(0.4), lineWidth: 1))
                        .accessibilityLabel("Count in \(count)")
                }
                if case .find(let item, let why)? = model.leadLook?.over, model.leadLook?.stage != .mine {
                    LeadFind(item: item, why: why, shapes: model.leadShapes(of: item), names: model.song.barNames).equatable()
                }
            }
            // Not on a test or a "no hand guide" step: the strip names chords and fingers, which those steps leave out.
            // Nor by heart: it would name the chord of a hidden bar.
            // In a lesson the strip of the pattern's boxes has the hints' place, at the same height, so nothing jumps.
            if let look = model.leadLook {
                LeadStrip(cells: look.cells, guide: model.teach, showsBoxes: look.showsBoxes, short: compact).equatable().frame(height: hintHeight)
            } else if model.helpSettings.showChordHints && !model.unassisted && !model.hideHandGuide && model.byHeart == nil {
                // Under the music, not over it (laid over the corner it hid the last bar). Always this height while
                // the setting is on, empty when the measure has no hint, so the music's web view never resizes.
                // Sideways (short) it is one line, so the music has room for a whole line; in Split View or with large
                // text the columns are stacked. The height follows the text size, so nothing is cut short.
                ChordHintBox(hint: model.harmonyHint, layout: hintLayout, hidesHandMoves: hintHidesHandMoves)
                    .equatable()
                    .frame(height: hintHeight)
            }
            ProgressView(value: model.progressFraction).tint(Color.brand).accessibilityLabel("Progress through the passage")
            // The feedback line, keyboard and controls are always in the view tree, at a height that does not change at
            // Start or during a run, so the web view with the music never resizes. After a run the result card is laid
            // over this whole region (and scrolls inside it if it needs more room), so the music stays fully visible
            // and undimmed (UX plan 5.1).
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    feedbackLine
                    if model.preset != .play {
                        practiceKeyboard
                    }
                }
                if let look = model.leadLook {
                    LeadControls(look: look, model: model, short: compact, narrow: narrow).equatable()
                } else {
                    ControlsBar(model: model, app: app, short: compact, showsTools: !toolsUp && model.byHeart == nil)
                        .equatable()
                }
            }
            // One surface under the white music (UX plan 8.1b): the hint strip, the message, the keyboard and the
            // controls all on the paper.
            .background(Color.paper)
            .accessibilityHidden(model.showSummary || model.byHeartCard != nil || model.leadLook?.stage == .end)
            .overlay {
                if model.showSummary, let report = model.report {
                    ResultPanel(model: model, report: report, showsSteps: showsSteps,
                                close: { dismiss() }, showDetails: { showResultDetails = true })
                } else if let session = model.byHeart, let outcome = model.byHeartCard {
                    ByHeartCard(song: model.song, outcome: outcome, known: session.progress.knownPhrases(in: session.plan),
                                phrases: session.plan.phrases.count, knowsWhole: session.progress.knowsWhole(session.plan),
                                next: session.nextTitle, goOn: { model.byHeartGoOn() }, onceMore: { model.byHeartOnceMore() },
                                close: { model.closeByHeartCard() })
                } else if case .end(let end)? = model.leadLook?.over {
                    LeadEndCard(end: end, isPart: model.whole != nil, goOn: { model.leadWent() }, done: { dismiss() })
                }
            }
            // A step or the song was just finished (after a run, or Listen as the last step): a tick and one line,
            // for under a second (UX plan 3.3). Never during a run: Start and Listen clear it first.
            .overlay(alignment: .top) {
                if let line = model.wellDone { WellDoneFlash(text: line).offset(y: -26) }
            }
        }
        .modifier(RememberSize(size: $screenSize, measuring: !model.isRunning))
        .overlay { leadCard }
        .navigationTitle(model.song.title)
        .navigationBarTitleDisplayMode(.inline)
        // The top bar from its own Equatable view, so it is built again only when the passage changes, not on every
        // update of this screen during a run (speed budget).
        .background(PracticeTopBar(title: ((narrow ? model.leadLook?.shortTitle : model.leadLook?.title) ?? model.song.title).barsTogether,
                                   passage: (model.leadLook.map { narrow ? $0.under : $0.underWide } ?? passageAndKey).barsTogether, narrow: narrow,
                                   tools: (model.leadLook != nil ? !narrow : toolsUp) && model.byHeart == nil
                                       ? PracticeTools(model: model, app: app, inTopBar: true, loops: model.leadLook == nil) : nil,
                                   flag: SpotFlagButton(model: model, app: app, words: flagWords && model.leadLook == nil)).equatable())
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
        // Leaving the app during an in-time run stops it without saving (a paused run must not be graded).
        .onChange(of: scenePhase) { _, phase in
            if phase == .background || (phase == .inactive && model.handsFree != nil) { model.appLeft() }
        }
        .onChange(of: app.progress.settings.handGuide) { _, _ in model.handGuideChanged() }
        .onChange(of: app.progress.settings.handSize) { _, _ in model.handSizeChanged() }
        .onChange(of: app.progress.settings.musicSize) { _, _ in model.reloadNotation() }
        .onChange(of: app.progress.settings.showChordNames) { _, _ in model.reloadNotation() }
        .onChange(of: dynamicTypeSize) { _, _ in model.reloadNotation() }
        // Turned sideways or upright while idle: draw for the new width and height, so a whole line fits again.
        // `screenSize` is not measured during a run, so this never redraws mid-run.
        .onChange(of: screenSize) { old, new in
            // The first measurement turns on the short layout when sideways, which gives the music a different height.
            let firstShort = old == .zero && new.height > 0 && new.height < 900
            let turned = old != .zero && (abs(old.width - new.width) > 40 || abs(old.height - new.height) > 40)
            if firstShort || turned { model.reloadNotation() }
        }
        // Once per change, here at the root: on the pickers it was attached once per layout alternative.
        // The page keeps the line being played above the fade. `compact` follows `screenSize`, never measured mid-run.
        .onChange(of: compact, initial: true) { _, short in model.notation.bottomFade = short ? 0 : Int(MusicBottomFade.height) }
        // A lesson sets its own hands, turn by turn.
        .onChange(of: model.hand) { _, _ in if model.leadLook == nil { model.passageChanged() } }
        .onChange(of: model.mode) { _, _ in model.modeChanged() }
        // The full result, only on request from the panel.
        .sheet(isPresented: $showResultDetails) { SummaryView(model: model, showsSteps: showsSteps, close: { dismiss() }) }
        .sheet(item: $model.pitchLesson, onDismiss: { model.pitchLessonClosed() }) { player in
            PitchLessonView(player: player) { model.finishPitchLesson(player) }
                .environmentObject(app)
                // A sheet is not inside the screenshots' narrow frame (`RootView`): give it the same width there.
                .frame(maxWidth: LaunchScreen.narrow ? 400 : .infinity)
        }
        .sheet(item: $model.transitionLesson, onDismiss: { model.transitionLessonClosed() }) { player in
            TransitionLessonView(player: player) { model.finishTransitionLesson(player) }
                .environmentObject(app)
                .frame(maxWidth: LaunchScreen.narrow ? 400 : .infinity)
        }
        .sheet(item: $model.comparison, onDismiss: { model.comparisonClosed() }) { player in
            ComparisonView(player: player) { model.practiseFromComparison(player) }
                .environmentObject(app)
                .frame(maxWidth: LaunchScreen.narrow ? 400 : LaunchScreen.sidewaysSheet?.width ?? .infinity,
                       maxHeight: LaunchScreen.sidewaysSheet?.height ?? .infinity)
        }
        .sheet(item: $model.tapRhythm, onDismiss: { model.tapRhythmClosed() }) { tap in
            NavigationStack {
                RhythmTapView(song: model.song, first: tap.first, last: tap.last, hand: model.hand, tempoPercent: model.tempoPercent,
                              startsByItself: model.leadLook != nil) { model.finishedTap($0) }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { model.tapRhythm = nil } } }
            }
            .environmentObject(app)
        }
        .onChange(of: model.showSummary) { _, shown in
            if !shown { showResultDetails = false }
            if shown, LaunchScreen.autoPlay == "touch-hint" { showResultDetails = true }
        }
    }

    /// Just play: the bars to play where the steps are otherwise.
    private var showsBarStrip: Bool { model.justPlaying && model.step == nil }

    /// A lesson's card covers the screen under the top bar.
    @ViewBuilder private var leadCard: some View {
        switch model.leadLook?.over {
        case .card(let item, let why)?: LeadCard(song: model.song, item: item, why: why, skipsLesson: model.leadLook?.skipsLesson, model: model).id(item.id)
        case .memory(let item, let why)?: LeadCard(song: model.song, item: item, why: why, skipsLesson: nil, model: model).id(item.id)
        default: EmptyView()
        }
    }

    private var header: some View {
        Group {
            if let look = model.leadLook {
                LeadHeader(look: look, short: compact, narrow: narrow, hear: { model.leadHear() }, yours: { model.leadYourTurnTapped() }).equatable()
                    // Nobody's turn at the end. The room stays, so that the music does not move.
                    .opacity(look.stage == .end ? 0 : 1).accessibilityHidden(look.stage == .end)
                    .padding(.horizontal, 12).padding(.vertical, compact ? 4 : 8)
            } else if (showsStepStrip || showsBarStrip) && model.isRunning {
                runningHeader
            } else {
                idleHeader.modifier(RememberSize(size: $headerSize, measuring: showsStepStrip || showsBarStrip))
            }
        }
        .background(Color.paper)
    }

    /// During a run the step strip (one view per step, over a hundred for a long piece, inside a ViewThatFits and a
    /// scroll view) is not in the tree: it cannot be used then anyway. A plain line names the step instead, at the
    /// strip's measured height, so the music does not move at Start.
    private var runningHeader: some View {
        HStack(spacing: 12) {
            Label(runningTitle, systemImage: model.byHeart != nil ? "brain.head.profile" : (model.step == nil ? "pianokeys" : "figure.walk"))
                .font(.subheadline.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(tight ? 0.6 : 1)
            if let mix = model.mix, model.step?.kind == .mix {
                Text(mix.isFinished ? "Mix complete" : "Run \(mix.position + 1) of \(mix.order.count)")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .fixedSize()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(height: headerSize.height > 0 ? headerSize.height : nil)
    }

    /// Under the message while playing, where there is no hint for the hands: what a tap on the music does.
    private var tapLine: String {
        if model.byHeart != nil { return model.fromMemory ? ByHeartSession.stuckLine : "Tap a bar you have played to go back to it." }
        return model.justPlaying ? "Tap any bar to play from there." : "Tap an earlier bar to go back to its start."
    }

    private var runningTitle: String {
        if let session = model.byHeart { return "By heart · \(session.title)" }
        if let line = (tight ? StepStripLabel.position(of: model.step?.id, in: model.song.steps) : StepStripLabel.line(of: model.step, in: model.song.steps)) { return line }
        return model.justPlaying ? "\(model.freePracticeTitle) · \(model.barsTitle)" : model.freePracticeTitle
    }

    private var idleHeader: some View {
        HStack(spacing: 12) {
            if let session = model.byHeart {
                ByHeartStrip(session: session, busy: model.isBusy, choose: { $0 < 0 ? model.byHeartGoToWhole() : model.byHeartGo(toPhrase: $0) },
                             hideAll: { model.hideAllMusic() }, showMusic: { model.showAllMusic($0) })
                    .equatable()
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            } else if showsBarStrip {
                BarStrip(title: model.barsTitle, bars: model.bars, busy: model.isBusy, wayBack: model.wayBackTitle,
                         canAsk: model.canShowLastRound, change: { model.chooseBars($0) }, goBack: { model.goBack() },
                         howItWent: { model.showLastRound() })
                    .equatable()
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            } else if showsStepStrip {
                // Equatable on plain values: during a run only a phase change (Start, the end) redraws it,
                // never a key press.
                StepStrip(steps: model.song.steps, songId: model.song.id, currentId: model.step?.id,
                          done: model.doneSteps, notNeeded: model.notNeededSteps,
                          canSwitch: stepStripSwitches && !model.isBusy, switchable: stepStripSwitches,
                          choose: chooseStep, justPlay: model.allowsJustPlay ? { model.justPlay() } : nil)
                    .equatable()
                    // At the largest text sizes the steps still fit one row above the music.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                if let mix = model.mix, model.step?.kind == .mix {
                    Text(mix.isFinished ? "Mix complete" : "Run \(mix.position + 1) of \(mix.order.count)")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize()
                }
            } else {
                plainHeader
            }
        }
        .padding(.horizontal, 16).padding(.vertical, compact ? 3 : 6)
    }

    /// A step chosen on the strip. Never during a run, a demonstration or the release tail. Choosing the step you
    /// are on does nothing (it would restart a mix in a new order), unless the controls were changed away from it:
    /// then its hand, mode and speed come back.
    private func chooseStep(_ step: LearningStep) {
        guard !model.isBusy else { return }
        if step.id == model.step?.id {
            if model.isFreePractice { model.restoreStepSettings() }
            return
        }
        model.apply(step: step)
    }

    /// Without the strip: the step's title, or Free practice, as before.
    @ViewBuilder private var plainHeader: some View {
            if let step = model.step {
                Label(step.title, systemImage: "figure.walk").font(.subheadline.weight(.semibold))
                if let mix = model.mix {
                    Text(mix.isFinished ? "Mix complete" : "Run \(mix.position + 1) of \(mix.order.count)")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
            } else {
                Label(model.freePracticeTitle, systemImage: "pianokeys").font(.subheadline.weight(.semibold))
            }
            Spacer()
    }

    private var passageText: String {
        let a = model.score.measures.indices.contains(model.firstMeasure) ? model.score.measures[model.firstMeasure].number : "1"
        let b = model.score.measures.indices.contains(model.lastMeasure) ? model.score.measures[model.lastMeasure].number : a
        return a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
    }

    /// The top bar's second line: the passage and the key it starts in, "Measures 5–7 · G major" (UX plan 8.1b). It
    /// changes only with the passage, so the top bar is still rebuilt only then.
    private var passageAndKey: String {
        guard model.score.measures.indices.contains(model.firstMeasure) else { return passageText }
        let first = model.score.measures[model.firstMeasure]
        return passageText + " · " + Theory.keyName(fifths: first.keyFifths, minor: first.minor)
    }

    private var feedbackLine: some View {
        // A band of fixed height: two lines of message (one on a short screen) and a line for the hand's cue, so a
        // longer or shorter message never changes the height of the music. What there is sits in its middle, so a
        // one-line message before a run is not left above an empty band (UX plan 6.1).
        let height = feedbackLineHeight * (compact ? 1 : 2) + 4
            + (handHints == .sentences && cueLines > 0 ? sentenceBandHeight : secondaryLineHeight)
        // Between a lesson's runs: what comes, and why. During one, the message and the hands as on every screen.
        let look = model.isRunning || model.phase == .observing ? nil : model.leadLook
        let line = look?.line ?? model.feedback, why = model.phase == .demo && !model.handCues.isEmpty ? "" : look?.why ?? ""
        return VStack(spacing: 4) {
            Text(line.isEmpty ? " " : look == nil ? line : line.barsTogether)
                .font(.title2.weight(.semibold))
                .lineLimit((compact ? 1 : 2) * (tight ? 2 : 1)).minimumScaleFactor(tight ? 0.5 : 0.7)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
            // The hand lines when the hand guide is on, one per hand, the left hand's first. Without them, and in a bar
            // hidden by heart, the reminder during a run that tapping goes back. With nothing left to play the line is
            // empty and its room stays, so nothing moves.
            if !why.isEmpty {
                Text(why.barsTogether)
                    .font(compact ? .body : .title3).foregroundStyle(Color.ink)
                    .lineLimit(compact ? 1 : 2).minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: secondaryLineHeight)
                    .frame(height: handHints == .sentences ? sentenceBandHeight : nil)
            } else if !model.handCues.isEmpty {
                HandCueRow(lines: model.handCues, disc: secondaryLineHeight, style: handHints,
                           wraps: sentenceWraps, compact: compact && !sentencesSideBySide,
                           sideBySide: sentencesSideBySide).equatable()
                    .frame(minHeight: secondaryLineHeight)
                    .frame(height: handHints == .sentences ? sentenceBandHeight : nil)
            } else if cueLines > 0, !model.fromMemory {
                Color.clear.frame(height: handHints == .sentences ? sentenceBandHeight : secondaryLineHeight)
            } else if model.phase == .playing || model.phase == .countIn {
                Text(tapLine)
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(minHeight: secondaryLineHeight)
                    // By heart it takes the hints' place in a hidden bar: as tall as they are, so the message stays put.
                    .frame(height: model.cueLines > 0 && handHints == .sentences ? sentenceBandHeight : nil)
            }
        }
        // Room for the pedal cue on the left, kept for the whole screen when the piece has pedal marks, so the message
        // never moves when a cue comes or goes.
        .padding(.leading, model.showsPedalCue ? PedalCueBadge.width + 8 : 0)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .overlay(alignment: .leading) {
            if model.showsPedalCue { PedalCueBadge(cue: model.pedalCue).equatable() }
        }
        .padding(.horizontal, 16).padding(.vertical, compact ? 4 : 8)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// The pedal cue in Wait for me: "Press", "Lift, press" or "Lift" at a chord change of a piece with pedal marks
/// (`PedalCue`), nothing between changes. A small view of its own with one input, so during a run it is rebuilt only
/// when the cue changes (speed budget); a fixed size, plain fill and no animation.
struct PedalCueBadge: View, Equatable {
    static let width: CGFloat = 104
    let cue: PedalCue?

    var body: some View {
        VStack(spacing: 0) {
            Text("PEDAL").font(.caption2.weight(.bold)).foregroundStyle(Color.readableSecondary)
            Text(cue?.words ?? " ")
                .font(.title3.weight(.bold))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(width: Self.width - 8)
        .padding(.vertical, 4)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.brand.opacity(0.6), lineWidth: 2))
        .opacity(cue == nil ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cue?.spoken ?? "")
        .accessibilityHidden(cue == nil)
    }
}

/// When the music cannot be drawn: a plain sentence and a way on, with the technical text behind Details.
/// While a score is being drawn (seconds for a long piece on an iPad), a quiet message instead of a blank page.
/// Drawing never happens during a run, so this never shows while playing.
struct NotationDrawingOverlay: View {
    @ObservedObject var controller: NotationController
    var body: some View {
        if controller.isDrawing && controller.errorMessage == nil {
            ZStack {
                Color(.systemBackground)
                VStack(spacing: 10) {
                    ProgressView().controlSize(.large)
                    Text("Drawing the music…").font(.headline).foregroundStyle(Color.readableSecondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct NotationErrorOverlay: View {
    @ObservedObject var controller: NotationController
    var retry: () -> Void = {}
    var back: () -> Void = {}
    var body: some View {
        if let error = controller.errorMessage {
            VStack(alignment: .leading, spacing: 12) {
                Label("This piece couldn't be shown.", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                HStack(spacing: 12) {
                    Button("Try again", action: retry).buttonStyle(.borderedProminent)
                    Button("Back to songs", action: back).buttonStyle(.bordered)
                }
                DisclosureGroup("Details") {
                    Text(error).font(.footnote).foregroundStyle(Color.readableSecondary).textSelection(.enabled)
                }
                .font(.subheadline)
            }
            .padding()
            .frame(maxWidth: 460)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.3)))
            .padding()
        }
    }
}

/// The practice screen's top bar: the song and, under it, the measures being practised, so the step row below runs
/// the full width and its last step no longer fades into "Measures 1–4" (UX plan 6.1); and the piano's connection.
private struct PracticeTopBar: View, Equatable {
    let title: String
    let passage: String
    /// A long name may take two smaller lines, within the bar's own height.
    let narrow: Bool
    /// Hints, Hands and Loop, where the window is wide enough for them up here (UX plan 8.1a); nil otherwise.
    let tools: PracticeTools?
    /// "Something's off": beside the pill before, during and after a run (docs/SOMETHING-OFF.md).
    let flag: SpotFlagButton

    var body: some View {
        Color.clear
            .toolbar {
                ToolbarItem(placement: .principal) {
                    names
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let tools { tools.equatable() }
                    flag.equatable()
                    ConnectionBadge()
                }
            }
    }

    /// In a narrow window a long name takes two small lines. The line under it stays one line, smaller where it has to be:
    /// the bar gives the two together no more height than a line each.
    private var names: some View {
        VStack(spacing: 0) {
            if narrow {
                ViewThatFits(in: .horizontal) {
                    Text(title).font(.headline).lineLimit(1)
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(title).font(.caption.weight(.semibold)).lineLimit(1)
                    Text(title).font(.caption.weight(.semibold)).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7).frame(height: 31)
                }
            } else {
                Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(passage).font(.caption).foregroundStyle(Color.readableSecondary).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

/// A small pill in the toolbar that says whether the piano is connected (UX plan 8.2): a coloured dot and the words on a
/// neutral fill, never an orange warning, since "not connected" is an ordinary state. Plain style, so the toolbar does
/// not tint its words. Tapping it opens the connection steps.
struct ConnectionBadge: View {
    @EnvironmentObject private var app: AppModel
    @State private var showConnection = false

    var body: some View {
        Button { showConnection = true } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(app.isPianoConnected ? Color.correct : Color.readableSecondary.opacity(0.55))
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(app.isPianoConnected ? "Piano connected" : "Not connected")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Color.paperDeep, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

    /// The touch lesson behind the hint, at most one button (docs/TOUCH-LESSONS.md). Only after a clean run, never in a lesson.
    private var offersTouch: Bool { model.report?.result == .pass && model.leadLook == nil && model.onExerciseFinished == nil }
    private var touchOffer: TouchLesson.Kind? { offersTouch ? TouchLesson.offered(after: model.cue, technique: model.technique) : nil }
    private var pedalOffer: Bool { offersTouch && TouchLesson.offered(after: model.pedalReport) != nil }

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
                                Text(model.suggestion?.message ?? "").foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .padding(.vertical, 6)
                        GradeFlagButton(songId: model.song.id, report: report)
                    }
                    if !report.result.isGraded {
                        Section {
                            Text(SummaryView.ungradedNote(report))
                                .font(.subheadline).foregroundStyle(Color.readableSecondary)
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
                            row(numbers.count == 1 ? "Bar to work on" : "Bars to work on", numbers.joined(separator: ", "))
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
                            if touchOffer == nil, pedalOffer { TouchOfferButton(kind: .pedal, song: model.song) }
                        } header: { Text("Pedal") } footer: {
                            Text("Lift the pedal as the new bass note sounds and press it straight down again, so each chord rings without the last one.")
                        }
                    } else if model.pedalUnused {
                        Section("Pedal") {
                            Text("This piece sounds best with the right pedal, changed on each new bass note. Connect a pedal to the piano and the app will check your changes.")
                                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                        }
                    }
                    if let t = model.technique, report.result != .inconclusive, t.timingSpreadMs != nil {
                        Section {
                            if let cue = model.cue {
                                Label(cue.message, systemImage: "music.note").font(.body.weight(.medium)).padding(.vertical, 4)
                                if let kind = touchOffer { TouchOfferButton(kind: kind, song: model.song) }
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
                                    hint: where_.isEmpty ? "The pedal counts as holding a note." : "Cut short in bar\(where_.count > 1 ? "s" : "") \(where_.joined(separator: ", ")). The pedal counts as holding a note.")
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
                                Text("Bar \(model.score.measures.indices.contains(o.measureIndex) ? model.score.measures[o.measureIndex].number : "?"): a note was \(o.reason) than the rest.")
                                    .font(.footnote).foregroundStyle(Color.readableSecondary)
                            }
                        } header: { Text("How it sounded") } footer: {
                            Text("These figures come from the keys you pressed. They describe the sound, not your hand position, and they depend on your piano's Key Touch setting.")
                        }
                    }
                }
            }
            .paperPage()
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
            HStack { Text(label); Spacer(); Text(value).foregroundStyle(Color.readableSecondary).monospacedDigit() }
            if let hint { Text(hint).font(.caption).foregroundStyle(Color.readableSecondary) }
        }
    }
    private func pedalText(_ detail: String) -> String {
        let parts = detail.split(separator: ":")
        guard parts.count == 2, let m = Int(parts[1]) else { return detail }
        let number = model.score.measures.indices.contains(m) ? model.score.measures[m].number : "\(m + 1)"
        return "Bar \(number): " + TechniqueMetrics.pedalAdvice(String(parts[0]))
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
        // Named colours (UX plan 8.2): the system green and orange were 2.2 : 1 on white.
        case .pass: return Color.correct
        case .fail: return Color.timing
        case .inconclusive, .interrupted: return Color.readableSecondary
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

/// A short fade to white over the bottom edge of the music (UX plan 7.7). Drawn by SwiftUI over the web view, never
/// inside the page; a plain gradient with no inputs, so it is built once and never changes during a run (no material,
/// no blur, no animation: speed budget). Touches pass through to the music.
struct MusicBottomFade: View, Equatable {
    static let height: CGFloat = 24

    var body: some View {
        LinearGradient(colors: [Color.white.opacity(0), Color.white], startPoint: .top, endPoint: .bottom)
            .frame(height: Self.height)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The result card after a run (docs/UX-PLAN.md 5.1). It covers the keyboard and the controls, never the music, so
/// the marks on the notes and the outlined measure stay readable. It exists only after a run has ended (`showSummary`),
/// never while one is going, and it is laid over space that is already there, so the music is never resized.
/// The headline once, in large type, with one line of advice and the bar to work on; one big button for what to do
/// next with Try again beside it; Hear my run and the bar to practise as smaller buttons; Details and "This grade
/// seems wrong" under More; × brings the keyboard and the controls back. The full details open in a sheet.
struct ResultPanel: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: PracticeViewModel
    let report: AttemptReport
    let showsSteps: Bool
    /// Leaves the practice screen (the last step is done, or the screen is a lesson exercise).
    let close: () -> Void
    let showDetails: () -> Void
    @State private var flagging = false
    @State private var flagNote = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The short moment after a run worth celebrating (UX plan 8.4): the tick's bounce and the gold marks' opacity.
    @State private var bounce = 0
    @State private var sparkle = 0.0

    init(model: PracticeViewModel, report: AttemptReport, showsSteps: Bool, close: @escaping () -> Void, showDetails: @escaping () -> Void) {
        self.model = model
        self.report = report
        self.showsSteps = showsSteps
        self.close = close
        self.showDetails = showDetails
    }

    private var headline: String { RunLabel(report).title }
    private var message: String { model.suggestion?.message ?? "" }
    /// The advice without the headline said again in front of it.
    private var line: String {
        if let summary = model.handsFreeResult?.summary { return summary }
        if let action = model.focusAction {
            switch action {
            case .retry: return "Try the same passage again, or choose Move on above."
            case .pitch: return "The same note caught you again. Practise it in its bar, then replay the passage."
            case .rhythm: return "Most notes were right. Tap the rhythm on any key before playing the notes again."
            case .slower, .isolate: return "Take one easier run, then return to the full assignment."
            case .restore: return "That was free practice. Return to the original passage for credit."
            case .faster: return "Two clean runs. Try a little faster or continue."
            case .lessHelp: return "Two clean runs. See how it feels without help."
            case .proceed: return "You passed this passage."
            }
        }
        return ResultCardText.line(headline: headline, message: message).barsTogether
    }
    private var isDisconnect: Bool { model.suggestion?.action == .checkConnection }
    /// A run worth a small celebration (UX plan 8.4): no mistakes, a hands-free goal reached, or a step or the song finished.
    private var celebrates: Bool {
        (report.result == .pass && report.isErrorFree) || model.handsFreeResult?.goalReached == true || model.wellDone != nil
    }
    private var songFinished: Bool { model.wellDone == StepCelebration.songFinished || model.wellDone == StepCelebration.songFinishedSome }
    /// The song's steps ring beside the headline, on a step of the song.
    private var showsRing: Bool { showsSteps && model.step != nil && !model.song.steps.isEmpty }

    private func measureName(_ index: Int) -> String {
        model.score.measures.indices.contains(index) ? model.score.measures[index].number : "\(index + 1)"
    }

    /// The measure the result names to work on, and the others after it (at most three, as in the details).
    private var troubleText: String? {
        guard !report.troubleMeasures.isEmpty else { return nil }
        let numbers = report.troubleMeasures.prefix(3).map(measureName)
        return numbers.count == 1
            ? "Bar to work on: \(numbers[0]), outlined on the music"
            : "Bars to work on: \(numbers.joined(separator: ", ")). The first is outlined on the music"
    }

    /// A second, plain "Try again" beside a different suggestion. Not for a mix: it steps on to its next phrase
    /// by itself, so "Try again" there would not mean the same phrase. Not after a disconnect, where "OK" already
    /// clears the run for another go.
    private var offersTryAgain: Bool {
        guard model.step?.kind != .mix, let action = model.suggestion?.action else { return false }
        return action != .repeatSame && action != .checkConnection
    }

    /// This run's recording, when the grade can be flagged (a graded run of this song).
    private var flaggableFile: String? {
        guard report.result.isGraded, let last = app.lastRecording, last.songId == model.song.id else { return nil }
        return last.file
    }

    var body: some View {
        // Laid over the feedback line, the keyboard and the controls, at their height: it never pushes the music up.
        // When it needs more room (large text, a narrow window, a long suggestion) it scrolls inside that region.
        // Centred in that region when it fits, so no empty band is left under it; otherwise it scrolls.
        ViewThatFits(in: .vertical) {
            card.padding(.horizontal, 12).padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView {
                card.padding(.horizontal, 12).padding(.vertical, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.paper)
        .alert("What seemed wrong?", isPresented: $flagging) {
            TextField("Optional, for example: I played the last chord", text: $flagNote)
            Button("Save with the recording") { app.flagLastGrade(note: flagNote) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The recording of this run is kept so the grading can be checked. Nothing is sent anywhere.")
        }
        .onAppear {
            // VoiceOver: say the result once the card is on screen (a sheet used to move the focus to it).
            var text = line.isEmpty ? "Result: \(headline)." : "Result: \(headline). \(line)"
            if let done = model.wellDone { text = "\(done). " + text }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [model] in
                // Not if the card was already closed (Try again pressed straight away): it would talk over the run.
                guard model.showSummary else { return }
                UIAccessibility.post(notification: .announcement, argument: text)
            }
            // After the run only (the card exists only then): the tick bounces once and three gold marks fade, under a
            // second in all. Nothing with Reduce Motion.
            if celebrates && !reduceMotion {
                bounce += 1
                sparkle = 1
                withAnimation(.easeOut(duration: 0.8).delay(0.4)) { sparkle = 0 }
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            titleRow
            ViewThatFits(in: .horizontal) {
                // Wide: what happened on the left, what to do on the right.
                wide { HStack(spacing: 8) { smallButtons } }
                // The same with the small buttons on two rows: with a long "Tap the rhythm" they are too wide for one.
                wide {
                    HStack(spacing: 8) { hearButtons }
                    HStack(spacing: 8) { otherButtons }
                }
                // Narrower: what happened, then the buttons.
                VStack(alignment: .leading, spacing: 12) {
                    details
                    ViewThatFits(in: .horizontal) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) { mainButtons }
                            HStack(spacing: 8) { smallButtons }
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) { mainButtons }
                            HStack(spacing: 8) { hearButtons }
                            HStack(spacing: 8) { otherButtons }
                        }
                        // One-third width: paired by length, so the card stays short enough for the screen.
                        VStack(alignment: .leading, spacing: 10) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 10) { mainButtons }
                                VStack(alignment: .leading, spacing: 10) { mainButtons }
                            }
                            tapButton
                            HStack(spacing: 8) { hearRunButton; practiseButton }
                            HStack(spacing: 8) { differenceButton; moreMenu }
                        }
                        VStack(alignment: .leading, spacing: 10) { mainButtons; smallButtons }
                    }
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Plain fill and a hairline, no shadow: it is drawn once, after the run.
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }

    private func wide(@ViewBuilder _ small: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 20) {
            // An ideal width of 300, so a long line wraps beside the buttons instead of pushing them under it
            // (the disconnect card had its OK on the left, unlike every other card: UX plan 7.8).
            details.frame(minWidth: 300, idealWidth: 300, maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 10) {
                HStack(spacing: 10) { mainButtons }
                small()
            }
            .fixedSize()
        }
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if songFinished {
                    // The whole song finished: its cover, ringed in gold (UX plan 8.4).
                    SongCover(song: model.song, size: 52)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.gold, lineWidth: 3).padding(-4))
                } else {
                    Image(systemName: SummaryView.icon(report))
                        .font(.system(size: 36))
                        .foregroundStyle(SummaryView.color(report))
                        .symbolEffect(.bounce, value: bounce)
                }
            }
            .overlay { if celebrates { ResultSparkles().opacity(sparkle) } }
            .accessibilityHidden(true)
            Text(headline)
                .font(.serifTitle(.title))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if showsRing {
                // The song's steps, with a gold ring round it when this run finished one.
                StepsRing(model.stepsFar, size: 46)
                    .overlay(Circle().stroke(Color.gold, lineWidth: 3).padding(-5).opacity(model.wellDone != nil ? 1 : 0))
                    .padding(.horizontal, 4)
            }
            // After a disconnect "OK" closes the card already; a second way to close it was one too many.
            if !isDisconnect {
                Button { model.showSummary = false } label: {
                    Image(systemName: "xmark")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Close the result")
                .accessibilityHint("Shows the keyboard and the controls again. The marks stay on the music until you start.")
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let praise = model.transitionPraise {
                Label(praise, systemImage: "checkmark.circle").font(.headline)
            }
            if let bar = model.offeredTransitionBar {
                Text("You came into bar \(measureName(bar)) late twice.")
                    .fixedSize(horizontal: false, vertical: true)
                Button { model.openTransitionLesson() } label: {
                    Label("Practise bars \(measureName(bar - 1))–\(measureName(bar))", systemImage: "arrow.right.to.line")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Hear the transition and practise it at a slower speed.")
            }
            if let praise = model.pitchPraise {
                Label(praise, systemImage: "checkmark.circle").font(.headline)
            }
            if !line.isEmpty {
                Text(line).font(.title3).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let slip = model.slipLine {
                Label(slip, systemImage: "xmark.circle")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let troubleText {
                Label(troubleText, systemImage: "scope")
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let file = flaggableFile, app.isFlagged(file) {
                Label("Grade noted, with this run's recording. It stays on this iPad.", systemImage: "flag.fill")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var prioritizePitch: Bool {
        model.offersPitchLesson && (model.pitchTarget?.repeated == true || report.result == .fail)
    }

    private func focusLabel(_ action: FocusCoach.Action) -> String {
        switch action {
        case .retry: return "Try again"
        case .pitch: return "Fix this note"
        case .rhythm: return "Tap the beat, then replay"
        case .slower(let speed): return "Practise at \(speed)%"
        case .isolate(let bar): return "Practise bar \(measureName(bar))"
        case .restore: return "Back to the focus passage"
        case .faster(let speed): return "Try \(speed)%"
        case .lessHelp: return "Check without help"
        case .proceed: return "Continue lesson"
        }
    }

    @ViewBuilder private var mainButtons: some View {
        if let action = model.focusAction, model.handsFreeResult?.goalReached != true {
            Button {
                if action == .proceed || action == .lessHelp { close() }
                else { model.takeFocusAction(action) }
            } label: {
                Text(focusLabel(action)).font(.title3.bold()).frame(minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!model.canStart && action != .proceed && action != .lessHelp && action != .restore)
            if action == .proceed || action == .lessHelp {
                Button("Once more") { model.tryAgain() }.frame(minHeight: 44)
            } else if case .faster = action {
                Button("Continue lesson") { close() }.frame(minHeight: 44)
            }
        } else if model.handsFreeResult?.goalReached == true {
            // A clean set has no wrong note, so Help me fix this is never hidden here. Inside a plan or Continue practice,
            // Done returns to it like the usual Done; elsewhere it closes the card and keeps the passage.
            Button { if model.onAttemptCompleted != nil { close() } else { model.showSummary = false } } label: {
                Text("Done")
                    .font(.title2.weight(.bold))
                    .frame(minWidth: 170, minHeight: 56)
            }
            .buttonStyle(.borderedProminent)
        } else if prioritizePitch {
            // The same sizes as the usual main buttons below.
            Button { model.openPitchLesson() } label: {
                Text("Help me fix this")
                    .font(.title2.weight(.bold))
                    .frame(minWidth: 170, minHeight: 56)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint("Hear the bar slowly and play it twice before returning to this passage.")
            Button { model.tryAgain() } label: {
                Label("Try again", systemImage: "arrow.counterclockwise")
                    .font(.title3.weight(.semibold))
                    .frame(minWidth: 140, minHeight: 56)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Clears the marks and starts the same passage again.")
        } else {
            standardButtons
        }
    }

    @ViewBuilder private var standardButtons: some View {
        Button {
            if model.suggestion?.action == .nextStep && (model.nextStep == nil || !showsSteps) { close() }
            else { model.applySuggestion() }
        } label: {
            Text(model.suggestionButtonTitle)
                .font(.title2.weight(.bold))
                .frame(minWidth: 170, minHeight: 56)
        }
        .buttonStyle(.borderedProminent)
        if offersTryAgain {
            Button { model.tryAgain() } label: {
                // "Once more" after a pass: "Try again" read as if the run had failed (UX plan 8.4).
                Label(report.result == .pass ? "Once more" : "Try again", systemImage: "arrow.counterclockwise")
                    .font(.title3.weight(.semibold))
                    .frame(minWidth: 140, minHeight: 56)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Clears the marks and starts the same passage again.")
        }
    }

    @ViewBuilder private var smallButtons: some View { hearButtons; otherButtons }

    @ViewBuilder private var hearButtons: some View { hearRunButton; differenceButton }
    @ViewBuilder private var otherButtons: some View { tapButton; practiseButton; moreMenu }

    @ViewBuilder private var hearRunButton: some View {
        if model.canHearRun {
            Button { model.playMyRun() } label: {
                Label("Hear my run", systemImage: "waveform").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Plays back the keys you just pressed, as you pressed them, with the music following. Press Stop to come back here.")
        }
    }

    @ViewBuilder private var differenceButton: some View {
        if model.canCompareRun {
            Button { model.openComparison() } label: {
                Label("Hear the difference", systemImage: "arrow.left.arrow.right").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Your playing and the written music, one after the other. Nothing is graded or saved.")
        }
    }

    @ViewBuilder private var tapButton: some View {
        if model.focusAction == nil, let tap = model.tapRhythmOffer {
            Button { model.openTapRhythm() } label: {
                Label(tap.first == tap.last ? "Tap the rhythm of bar \(measureName(tap.first))"
                                            : "Tap the rhythm of bars \(measureName(tap.first))–\(measureName(tap.last))",
                      systemImage: "metronome").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Tap the timing on any key with the clicks, before playing the notes again. Free practice: nothing is saved.")
        }
    }

    @ViewBuilder private var practiseButton: some View {
        if model.focusAction == nil && model.offersPitchLesson && !prioritizePitch {
            Button { model.openPitchLesson() } label: {
                Label("Help me fix this", systemImage: "wand.and.stars").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Hear the bar slowly and play it twice before returning to this passage. Nothing is saved.")
        } else if model.focusAction == nil, let bar = model.practiseBarMeasure {
            Button { model.practiseBar() } label: {
                Label("Practise bar \(measureName(bar))", systemImage: "scope").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Plays just this bar in Wait for me, starting now. Free practice: it does not finish the step.")
        }
    }

    private var moreMenu: some View {
        Menu {
            if model.focusAction == nil, prioritizePitch, model.suggestion?.action != .repeatSame {
                Button(model.suggestionButtonTitle) {
                    if model.suggestion?.action == .nextStep && (model.nextStep == nil || !showsSteps) { close() }
                    else { model.applySuggestion() }
                }
            }
            if model.offersPitchLesson && !prioritizePitch, let bar = model.practiseBarMeasure {
                Button("Practise bar " + measureName(bar)) { model.practiseBar() }
            }
            Button(action: showDetails) {
                Label("Details: notes, timing, pedal", systemImage: "list.bullet.rectangle")
            }
            if let file = flaggableFile, !app.isFlagged(file) {
                Button { flagNote = ""; flagging = true } label: {
                    Label("This grade seems wrong", systemImage: "flag")
                }
            }
        } label: {
            Label("More", systemImage: "ellipsis.circle").frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Details of the run, and a way to say the grade seems wrong.")
    }
}

/// Three small gold marks around the result's tick after a clean run, a reached goal or a finished step (UX plan 8.4).
/// They exist only in the result card, after the run; they fade within a second and are left out with Reduce Motion.
private struct ResultSparkles: View {
    var body: some View {
        ZStack {
            Image(systemName: "sparkle").font(.system(size: 15, weight: .bold)).offset(x: -27, y: -19)
            Image(systemName: "sparkle").font(.system(size: 12, weight: .bold)).offset(x: 25, y: -23)
            Image(systemName: "sparkle").font(.system(size: 10, weight: .bold)).offset(x: 28, y: 17)
        }
        .foregroundStyle(Color.gold)
        .allowsHitTesting(false)
    }
}

/// "Step done" with a tick, shown for under a second when the result panel appears after a run that finished a step
/// or the song. It exists only inside the result panel, so it never shows or animates during a run.
/// With Reduce Motion it appears and goes without animation. VoiceOver hears it with the result headline.
struct WellDoneFlash: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    init(text: String) { self.text = text }

    var body: some View {
        ZStack {
            if shown {
                Label(text, systemImage: "checkmark.circle.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Color(.systemBackground), in: Capsule())
                    .overlay(Capsule().stroke(Color.correct, lineWidth: 2))
                    .transition(reduceMotion ? AnyTransition.identity : AnyTransition.scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { shown = true }
            // Gone within a second, animation included.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(reduceMotion ? nil : .easeIn(duration: 0.15)) { shown = false }
            }
        }
    }
}

/// The song's steps along the top of the practice screen (docs/UX-PLAN.md step 2.2): Listen, the phrase steps,
/// together, in time, full speed. The current step has a marker and bold text, finished ones a tick.
/// Tapping a step switches to it only when no run is going; during a run the strip is inert.
/// In a narrow window it collapses to "Step 3 of 9: <title>" with a menu.
///
/// Speed: it takes plain values and is compared with `==` (`.equatable()`), so the key presses that redraw the
/// practice screen do not redraw it. It reads nothing that changes per note.
struct StepStrip: View, Equatable {
    let steps: [LearningStep]
    let songId: String
    let currentId: String?
    let done: Set<String>
    /// Without a tick, but a finished one asks for as much (`StepNeeds`).
    let notNeeded: Set<String>
    /// No run is going and the screen allows switching.
    let canSwitch: Bool
    /// The screen allows switching at all (not a plan or check screen).
    let switchable: Bool
    let choose: (LearningStep) -> Void
    /// Leaves the steps and just plays; nil where the screen does not allow it.
    let justPlay: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The full step list, opened from the button at the row's end (UX plan 7.1). A sheet, so its rows are built only
    /// while it is open; a Menu built every step with the row (PR #45).
    @State private var showsAll = false

    init(steps: [LearningStep], songId: String, currentId: String?, done: Set<String>, notNeeded: Set<String> = [], canSwitch: Bool, switchable: Bool,
         choose: @escaping (LearningStep) -> Void, justPlay: (() -> Void)? = nil) {
        self.steps = steps
        self.songId = songId
        self.currentId = currentId
        self.done = done
        self.notNeeded = notNeeded
        self.canSwitch = canSwitch
        self.switchable = switchable
        self.choose = choose
        self.justPlay = justPlay
    }

    /// The steps belong to the song, so the song id stands for them. The closure is the same action every time.
    static func == (a: StepStrip, b: StepStrip) -> Bool {
        a.songId == b.songId && a.currentId == b.currentId && a.done == b.done && a.notNeeded == b.notNeeded
            && a.canSwitch == b.canSwitch && a.switchable == b.switchable && (a.justPlay == nil) == (b.justPlay == nil)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row.frame(minWidth: 560, idealWidth: 560, maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                compact.frame(maxWidth: .infinity, alignment: .leading)
                justPlayButton
            }
        }
    }

    /// The way out of the steps for someone who only wants to play: these bars, or any others.
    @ViewBuilder private var justPlayButton: some View {
        if let justPlay {
            Button(action: justPlay) {
                Label("Just play", systemImage: "pianokeys")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(Color.paperDeep, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .fixedSize()
            .disabled(!canSwitch)
            .accessibilityHint(canSwitch ? "Leaves the step: choose any bars and play them with no result after each time." : "Press Stop first.")
        }
    }

    private var current: LearningStep? { steps.first { $0.id == currentId } }

    /// Widths of the fades at the row's ends. The leading one equals the header's side padding.
    static let leadingFade: CGFloat = 16
    /// Wide enough that the last step showing is clearly fading out, not cut off, before the "All steps" button.
    static let trailingFade: CGFloat = 56

    // MARK: Wide: a scrolling row of steps

    /// The scrolling row, then a fixed button at its end that opens the whole list (UX plan 7.1).
    private var row: some View {
        HStack(spacing: 6) {
            scrollingRow
            justPlayButton
            if switchable {
                Button { showsAll = true } label: {
                    HStack(spacing: 4) {
                        Text("All \(steps.count) steps").font(.subheadline.weight(.semibold)).lineLimit(1)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .fixedSize()
                .disabled(!canSwitch)
                .accessibilityHint(canSwitch ? "Opens the list of every step of this song." : "Steps can be changed when you stop.")
                .sheet(isPresented: $showsAll) {
                    StepListSheet(steps: steps, currentId: currentId, done: done, notNeeded: notNeeded) { step in
                        showsAll = false
                        choose(step)
                    }
                }
            }
        }
    }

    private var scrollingRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                // A plain stack: a lazy one measured the chips' height wrongly with large text and cut the names
                // top and bottom (audit B5). The strip is not in the screen during a run, so building every chip is cheap.
                HStack(spacing: 6) {
                    if current == nil {
                        Label("No step", systemImage: "pianokeys")
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44)
                    }
                    // The phrase being practised shows its steps as one line, its name said once in front (UX plan
                    // 8.1c); every other phrase is one chip (audit C6).
                    ForEach(Array(StepGroup.make(steps).enumerated()), id: \.offset) { _, group in
                        if group.steps.count == 1 {
                            chip(group.steps[0], index: steps.firstIndex(where: { $0.id == group.steps[0].id }) ?? 0,
                                 named: true).id(group.steps[0].id)
                        } else if group.steps.contains(where: { $0.id == currentId }) {
                            HStack(spacing: 0) {
                                if let heading = StepStripLabel(group.steps[0]).heading {
                                    Text(heading)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.readableSecondary)
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .accessibilityHidden(true)
                                }
                                ForEach(Array(group.steps.enumerated()), id: \.element.id) { position, step in
                                    if position > 0 { connector }
                                    chip(step, index: steps.firstIndex(where: { $0.id == step.id }) ?? 0, named: false).id(step.id)
                                }
                            }
                        } else {
                            groupChip(group)
                        }
                    }
                }
                .padding(.vertical, 2)
                // Room for the fades below, so the first and last steps show in full at either end of the row.
                .padding(.leading, Self.leadingFade)
                .padding(.trailing, Self.trailingFade)
            }
            // A horizontal scroll view takes every bit of height it is offered: hold it to the chips' own height,
            // or the strip swallows the music (cloud screenshots of bb506bb).
            .fixedSize(horizontal: false, vertical: true)
            // The row fades out at its edges instead of cutting a step's name in half (UX plan 5.5); the measures
            // being practised are under the title, not at the row's end (6.1). Only while no run is going: the strip
            // is not on screen during one.
            .mask(HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: Self.leadingFade)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: Self.trailingFade)
            })
            // Out to the screen's edge, so the first step is where it was and the fade starts at the edge.
            .padding(.leading, -Self.leadingFade)
            .onAppear { if let currentId { proxy.scrollTo(currentId, anchor: .center) } }
            .onChange(of: currentId) { _, id in if let id { proxy.scrollTo(id, anchor: .center) } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Steps of this song")
    }

    /// One step on one line (UX plan 8.1c): a tick once done, a play mark on the step you are on, an empty ring
    /// otherwise; the step you are on is a blue pill. `named`: a step outside a phrase's line says its phrase too.
    private func chipFace(_ step: LearningStep, isCurrent: Bool, isDone: Bool, named: Bool) -> some View {
        let label = StepStripLabel(step)
        let title = named ? (label.heading.map { "\($0): \(label.title)" } ?? label.title) : label.title
        return HStack(spacing: 7) {
            Image(systemName: isDone ? "checkmark.circle.fill" : (isCurrent ? "play.circle.fill" : "circle"))
                .font(.body)
                .foregroundStyle(isCurrent ? Color.white : (isDone ? Color.correct : Color.readableSecondary.opacity(0.6)))
                .accessibilityHidden(true)
            Text(title)
                .font(isCurrent ? .callout.weight(.bold) : .callout)
                .lineLimit(1)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .frame(minHeight: 44)
        .background(isCurrent ? Color.brand : Color.clear, in: Capsule())
        .foregroundStyle(isCurrent ? Color.white : Color.ink)
        .contentShape(Capsule())
    }

    /// The short line between two steps of the phrase being practised.
    private var connector: some View {
        Rectangle()
            .fill(Color.readableSecondary.opacity(0.35))
            .frame(width: 14, height: 2)
            .accessibilityHidden(true)
    }

    /// A folded phrase: its name and how many of its steps are done. A tap opens its first step not yet done.
    @ViewBuilder private func groupChip(_ group: StepGroup) -> some View {
        let allDone = group.steps.allSatisfy { done.contains($0.id) }
        let face = HStack(spacing: 6) {
            Text(group.summary(done: done, notNeeded: notNeeded)).font(.callout).lineLimit(1)
            if allDone { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct).accessibilityHidden(true) }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        // A folded phrase: a quiet pill on the paper (UX plan 8.1c).
        .background(Color.paperDeep, in: Capsule())
        .foregroundStyle(Color.ink)
        if switchable, let entry = group.entry(done: done.union(notNeeded)) {
            Button { choose(entry) } label: { face }
                .buttonStyle(.plain)
                .disabled(!canSwitch)
                .accessibilityLabel(group.summary(done: done, notNeeded: notNeeded))
                .accessibilityHint(canSwitch ? "Opens this phrase's first step not yet done." : "Steps can be changed when you stop.")
        } else {
            face.accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func chip(_ step: LearningStep, index: Int, named: Bool) -> some View {
        let isCurrent = step.id == currentId
        let isDone = done.contains(step.id)
        let spoken = "Step \(index + 1) of \(steps.count), \(step.title)" + (isDone ? ", done" : notNeeded.contains(step.id) ? ", not needed any more" : "") + (isCurrent ? ", the step you are on" : "")
        if switchable {
            Button { choose(step) } label: { chipFace(step, isCurrent: isCurrent, isDone: isDone, named: named) }
                .buttonStyle(.plain)
                // During a run the other steps are dimmed and inert; the current one stays readable.
                .disabled(!canSwitch && !isCurrent)
                .allowsHitTesting(canSwitch)
                .accessibilityLabel(spoken)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
                .accessibilityHint(canSwitch ? "Switches to this step." : "Steps can be changed when you stop.")
        } else {
            chipFace(step, isCurrent: isCurrent, isDone: isDone, named: named)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
        }
    }

    // MARK: Narrow: one line and a menu

    private var compactTitle: String {
        StepStripLabel.line(of: current, in: steps) ?? "No step"
    }

    /// With large text the step's name does not fit beside "Just play": then its number alone, "Step 4 of 29", in at most
    /// the same two lines. Its name is in the list the menu opens, and is read out.
    @ViewBuilder private var compactText: some View {
        if dynamicTypeSize.isTurnedUp {
            ViewThatFits(in: .horizontal) {
                Text(compactTitle).lineLimit(1)
                Text(StepStripLabel.position(of: currentId, in: steps) ?? "No step")
                    .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.leading)
            }
            .font(.subheadline.weight(.bold))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(compactTitle)
        } else {
            Text(compactTitle).font(.subheadline.weight(.bold)).lineLimit(2).multilineTextAlignment(.leading)
        }
    }

    @ViewBuilder private var compact: some View {
        if switchable && canSwitch {
            Menu {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    Button { choose(step) } label: {
                        Label("\(index + 1). \(step.title)",
                              systemImage: step.id == currentId ? "arrowtriangle.right.fill" : (done.contains(step.id) ? "checkmark.circle.fill" : "circle"))
                    }
                }
            } label: {
                compactFace(showsChevron: true)
            }
            .accessibilityHint("Opens the list of steps.")
        } else {
            // The same size as the menu (its chevron kept, hidden), so the bar does not rewrap at Start.
            compactFace(showsChevron: switchable ? false : nil)
        }
    }

    /// `showsChevron` nil: a screen that never switches steps, so no room is kept for the chevron.
    private func compactFace(showsChevron: Bool?) -> some View {
        HStack(spacing: 6) {
            compactText
            if let showsChevron {
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
                    .opacity(showsChevron ? 1 : 0)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .foregroundStyle(.primary)
    }
}

/// How many bars to play, one tap each, and the whole piece. In the bars strip and in the Loop panel.
struct BarLengthChoice: View {
    let bars: BarChoice
    let change: ((inout BarChoice) -> Void) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(bars.lengths, id: \.self) { n in
                // The unit is said once, on the first: "1 bar", 2, 4, 8.
                chip(n == 1 ? "1 bar" : "\(n)", spoken: n == 1 ? "1 bar" : "\(n) bars",
                     chosen: !bars.isWholePiece && bars.length == .bars(n)) { change { $0.choose(bars: n) } }
            }
            chip("Whole piece", spoken: "Whole piece", chosen: bars.isWholePiece) { change { $0.chooseWholePiece() } }
        }
        .padding(2)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 11))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("How many bars to play")
    }

    private func chip(_ label: String, spoken: String, chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(chosen ? .bold : .semibold))
                .lineLimit(1)
                .padding(.horizontal, 11)
                .frame(minWidth: 44, minHeight: 44)
                .foregroundStyle(chosen ? Color.white : Color.ink)
                .background(chosen ? Color.brand : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Just play: the bars to play along the top of the practice screen, where the steps are otherwise (docs/UX-PLAN.md,
/// "Just play"). The bars, one set back or on, how many, the last time's result on request, and the way back.
///
/// Speed: plain values compared with `==`, and not in the tree during a run (a plain line takes its place).
struct BarStrip: View, Equatable {
    let title: String
    let bars: BarChoice
    /// Listening: nothing can be chosen until it stops.
    let busy: Bool
    /// "Back to the step", or to the bars left by "Practise bar N".
    let wayBack: String?
    /// The bars were played through at least once, so "How it went" has something to show.
    let canAsk: Bool
    let change: ((inout BarChoice) -> Void) -> Void
    let goBack: () -> Void
    let howItWent: () -> Void

    static func == (a: BarStrip, b: BarStrip) -> Bool {
        a.title == b.title && a.bars == b.bars && a.busy == b.busy && a.wayBack == b.wayBack && a.canAsk == b.canAsk
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(menu: false, words: true)
            row(menu: false, words: false)
            row(menu: true, words: true)
            row(menu: true, words: false)
        }
        // As tall as the step strip, so going from one to the other does not move the music.
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .disabled(busy)
    }

    /// `menu`: a narrow window, where the number of bars sits behind the bars' name. `words`: the way back said in full.
    private func row(menu: Bool, words: Bool) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                mover("chevron.left", "The bars before", enabled: bars.canMoveBack) { change { $0.moveBack() } }
                if menu { lengthMenu } else { name.frame(minWidth: 96) }
                mover("chevron.right", "The next bars", enabled: bars.canMoveOn) { change { $0.moveOn() } }
            }
            if !menu { BarLengthChoice(bars: bars, change: change) }
            Spacer(minLength: 0)
            if canAsk { askButton }
            if let wayBack { backButton(wayBack, words: words) }
        }
    }

    private var name: some View {
        Text(title).font(.headline).monospacedDigit().lineLimit(1).fixedSize()
            .accessibilityLabel("Playing: \(title)")
    }

    private func mover(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.headline).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private var lengthMenu: some View {
        Menu {
            ForEach(bars.lengths, id: \.self) { n in
                Button { change { $0.choose(bars: n) } } label: {
                    if !bars.isWholePiece && bars.length == .bars(n) { Label(n == 1 ? "1 bar" : "\(n) bars", systemImage: "checkmark") }
                    else { Text(n == 1 ? "1 bar" : "\(n) bars") }
                }
            }
            Button { change { $0.chooseWholePiece() } } label: {
                if bars.isWholePiece { Label("Whole piece", systemImage: "checkmark") } else { Text("Whole piece") }
            }
        } label: {
            HStack(spacing: 5) {
                name
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .foregroundStyle(Color.ink)
        }
        .accessibilityHint("Chooses how many bars to play.")
    }

    private var askButton: some View {
        Button(action: howItWent) {
            Text("How it went").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize().frame(minHeight: 32)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Shows the result of the last time through.")
    }

    private func backButton(_ title: String, words: Bool) -> some View {
        Button(action: goBack) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.uturn.backward")
                if words { Text(title).lineLimit(1).fixedSize() }
            }
            .font(.subheadline.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(title)
    }
}

/// A large segmented choice (hand, mode) that can be read and tapped from the piano bench.
/// The chosen option is filled and bold, not only coloured; VoiceOver hears it as selected.
struct LargeChoice<Value: Hashable>: View {
    struct Option {
        let value: Value
        let label: String
        init(_ value: Value, _ label: String) { self.value = value; self.label = label }
    }

    let title: String
    /// A short screen: 44 points high instead of 50.
    let short: Bool
    @Binding var selection: Value
    let options: [Option]
    @Environment(\.isEnabled) private var isEnabled

    init(title: String, short: Bool = false, selection: Binding<Value>, options: [Option]) {
        self.title = title
        self.short = short
        self._selection = selection
        self.options = options
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.label)
                        .font(.headline.weight(chosen ? .bold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 14)
                        .frame(minWidth: 64, minHeight: short ? 44 : 50)
                        .foregroundStyle(chosen ? Color.white : Color.primary)
                        .background(chosen ? Color.brand : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title): \(option.label)")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        .fixedSize()
        // Laid out at its full size (fixedSize), so past this text size it would overflow a narrow window.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Speed with large minus and plus buttons. VoiceOver can swipe up and down to change it.
struct LargeSpeedControl: View {
    @Binding var percent: Int
    let range: ClosedRange<Int>
    let step: Int
    /// A short screen: the minus and plus buttons 44 points high instead of 50.
    let short: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(percent: Binding<Int>, range: ClosedRange<Int>, step: Int, short: Bool = false) {
        self._percent = percent
        self.range = range
        self.step = step
        self.short = short
    }

    private func change(_ delta: Int) {
        percent = min(max(percent + delta, range.lowerBound), range.upperBound)
    }

    var body: some View {
        HStack(spacing: 8) {
            Button { change(-step) } label: {
                Image(systemName: "minus").font(.title3.weight(.bold)).frame(width: 50, height: short ? 44 : 50)
            }
            .disabled(percent <= range.lowerBound)
            Text("Speed \(percent)%")
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minWidth: 112)
            Button { change(step) } label: {
                Image(systemName: "plus").font(.title3.weight(.bold)).frame(width: 50, height: short ? 44 : 50)
            }
            .disabled(percent >= range.upperBound)
        }
        .buttonStyle(.bordered)
        .fixedSize()
        // Laid out at its full size (fixedSize), so past this text size it would overflow a narrow window.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speed")
        .accessibilityValue("\(percent) percent")
        .accessibilityAdjustableAction { direction in
            // The buttons are disabled during a run or Listen; VoiceOver's swipe must not get round that.
            guard isEnabled else { return }
            if direction == .increment { change(step) } else if direction == .decrement { change(-step) }
        }
    }
}

/// The controls under the keyboard: Listen, Start, hand, mode, speed, help and loop.
///
/// Speed: it is compared with `==` on the few values it shows (`.equatable()`). They change only at Start, at the end
/// of a run, or when a control is used, so the key presses that redraw the practice screen skip it. The model is used
/// for actions and bindings only; this view does not observe it.
struct ControlsBar: View, Equatable {
    let model: PracticeViewModel
    let app: AppModel
    let phase: PracticeViewModel.Phase
    let isRunning: Bool
    let handsFreeGoal: Int?
    let hand: HandSelection
    let mode: PracticeMode
    let tempoPercent: Int
    let firstMeasure: Int
    let lastMeasure: Int
    let isFreePractice: Bool
    let preset: PracticePreset
    let helpLevel: HelpLevel
    /// A piano is there to grade against. Without one, Start becomes Connect piano.
    let canStart: Bool
    /// The music is still being drawn: Start waits for it (audit finding 4).
    let drawing: Bool
    let handGuide: HandGuideLevel
    /// A step that hides the hand guide (a check without help): the Hands button is left out.
    let handGuideHidden: Bool
    /// Chord names printed above the music (the Hints menu's switch).
    let chordNames: Bool
    /// A short screen (an iPad held sideways): the same controls, a little less tall, so the music has more room
    /// (UX plan 6.5). Every button is still at least 44 points high.
    let short: Bool
    /// Hints, Hands and Loop at the end of the controls; false where they sit in the top bar instead (UX plan 8.1a).
    let showsTools: Bool
    /// Learn it by heart: what its two buttons beside Stop show. Nil on every other screen.
    let byHeart: ByHeartHelp.Shown?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showConnection = false
    @State private var showChoices = false

    init(model: PracticeViewModel, app: AppModel, short: Bool = false, showsTools: Bool = true) {
        self.model = model
        self.app = app
        self.short = short
        self.showsTools = showsTools
        phase = model.phase
        isRunning = model.isRunning
        handsFreeGoal = model.handsFree?.goal
        hand = model.hand
        mode = model.mode
        tempoPercent = model.tempoPercent
        firstMeasure = model.firstMeasure
        lastMeasure = model.lastMeasure
        // Shown only before and after a run, so not worked out on every key press during one.
        isFreePractice = model.isRunning ? false : model.isFreePractice
        preset = model.preset
        helpLevel = model.helpSettings.helpLevel
        canStart = model.canStart
        drawing = model.drawingMusic
        handGuide = model.handGuideLevel
        handGuideHidden = model.hideHandGuide || model.unassisted
        chordNames = model.helpSettings.showChordNames
        byHeart = model.byHeart.map { .init(barIsHidden: model.hiddenBarNow != nil, musicShown: $0.musicShown) }
    }

    static func == (a: ControlsBar, b: ControlsBar) -> Bool {
        a.model === b.model && a.phase == b.phase && a.isRunning == b.isRunning && a.hand == b.hand && a.mode == b.mode && a.tempoPercent == b.tempoPercent
            && a.firstMeasure == b.firstMeasure && a.lastMeasure == b.lastMeasure && a.isFreePractice == b.isFreePractice
            && a.preset == b.preset && a.helpLevel == b.helpLevel && a.canStart == b.canStart && a.drawing == b.drawing
            && a.handGuide == b.handGuide && a.handGuideHidden == b.handGuideHidden && a.chordNames == b.chordNames
            && a.short == b.short && a.handsFreeGoal == b.handsFreeGoal && a.showsTools == b.showsTools && a.byHeart == b.byHeart
    }

    private var isBusy: Bool { phase.isBusy }

    /// The size of the idle layout, measured only while no run is going, so the run's row can keep exactly that size.
    @State private var idleSize: CGSize = .zero

    var body: some View {
        Group {
            if isRunning {
                runningRow
            } else {
                idleLayout.modifier(RememberSize(size: $idleSize, measuring: true))
            }
        }
        .background(Color.paper)
    }

    /// Before and after a run: every control, in whichever layout fits the width.
    private var idleLayout: some View {
        VStack(alignment: .leading, spacing: short ? 6 : 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    playButtons; Divider().frame(height: 36)
                    handPicker; modePicker; tempoStepper
                    Spacer(minLength: 0); tools
                }
                VStack(spacing: short ? 6 : 10) {
                    HStack(spacing: 14) { playButtons; Spacer(minLength: 0); tools }
                    HStack(spacing: 14) { handPicker; modePicker; tempoStepper; Spacer(minLength: 0) }
                }
                // Hand and mode on one row, speed on the next.
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) { playButtons; Spacer(minLength: 0); tools }
                    HStack(spacing: 14) { handPicker; modePicker }
                    tempoStepper
                }
                // Split View, other narrow widths and large text: hand, mode and speed sit behind one button that
                // shows the current choice and opens the same three large controls (UX plan 5.5). Three rows, not six,
                // so the music keeps its room. One tap more, in these layouts only.
                VStack(alignment: .leading, spacing: 10) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) { playButtons }
                        VStack(alignment: .leading, spacing: 10) { playButtons }
                    }
                    choicesButton
                    if showsTools { PracticeTools(model: model, app: app, inTopBar: false, alone: true).equatable() }
                }
            }
            // Its own line, so the long sentence never pushes the controls into a narrower layout.
            if isFreePractice { freePracticeNote }
        }
        .padding(.horizontal, 16).padding(.vertical, short ? 6 : 10)
        // The full width, so the background is one band under the keyboard whichever layout fits.
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// During a run: Stop and the one-line summary only (UX plan 5.5). Listen keeps its place, unseen, so Stop is
    /// exactly where Start was; the greyed-out Hints, Hands and Loop buttons are gone. A plain stack with no
    /// ViewThatFits, so a layout pass during the run touches only these few views. It keeps the idle layout's measured
    /// size, so Start never changes the height of the music.
    private var runningRow: some View {
        Group {
            if idleSize.width >= 900 && idleSize.height < 110 {
                // The idle controls were one row: so is this.
                HStack(spacing: 14) {
                    playButtons; Divider().frame(height: 36)
                    if let byHeart { ByHeartHelp(state: byHeart, model: model); Spacer(minLength: 0); playingSummary.lineLimit(1).minimumScaleFactor(0.8) }
                    else { playingSummary; Spacer(minLength: 0) }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) { playButtons }
                    if let byHeart { ByHeartHelp(state: byHeart, model: model) } else { playingSummary }
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, short ? 6 : 10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: idleSize.height > 0 ? idleSize.height : nil, alignment: .top)
    }

    @ViewBuilder private var playButtons: some View {
        Button { isBusy ? model.stop() : model.playDemo() } label: {
            Label(phase == .demo ? "Stop" : "Listen", systemImage: phase == .demo ? "stop.fill" : "ear")
                .frame(minWidth: 96, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(isRunning || phase == .observing)
        // During a run it cannot be used: unseen, but keeping its place so Stop is where Start was.
        .opacity(isRunning ? 0 : 1)
        .allowsHitTesting(!isRunning)
        .accessibilityHidden(isRunning)

        if !isRunning && !canStart {
            // No piano: a run could only be graded as all mistakes, so the big button goes to the connection steps.
            Button { showConnection = true } label: {
                Label("Connect piano", systemImage: "cable.connector")
                    .font(.title3.weight(.bold)).frame(minWidth: 130, minHeight: short ? 44 : 50)
            }
            .buttonStyle(.borderedProminent)
            // The app's blue like Start (UX plan 8.2): white on orange was 2.2 : 1.
            .tint(Color.brand)
            .accessibilityHint("No piano is connected. Opens the connection steps. Listen works without one.")
            .sheet(isPresented: $showConnection) { NavigationStack { ConnectionView() } }
        } else {
            Button { isRunning ? model.stopPressed() : model.start() } label: {
                Label(isRunning ? "Stop" : "Start", systemImage: isRunning ? "stop.fill" : "play.fill")
                    .font(.title3.weight(.bold)).frame(minWidth: 130, minHeight: short ? 44 : 50)
            }
            .buttonStyle(.borderedProminent)
            // Between automatic takes and rounds, Stop also ends the release tail. Start waits until the music is drawn; Stop never.
            .disabled(phase == .demo || (phase == .observing && !isRunning) || (drawing && !isRunning))
            .accessibilityHint(drawing && !isRunning ? "The music is still being drawn." : "")
        }
    }

    private var handText: String { PracticeChoiceWords.hand(hand) }
    private var modeText: String { PracticeChoiceWords.mode(mode) }

    @ViewBuilder private var playingSummary: some View {
        if let goal = handsFreeGoal {
            Label("\(handText) · \(tempoPercent)% → \(goal)%", systemImage: "repeat")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityLabel("Hands-free practice. \(handText), speed \(tempoPercent) percent, goal \(goal) percent.")
        } else {
            ordinarySummary
        }
    }

    private var ordinarySummary: some View {
        Text("\(handText) · \(modeText) · Speed \(tempoPercent)%")
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44, alignment: .leading)
            .accessibilityLabel("While you play: \(handText), \(modeText), speed \(tempoPercent) percent. Hand, mode and speed come back when you stop.")
    }

    // Hand, mode and speed: large enough to read and tap from the piano bench (UX plan 2.3). Hidden during a run.

    private var handPicker: some View {
        LargeChoice(title: "Hand", short: short, selection: Binding(get: { model.hand }, set: { model.hand = $0 }), options: [
            LargeChoice<HandSelection>.Option(.left, "Left"), LargeChoice<HandSelection>.Option(.both, "Both"),
            LargeChoice<HandSelection>.Option(.right, "Right"),
        ])
        .disabled(isBusy)
    }

    private var modePicker: some View {
        LargeChoice(title: "Mode", short: short, selection: Binding(get: { model.mode }, set: { model.mode = $0 }), options: [
            LargeChoice<PracticeMode>.Option(.wait, "Wait for me"), LargeChoice<PracticeMode>.Option(.rhythm, "In time"),
        ])
        .disabled(isBusy)
    }

    private var tempoStepper: some View {
        LargeSpeedControl(percent: Binding(get: { model.tempoPercent }, set: { model.tempoPercent = $0 }), range: 40...120, step: 5,
                          short: short)
            .disabled(isBusy)
    }

    /// Narrow windows and large text: one button showing the current hand, mode and speed, opening the same three
    /// large controls (UX plan 5.5). Idle only: during a run the summary line shows these instead.
    private var choicesButton: some View {
        Button { showChoices = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3").accessibilityHidden(true)
                choicesText.font(.headline)
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .frame(minHeight: 50)
        }
        .buttonStyle(.bordered)
        .disabled(isBusy)
        .accessibilityLabel("Hand, mode and speed: \(handText), \(modeText), speed \(tempoPercent) percent")
        .accessibilityHint("Opens the hand, mode and speed choices.")
        .popover(isPresented: $showChoices) { choicesPanel }
        .onAppear {
            // Cloud screenshots only: open the panel once the screen has settled.
            if LaunchScreen.openChoices { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showChoices = true } }
        }
    }

    /// With large text in a narrow window the row has the height of one line: then the same three choices in fewer words,
    /// "Both · Wait · 100%". The button is read out in full.
    @ViewBuilder private var choicesText: some View {
        let full = PracticeChoiceWords.full(hand: hand, mode: mode, tempoPercent: tempoPercent)
        if dynamicTypeSize.isTurnedUp {
            ViewThatFits(in: .horizontal) {
                Text(full).lineLimit(1)
                Text(PracticeChoiceWords.short(hand: hand, mode: mode, tempoPercent: tempoPercent))
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
        } else {
            Text(full).lineLimit(2).multilineTextAlignment(.leading)
        }
    }

    private var choicesPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hand").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            handPicker
            Text("Mode").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            modePicker
            Text("Speed").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            tempoStepper
            Button { showChoices = false } label: {
                Text("Done").font(.headline).frame(minWidth: 96, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
    }

    private var freePracticeNote: some View {
        // Review R1: the controls no longer match the step, so runs count as practice but do not complete it.
        Label {
            Text("Free practice: this is no longer the step you opened, so it will not be ticked off")
        } icon: {
            Image(systemName: "slider.horizontal.3").foregroundStyle(Color.timing)
        }
        .font(.footnote)
        .foregroundStyle(.primary)
        .accessibilityLabel("Free practice. The settings differ from the step, so this run will not complete it.")
    }

    /// Hints, Hands and Loop at the end of the controls, where the top bar has no room for them (UX plan 8.1a).
    @ViewBuilder private var tools: some View {
        if showsTools { PracticeTools(model: model, app: app, inTopBar: false).equatable() }
    }
}

/// Hints, Hands and Loop (UX plan 8.1a): changed between runs, never while playing. Where the window is wide enough (an
/// iPad held sideways) they sit in the top bar beside the connection pill, so the controls under the keyboard fit one
/// row and the music gets that row; otherwise at the end of the controls, as before. Equatable on the few values it
/// shows, so a key press never redraws it; the model is used for actions and bindings only, never observed.
struct PracticeTools: View, Equatable {
    let model: PracticeViewModel
    let app: AppModel
    /// In the top bar: short labels in the toolbar's own style, and nothing at all during a run.
    let inTopBar: Bool
    /// On a row of its own (narrow windows, large text): with large text the names get shorter when they do not fit.
    let alone: Bool
    /// A lesson chooses the bars itself: no Loop.
    let loops: Bool
    /// Always these words, where the row around them has tried what fits. Nil: chosen here.
    let words: Words?
    let isRunning: Bool
    let isBusy: Bool
    let preset: PracticePreset
    let helpLevel: HelpLevel
    let handGuide: HandGuideLevel
    let handGuideHidden: Bool
    let chordNames: Bool
    let firstMeasure: Int
    let lastMeasure: Int
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showLoop = false
    /// The loop editor's measured contents, so its popover is as tall as they are (only while it is open).
    @State private var loopEditorSize: CGSize = .zero

    init(model: PracticeViewModel, app: AppModel, inTopBar: Bool, alone: Bool = false, loops: Bool = true, words: Words? = nil) {
        self.loops = loops
        self.words = words
        self.model = model
        self.app = app
        self.inTopBar = inTopBar
        self.alone = alone
        isRunning = model.isRunning
        isBusy = model.phase.isBusy
        preset = model.preset
        helpLevel = model.helpSettings.helpLevel
        handGuide = model.handGuideLevel
        handGuideHidden = model.hideHandGuide || model.unassisted
        chordNames = model.helpSettings.showChordNames
        firstMeasure = model.firstMeasure
        lastMeasure = model.lastMeasure
    }

    static func == (a: PracticeTools, b: PracticeTools) -> Bool {
        a.model === b.model && a.inTopBar == b.inTopBar && a.alone == b.alone && a.loops == b.loops && a.words == b.words && a.isRunning == b.isRunning && a.isBusy == b.isBusy
            && a.preset == b.preset && a.helpLevel == b.helpLevel && a.handGuide == b.handGuide && a.handGuideHidden == b.handGuideHidden
            && a.chordNames == b.chordNames && a.firstMeasure == b.firstMeasure && a.lastMeasure == b.lastMeasure
    }

    var body: some View {
        if inTopBar && isRunning {
            // Nothing beside the music while playing; the toolbar's height does not change, so the music does not move.
            EmptyView()
        } else if let words {
            row(words)
        } else if alone && dynamicTypeSize.isTurnedUp {
            // One row, never two, so the music keeps its room: the names with their settings, or the names alone.
            ViewThatFits(in: .horizontal) {
                row(.full)
                row(.names)
                row(.namesOnly)
            }
        } else {
            row(inTopBar ? .names : .full)
        }
    }

    /// What the buttons say: "Hints: Some" beside its picture, "Hints" beside it, or "Hints" by itself, a little smaller if
    /// it must be; the picture alone only where nothing else fits (VoiceOver still says the name).
    enum Words { case full, names, namesOnly, picture }

    private func row(_ words: Words) -> some View {
        HStack(spacing: inTopBar ? 2 : 10) {
            if !handGuideHidden {
                hintsMenu(words)
                if preset == .custom { handsMenu(words) }
            }
            if loops { loopButton(words) }
        }
    }

    @ViewBuilder private func face(_ title: String, _ image: String, _ words: Words) -> some View {
        if words == .picture {
            Image(systemName: image).frame(minHeight: 44)
        } else if words == .namesOnly {
            Text(title).lineLimit(1).minimumScaleFactor(0.5).frame(minHeight: 44)
        } else {
            Label(title, systemImage: image).labelStyle(.titleAndIcon).frame(minHeight: 44)
        }
    }

    private func hintsMenu(_ words: Words) -> some View {
        Menu {
            Picker("Hints", selection: Binding(get: { preset }, set: { model.selectPreset($0) })) {
                ForEach(PracticePreset.allCases, id: \.self) { value in
                    Text(value.title).tag(value)
                }
            }
            switch preset {
            case .teach: Text("Drawn hands, note names and chord tips.")
            case .guide: Text("Finger numbers and hand moves.")
            case .play: Text("More room for the score: no keyboard and no hints.")
            case .custom:
                Picker("Hints",
                       selection: Binding(get: { helpLevel }, set: { model.hintsChosen(); app.progress.settings.helpLevel = $0 })) {
                    ForEach(HelpLevel.allCases, id: \.self) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(helpLevel.explanation)
                Text("Used in Wait for me. In time does not show note names while you play.")
                // Chord names were only in Settings. Same setting, one tap away, to learn the chords as you play.
                Section {
                    // A song made from its chords is its chords: their names always show, whatever the hints.
                    let ownChords = model.song.origin == .chords
                    Toggle("Chord names above the music", isOn: Binding(get: { chordNames || ownChords },
                                                                         set: { model.hintsChosen(); app.progress.settings.showChordNames = $0 }))
                        .disabled(ownChords)
                    Text(ownChords ? "The chords you put in. Their names always show above this song."
                         : model.song.chordNames.isEmpty
                         ? "This piece has no chord names: too few of its bars are plain chords the app can name."
                         : "Worked out by the app from the notes, not checked by a teacher.")
                }
            }
        } label: {
            // "Hints: Some", not "Some help": as a button title, "Some help" read like a request for help.
            face(preset == .custom ? (words == .full ? "Hints: \(helpLevel.shortTitle)" : "Hints") : preset.title, "lightbulb", words)
        }
        .modifier(ToolButtonLook(inTopBar: inTopBar))
        .disabled(isBusy)
        .accessibilityLabel("Hints, \(preset.title)")
        .accessibilityHint("Choose the hints for this screen, or those in Settings.")
    }

    // The hand guide used to be only in Settings, nine rows down. Same setting, one tap away.
    private func handsMenu(_ words: Words) -> some View {
        Menu {
            Picker("Hands", selection: Binding(get: { handGuide },
                                               set: { model.hintsChosen(); app.progress.settings.handGuide = $0 })) {
                ForEach(HandGuideLevel.allCases, id: \.self) { level in Text(level.practiceTitle).tag(level) }
            }
            Text(handGuide.explanation)
            if handGuide != .off { Text("A dashed arrow in the music: that hand moves there next.") }
        } label: {
            face(words == .full ? "Hands: \(handGuide.practiceTitle)" : "Hands", "hand.raised", words)
        }
        .modifier(ToolButtonLook(inTopBar: inTopBar))
        .disabled(isBusy)
        .accessibilityLabel("Hands: \(handGuide.practiceTitle)")
    }

    private func loopButton(_ words: Words) -> some View {
        Button { showLoop = true } label: {
            // Words as well as the picture, also in the top bar (a toolbar would otherwise show the picture alone).
            face("Loop", "repeat", words)
        }
        .modifier(ToolButtonLook(inTopBar: inTopBar))
        .disabled(isBusy)
        .popover(isPresented: $showLoop) { loopEditor }
        .onAppear {
            // Cloud screenshots only: open the loop editor, with its hands-free options, once the screen has settled.
            if LaunchScreen.openLoop { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showLoop = true } }
        }
    }

    private func measureName(_ index: Int) -> String {
        model.score.measures.indices.contains(index) ? model.score.measures[index].number : "1"
    }

    private var loopEditor: some View {
        let last = max(model.score.measures.count - 1, 0)
        // As tall as its contents, so the whole editor shows wherever there is room; where there is not (large text, a
        // short window) the popover stops at the screen's edge and the contents scroll, the scroll bar flashing once.
        return ScrollView {
            loopContents(last: last)
                .padding(20)
                .modifier(RememberSize(size: $loopEditorSize, measuring: true))
        }
        .scrollIndicatorsFlash(onAppear: true)
        .frame(idealWidth: 360, maxWidth: 360, idealHeight: loopEditorSize.height > 0 ? loopEditorSize.height : 500)
    }

    private func loopContents(last: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Practise part of the piece").font(.headline)
            ViewThatFits(in: .horizontal) {
                BarLengthChoice(bars: model.bars, change: { model.chooseBars($0) })
                // Large text would push it past the panel's edge; the steppers below grow with the text.
                BarLengthChoice(bars: model.bars, change: { model.chooseBars($0) }).dynamicTypeSize(...DynamicTypeSize.large)
            }
            Stepper("From bar \(measureName(firstMeasure))",
                    value: Binding(get: { model.firstMeasure }, set: { bar in model.chooseBars { $0.set(first: bar, last: $0.last) } }), in: 0...last)
            Stepper("To bar \(measureName(lastMeasure))",
                    value: Binding(get: { model.lastMeasure }, set: { bar in model.chooseBars { $0.set(first: $0.first, last: bar) } }), in: 0...last)
            if model.allowsHandsFree || (model.guidedFocus && model.mode == .wait && !model.isFreePractice && model.step != nil) {
                Divider()
                HandsFreeOptions(model: model, close: { showLoop = false })
                Divider()
            }
            Text(model.allowsJustPlay
                 ? "Or tap the music: a bar to start there, then a later bar to end there. The bars go round until you press Stop, with no result in between. While they do, tap any bar to play from there."
                 : "Or tap the music before you press Start: a bar to start there, then a later bar to end there. While you are playing, tap a bar you have already reached to go back to its start.")
                .font(.footnote).foregroundStyle(Color.readableSecondary)
        }
    }
}

extension DynamicTypeSize {
    /// Larger than the size an iPad comes with.
    var isTurnedUp: Bool { self > .large }
}

/// The tools' look: bordered under the keyboard, the toolbar's own plain style in the top bar.
private struct ToolButtonLook: ViewModifier {
    let inTopBar: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if inTopBar { content } else { content.buttonStyle(.bordered) }
    }
}

extension LaunchScreen {
    /// Opens the practice screen's Loop editor, for screenshots of the hands-free options.
    static var openLoop: Bool { ProcessInfo.processInfo.arguments.contains("-uiOpenLoop") }
}

/// Only mounted while the loop editor is open. A manual Start is always a single run.
private struct HandsFreeOptions: View {
    @ObservedObject var model: PracticeViewModel
    let close: () -> Void
    @State private var goal = 100

    var body: some View {
        let speed = model.tempoPercent
        let target = max(speed, goal)
        VStack(alignment: .leading, spacing: 10) {
            Label("Hands-free practice", systemImage: "repeat").font(.headline)
            if model.mode != .rhythm {
                Text("Use In time to repeat these bars with a count-in and build speed.")
                    .font(.subheadline)
                if model.onAttemptCompleted == nil || model.guidedFocus {
                    Button("Switch to In time") {
                        model.mode = .rhythm
                        model.modeChanged()
                    }
                        .frame(minHeight: 44)
                }
            } else {
                Stepper("Goal \(target)%", onIncrement: target < 120 ? { goal = min(120, target + 5) } : nil,
                        onDecrement: target > speed ? { goal = max(speed, target - 5) } : nil)
                    .frame(minHeight: 44)
                Text(target == speed
                     ? "Play twice in a row without mistakes and on the beat. Each try starts with a count-in."
                     : "Start at \(speed)%. Two clean runs on the beat raise the speed by 5 points. Each try starts with a count-in.")
                    .font(.subheadline)
                Button {
                    close()
                    model.beginHandsFree(goal: target)
                } label: {
                    Text("Start hands-free").bold().frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canStart || model.isBusy)
                if !model.canStart { Text("Connect your piano first.").font(.footnote) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// While `measuring`, keeps the view's size in `size`. During a run it is switched off, so no GeometryReader is in
/// the view tree then; the stand-in shown during the run reuses the last size, and nothing around it moves.
struct RememberSize: ViewModifier {
    @Binding var size: CGSize
    let measuring: Bool

    init(size: Binding<CGSize>, measuring: Bool) {
        self._size = size
        self.measuring = measuring
    }

    func body(content: Content) -> some View {
        content.background {
            if measuring {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { size = proxy.size }
                        .onChange(of: proxy.size) { _, new in size = new }
                }
            }
        }
    }
}

/// The hint strip under the music: the chord being played, what it does in the key, the chords of this line, one tip
/// for remembering them, and one fingering tip (a hand move, a thumb pass, a chord's fingers). Three short columns at
/// a fixed height, so it never covers notes and never changes the music's size. Automated from the notes, not written
/// by a teacher. Settings turns it off.
struct ChordHintBox: View, Equatable {
    enum Layout: Equatable { case columns, stacked, oneLine }
    let hint: HarmonyHint?
    var layout: Layout = .columns
    /// Leave out the finger symbols for a hand's place or move: the full sentences under the music say it (UX plan 8.1b).
    var hidesHandMoves = false
    /// One line of the strip at the current text size; the pictures are sized from it so they fit the strip's height.
    @ScaledMetric(relativeTo: .subheadline) private var line: CGFloat = 20

    init(hint: HarmonyHint?, layout: Layout = .columns, hidesHandMoves: Bool = false) {
        self.hint = hint; self.layout = layout; self.hidesHandMoves = hidesHandMoves
    }

    /// Redrawn only when the measure's hint or the layout changes, never for a key press.
    static func == (a: ChordHintBox, b: ChordHintBox) -> Bool {
        a.hint == b.hint && a.layout == b.layout && a.hidesHandMoves == b.hidesHandMoves
    }

    /// The fingering tip to draw: none for a hand's place or move when the sentences say it; a chord's fingers stay.
    private func shownTip(_ hint: HarmonyHint) -> FingeringTip? {
        guard let tip = hint.fingeringTip else { return nil }
        if hidesHandMoves, case .hand? = tip.picture { return nil }
        return tip
    }

    var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color.paper)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(hint.map { h in
                "Hint. \(h.title). \(h.role) \(h.pattern.map { "\(h.patternBars ?? "These bars"): \($0)." } ?? "") \(h.tip ?? "") \(h.fingering ?? "")"
            } ?? "")
            .accessibilityHidden(hint == nil)
    }

    // Pictures first, words short: the chord's notes on a small keyboard, an icon for what the chord does, the line's
    // chords as chips with this measure's filled in, and fingering as finger numbers in the hand's colour. The full
    // sentences are read by VoiceOver.
    @ViewBuilder private var content: some View {
        if let hint {
            switch layout {
            case .columns:
                // The chord and the fingering at their own width; the middle (the line's chords, or a sentence
                // about the key) has the rest, so its words wrap onto a second line instead of shrinking (UX plan 6.1).
                HStack(alignment: .center, spacing: 20) {
                    chordBlock(hint, keyboard: line * 2)
                        .fixedSize()
                    VStack(alignment: .leading, spacing: 4) {
                        lineChips(hint)
                        NextChordView(picture: hint.picture, fallback: hint.picture.role == .key ? hint.role : nil,
                                      lines: hint.picture.line.isEmpty ? 2 : 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    FingeringGlyph(tip: shownTip(hint), disc: line * 1.1)
                        .equatable()
                        .fixedSize()
                }
            case .stacked:
                // Narrow or large text: the chord on one line; the fingering (or the line's chords) on the next.
                VStack(alignment: .leading, spacing: 3) {
                    chordBlock(hint, keyboard: line * 0.95, oneRow: true)
                    if shownTip(hint)?.picture != nil {
                        FingeringGlyph(tip: shownTip(hint), disc: line).equatable()
                    } else if !hint.picture.line.isEmpty {
                        lineChips(hint)
                    } else {
                        NextChordView(picture: hint.picture, fallback: hint.role)
                    }
                }
            case .oneLine:
                // Sideways: one row, as much as fits from the left: the chord, the fingering, the line's chords.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) {
                        chordBlock(hint, keyboard: line, oneRow: true)
                        FingeringGlyph(tip: shownTip(hint), disc: line * 0.95).equatable()
                        lineChips(hint)
                    }
                    HStack(spacing: 16) {
                        chordBlock(hint, keyboard: line, oneRow: true)
                        FingeringGlyph(tip: shownTip(hint), disc: line * 0.95).equatable()
                    }
                    if shownTip(hint)?.picture != nil {
                        FingeringGlyph(tip: shownTip(hint), disc: line * 0.95).equatable()
                    } else {
                        chordBlock(hint, keyboard: line, oneRow: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Spacer(minLength: 0)
        }
    }

    /// The small keyboard, the chord's name, and its job.
    @ViewBuilder private func chordBlock(_ hint: HarmonyHint, keyboard height: CGFloat, oneRow: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 8) {
            MiniKeyboard(marked: hint.picture.marked, root: hint.picture.root)
                .frame(width: height * 1.75, height: height)
            if oneRow {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(hint.title).font(.body.weight(.semibold))
                    RoleChip(role: hint.picture.role, roman: hint.roman)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hint.title).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    RoleChip(role: hint.picture.role, roman: hint.roman)
                }
            }
        }
    }

    @ViewBuilder private func lineChips(_ hint: HarmonyHint) -> some View {
        if !hint.picture.line.isEmpty {
            ViewThatFits(in: .horizontal) {
                ChordChips(line: hint.picture.line, now: hint.picture.now, small: false)
                ChordChips(line: hint.picture.line, now: hint.picture.now, small: true)
                Text(hint.pattern ?? "").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }
}

/// One octave, C to B, with the chord's notes dotted (the root's dot larger), or a key signature's sharps or flats.
/// Changes once a measure at most, so a Canvas (one drawing, no views per key) is enough.
struct MiniKeyboard: View {
    let marked: [Int]
    let root: Int?

    var body: some View {
        Canvas { context, size in
            let w = size.width / 7
            let whites = [0, 2, 4, 5, 7, 9, 11]
            // A black key's centre, in white keys from the left edge.
            let blacks: [Int: CGFloat] = [1: 1, 3: 2, 6: 4, 8: 5, 10: 6]
            for i in 0..<7 {
                let r = CGRect(x: CGFloat(i) * w, y: 0, width: w, height: size.height).insetBy(dx: 0.5, dy: 0.5)
                context.fill(Path(roundedRect: r, cornerRadius: 2), with: .color(.white))
                context.stroke(Path(roundedRect: r, cornerRadius: 2), with: .color(.black.opacity(0.45)), lineWidth: 1)
            }
            for (_, centre) in blacks {
                let r = CGRect(x: centre * w - w * 0.3, y: 0, width: w * 0.6, height: size.height * 0.6)
                context.fill(Path(roundedRect: r, cornerRadius: 1.5), with: .color(.black))
            }
            for pc in marked {
                let isRoot = pc == root
                let d = min(w * (isRoot ? 0.82 : 0.6), size.height * (isRoot ? 0.36 : 0.28))
                let centre: CGPoint
                if let b = blacks[pc] { centre = CGPoint(x: b * w, y: size.height * 0.4) }
                else { centre = CGPoint(x: (CGFloat(whites.firstIndex(of: pc) ?? 0) + 0.5) * w, y: size.height * 0.78) }
                let dot = Path(ellipseIn: CGRect(x: centre.x - d / 2, y: centre.y - d / 2, width: d, height: d))
                context.fill(dot, with: .color(Color.brand))
                if isRoot { context.stroke(dot, with: .color(.white), lineWidth: 1.5) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// What the chord does, as an icon and a word or two (the sentence is in the strip's VoiceOver label).
struct RoleChip: View {
    let role: ChordRole
    let roman: String?

    private var look: (icon: String, word: String)? {
        switch role {
        case .home: return ("house.fill", "Home")
        case .leadsHome: return ("arrow.uturn.backward", "Leads home")
        case .four: return ("arrow.up.right", "Away")
        case .partner: return ("link", "Partner")
        case .borrowed: return ("sparkles", "Borrowed")
        case .other, .key: return nil
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            if let look {
                // The icon inside the text: one Text, the least to lay out when the measure changes. (A Label's word
                // was cut to "…" in the wide strip's cloud screenshots of 6.1, `13` and `25`.)
                Text("\(Image(systemName: look.icon)) \(look.word)")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(Color.brand.opacity(0.15)))
                    // Its word first: side by side, the two share the width evenly, and "Away" was cut to "A…" beside "chord IV".
                    .layoutPriority(1)
            }
            // Labelled, so the numeral does not look like a stray bar line.
            if let roman { Text("chord \(roman)").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary) }
        }
        .lineLimit(1)
    }
}

/// The four-bar line's chords as chips; the ones in this measure are filled (a shape change, not only a colour).
struct ChordChips: View {
    let line: [String]
    let now: [Int]
    let small: Bool

    var body: some View {
        HStack(spacing: small ? 1 : 3) {
            ForEach(Array(line.enumerated()), id: \.offset) { i, name in
                if i > 0 { Image(systemName: "chevron.compact.right").font(.caption2).foregroundStyle(.tertiary) }
                let lit = now.contains(i)
                Text(name)
                    .font((small ? Font.caption : Font.subheadline).weight(.bold))
                    .padding(.horizontal, small ? 4 : 7).padding(.vertical, 2)
                    .foregroundStyle(lit ? Color.white : Color.primary)
                    .background(Capsule().fill(lit ? Color.brand : Color(.tertiarySystemFill)))
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// The next chord and the notes it shares with this one, or "same as bars 1–4" for a line that repeats.
struct NextChordView: View {
    let picture: HintPicture
    /// Words to show when there is no picture to draw.
    var fallback: String?
    /// Lines the words may take (the hint strip's wide layout has room for two).
    var lines = 1

    var body: some View {
        Group {
            if let same = picture.sameAs {
                Label("Same as \(same.lowercased())", systemImage: "repeat")
            } else if let next = picture.next {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.right").foregroundStyle(Color.readableSecondary)
                    Text(next).fontWeight(.bold)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .overlay(Capsule().strokeBorder(Color.brand.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2])))
                    if picture.keep.isEmpty {
                        Text("shares no notes").foregroundStyle(Color.readableSecondary)
                    } else {
                        Label("shares \(picture.keep.joined(separator: " "))", systemImage: "link")
                    }
                }
            } else if let fallback {
                Text(fallback).fixedSize(horizontal: false, vertical: lines > 1)
            }
        }
        .font(.subheadline.weight(.medium))
        .lineLimit(lines)
        .minimumScaleFactor(lines > 1 ? 0.9 : 0.7)
    }
}

/// A fingering tip drawn: the hand (R or L in its colour), finger numbers in discs, an arrow the way the hand goes,
/// and the note. The same discs and colours as the drawn hands on the keyboard. Used in the hint strip and the
/// "move your hand" line; redrawn only when the tip changes.
struct FingeringGlyph: View, Equatable {
    let tip: FingeringTip?
    var disc: CGFloat = 22

    var body: some View {
        if let tip, let picture = tip.picture {
            let ink = HandsLayer.textColour(tip.hand)
            HStack(spacing: 5) {
                Text(tip.hand == .right ? "R" : "L")
                    .font(.system(size: disc * 0.62, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(minWidth: disc * 0.95, minHeight: disc * 0.95)
                    .background(RoundedRectangle(cornerRadius: disc * 0.25).fill(ink))
                switch picture {
                case let .hand(line):
                    HandCueGlyph(line: line, disc: disc, showsHand: false)
                case let .chord(notes, fingers):
                    ForEach(Array(zip(notes, fingers).enumerated()), id: \.offset) { _, pair in
                        HStack(spacing: 2) {
                            noteName(pair.0)
                            FingerDisc(finger: pair.1, ink: ink, size: disc)
                        }
                    }
                }
            }
            .lineLimit(1)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tip.text)
        } else if let tip {
            Text(tip.text).font(.subheadline).lineLimit(2).minimumScaleFactor(0.75)
        }
    }

    private func noteName(_ name: String) -> some View {
        Text(name).font(.body.weight(.bold))
    }
}

/// A finger number in a disc, as on the drawn hands.
struct FingerDisc: View {
    let finger: Int
    let ink: Color
    let size: CGFloat

    var body: some View {
        Text("\(finger)")
            .font(.system(size: size * 0.66, weight: .heavy, design: .rounded))
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.white))
            .overlay(Circle().stroke(ink, lineWidth: 1.5))
    }
}

/// The hand lines, one per hand, left hand on the left (as the hands sit at the piano). Equatable: during a run it is
/// redrawn only when what it says changes, not for every note.
struct HandCueRow: View, Equatable {
    let lines: [HandCueLine]
    var disc: CGFloat = 22
    /// Settings, "Hand hints": full sentences, one line per hand (the default), or the short drawn line.
    var style: HandHintStyle = .short
    /// Full sentences only: a sentence may take two lines (a narrow window, large text).
    var wraps = false
    /// Full sentences only: a short screen (sideways), a slightly smaller type.
    var compact = false
    /// Full sentences only: the two hands' sentences side by side, the left hand's on the left (UX plan 8.1b).
    var sideBySide = false

    /// The words are made of the same answer as the symbols (`HandSay`), so the same words are the same picture. A new
    /// place worded the same (the hand told to stay on the same key) is not laid out again.
    static func == (a: HandCueRow, b: HandCueRow) -> Bool {
        a.disc == b.disc && a.style == b.style && a.wraps == b.wraps && a.compact == b.compact && a.sideBySide == b.sideBySide
            && a.lines.count == b.lines.count
            && zip(a.lines, b.lines).allSatisfy { $0.hand == $1.hand && $0.rest == $1.rest && $0.startRest == $1.startRest && $0.thenRest == $1.thenRest }
    }

    var body: some View {
        Group {
            if style == .sentences && sideBySide {
                // Sideways: one line, the left hand's sentence on the left half and the right hand's on the right.
                HStack(alignment: .firstTextBaseline, spacing: 24) {
                    ForEach(lines, id: \.hand) { line in
                        HandCueSentence(line: line, wraps: false, compact: compact)
                            .frame(maxWidth: .infinity, alignment: line.hand == .left ? .leading : .trailing)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            } else if style == .sentences {
                // One sentence per hand, left hand first, as a block in the middle with the sentences lined up on
                // the left; larger type than the short line, to be read from the bench.
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(lines, id: \.hand) { line in
                        HandCueSentence(line: line, wraps: wraps, compact: compact)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            } else {
                // As much as fits: the full picture, then without the second finger, then the shortest.
                ViewThatFits(in: .horizontal) {
                    row(.full)
                    row(.noOther)
                    row(.short)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.filter { !$0.isEmpty }.map(\.sentence).joined(separator: " ")
                            + " Advice from the music's finger numbers; the app can't see your hands.")
    }

    private func row(_ detail: HandCueGlyph.Detail) -> some View {
        HStack(spacing: 28) {
            ForEach(lines.filter { !$0.isEmpty }, id: \.hand) { line in
                HandCueGlyph(line: line, disc: disc, detail: detail)
            }
        }
        .fixedSize()
    }
}

/// One hand's line as a sentence: "Right hand:" in the hand's colour, what it does for the notes due now, and behind
/// "Then", in a dashed outline as it is not yet time, its change on the very next ones. Never cut: a sentence too long
/// for the line takes a second line where there is room for one (`wraps`), or is drawn a little smaller. A hand with
/// nothing left to play has an empty line.
struct HandCueSentence: View {
    let line: HandCueLine
    var wraps = false
    var compact = false

    var body: some View {
        if let start = line.startRest, let short = line.startRestShort {
            // Where the player puts the hand down: its position, then the finger that begins. As much as fits, in the room of
            // any other line, and never cut: all of it (each sentence on a line of its own where there are two), then without
            // that key, then smaller, and in the tightest room (a narrow window with large text) only the finger that begins.
            // One line is measured by its width, two by their height, so there they are laid out with no limit of lines.
            ViewThatFits(in: wraps ? .vertical : .horizontal) {
                sentence(line.rest + (wraps ? "\n" : " ") + start, whole: true)
                sentence(line.rest + " " + short, whole: true)
                sentence(line.rest + " " + short, type: .headline, whole: true)
                sentence(line.rest + " " + short, type: .subheadline.weight(.semibold), whole: true)
                sentence(start)
            }
        } else if wraps, let then = line.thenRest {
            // What comes next says where to go: never cut. Beside "Then" where it fits in two lines; in the tightest room (a
            // narrow window with large text) the whole sentence runs on over both, "Then" underlined with dashes.
            ViewThatFits(in: .vertical) {
                sentence(line.rest, whole: true)
                (Text(line.lead + " ").fontWeight(.heavy).foregroundColor(HandsLayer.textColour(line.hand))
                    + Text(line.rest + " ").fontWeight(.regular).foregroundColor(Color.readableSecondary)
                    + Text("Then").fontWeight(.heavy).underline(true, pattern: .dash).foregroundColor(HandsLayer.textColour(line.hand))
                    + Text(" " + then).foregroundColor(Color.ink))
                    .font(compact ? .headline : .title3.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.5)
            }
        } else {
            sentence(line.rest)
        }
    }

    /// `whole`: at its own size with every word, to see whether it fits; otherwise drawn smaller where it has to be.
    private func sentence(_ words: String, type smaller: Font? = nil, whole: Bool = false) -> some View {
        let ink = HandsLayer.textColour(line.hand)
        let type: Font = compact ? .headline : .title3.weight(.semibold)
        // "stay." asks for nothing: paler and lighter, so a line that stands out is one that asks for something.
        let quiet = line.now?.verb == .stay && line.now?.named.isEmpty == true
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(line.isEmpty ? " " : line.lead).font(type.weight(.heavy)).foregroundStyle(ink).fixedSize()
            Text(words).font(quiet ? type.weight(.regular) : smaller ?? type)
                .foregroundStyle(quiet ? Color.readableSecondary : Color.ink)
                .lineLimit(wraps ? (whole ? nil : 2) : 1).minimumScaleFactor(whole ? 1 : 0.7)
            if let then = line.thenRest {
                ThenMark(font: type.weight(.heavy), ink: ink)
                Text(then).font(type)
                    .lineLimit(wraps ? (whole ? nil : 2) : 1).minimumScaleFactor(whole ? 1 : 0.7)
            }
        }
    }
}

/// "Then" in a dashed outline: what follows it is for the next notes, not for now.
struct ThenMark: View {
    let font: Font
    let ink: Color

    var body: some View {
        Text("Then")
            .font(font).foregroundStyle(ink)
            .padding(.horizontal, 6)
            .overlay(Capsule().strokeBorder(ink, style: StrokeStyle(lineWidth: 1.5, dash: [4, 2])).padding(.vertical, -1))
            .fixedSize()
    }
}

/// One hand's line drawn as symbols, from the same answer as the sentence (`HandSay`): the hand (L or R in its colour),
/// then
/// - where the hand is: [1] C  [5] G (finger discs, the key's name), with "Stay" ahead of it while it stays, and where
///   the player puts it down the finger that begins: "Start" [3] E;
/// - a move: "Move", an arrow the way it goes and the distance ("2 keys", "octave"), then the finger and its key;
/// - the thumb passing under: [3] → [1] under to F; a finger crossing: [1] → [3] over to E;
/// - "Then", dashed, and the change on the very next notes.
struct HandCueGlyph: View {
    enum Detail { case full, noOther, short }
    let line: HandCueLine
    var disc: CGFloat = 22
    var detail: Detail = .full
    var showsHand = true

    var body: some View {
        let ink = HandsLayer.textColour(line.hand)
        HStack(spacing: 5) {
            if showsHand {
                Text(line.hand == .right ? "R" : "L")
                    .font(.system(size: disc * 0.62, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(minWidth: disc * 0.95, minHeight: disc * 0.95)
                    .background(RoundedRectangle(cornerRadius: disc * 0.25).fill(ink))
            }
            if let now = line.now { symbols(now, ink: ink) }
            if let then = line.then {
                ThenMark(font: .subheadline.weight(.bold), ink: ink)
                symbols(then, ink: ink)
            }
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.sentence)
    }

    @ViewBuilder private func symbols(_ say: HandSay, ink: Color) -> some View {
        switch say.verb {
        case .position:
            fingers(say, ink: ink)
            if let first = say.startsWith, let finger = first.finger {
                word("Start").padding(.leading, 6)
                FingerDisc(finger: finger, ink: ink, size: disc)
                if detail == .full { noteName(first.name) }
            }
        case .stay:
            word("Stay").foregroundStyle(say.named.isEmpty ? Color.readableSecondary : Color.ink)
            fingers(say, ink: ink)
        case let .move(whiteKeys, direction):
            word("Move")
            arrow(direction < 0 ? "arrow.left" : "arrow.right", ink: ink)
            if detail != .short, let words = HandCueGlyph.distance(whiteKeys) { word(words) }
            fingers(say, ink: ink)
        case let .thumbUnder(after):
            crossing(from: after, to: 1, words: "under", say: say, ink: ink)
        case let .crossOver(finger):
            crossing(from: 1, to: finger, words: "over", say: say, ink: ink)
        case .jumps:
            // A stride: "Jump" and the steady side's key, true while the hand goes back and forth.
            word("Jump")
            arrow("arrow.left.and.right", ink: ink)
            fingers(say, ink: ink)
        case .keys:
            word("Play")
            ForEach(Array(say.named.enumerated()), id: \.offset) { _, key in noteName(key.name) }
        case .quickMoves:
            word("Quick moves: finger numbers")
        }
    }

    /// "2 keys", "1 key", "octave", "far"; nil when only the way is clear.
    static func distance(_ whiteKeys: Int?) -> String? {
        guard let n = whiteKeys, n > 0 else { return nil }
        if n > HandSay.countedKeys { return "far" }
        if n == 7 { return "octave" }
        return "\(n) key\(n == 1 ? "" : "s")"
    }

    /// [1] C  [5] G: the fingers the line names and their keys, the second one when there is room.
    @ViewBuilder private func fingers(_ say: HandSay, ink: Color) -> some View {
        ForEach(Array(say.named.prefix(detail == .full ? 2 : 1).enumerated()), id: \.offset) { i, key in
            HStack(spacing: 5) {
                if let finger = key.finger { FingerDisc(finger: finger, ink: ink, size: disc) }
                noteName(key.name)
            }
            .padding(.leading, i > 0 ? 6 : 0)
        }
    }

    @ViewBuilder private func crossing(from: Int, to finger: Int, words: String, say: HandSay, ink: Color) -> some View {
        FingerDisc(finger: from, ink: ink, size: disc)
        Image(systemName: "arrow.right").font(.system(size: disc * 0.55, weight: .bold)).foregroundStyle(Color.readableSecondary)
        FingerDisc(finger: finger, ink: ink, size: disc)
        Text(words + " to").font(.subheadline)
        if let key = say.named.first { noteName(key.name) }
    }

    private func word(_ text: String) -> some View { Text(text).font(.subheadline.weight(.semibold)) }

    private func arrow(_ name: String, ink: Color) -> some View {
        Image(systemName: name).font(.system(size: disc * 0.7, weight: .bold)).foregroundStyle(ink)
    }

    private func noteName(_ name: String) -> some View {
        Text(name).font(.body.weight(.bold))
    }
}

/// Every step of the song, opened from the step row's "All steps" button (UX plan 7.1). A sheet, built only while it
/// is open and never during a run (the row is not on screen then): the earlier try, a Menu holding every step, was
/// built with the row each time (PR #45). Phrases fold as on the song page; a tap chooses a step and closes the sheet.
struct StepListSheet: View {
    let steps: [LearningStep]
    let currentId: String?
    let done: Set<String>
    let notNeeded: Set<String>
    let choose: (LearningStep) -> Void
    @Environment(\.dismiss) private var dismiss
    private func isLetOff(_ step: LearningStep) -> Bool { notNeeded.contains(step.id) }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    Button { choose(step) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: step.id == currentId ? "arrowtriangle.right.circle.fill"
                                  : (done.contains(step.id) ? "checkmark.circle.fill" : "circle"))
                                .foregroundStyle(done.contains(step.id) && step.id != currentId ? Color.correct : Color.brand)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(index + 1). \(step.title)")
                                    .font(step.id == currentId ? .body.weight(.bold) : .body)
                                Text((isLetOff(step) ? "Not needed any more. " : "") + step.detail).font(.footnote).foregroundStyle(Color.readableSecondary)
                                    .lineLimit(2)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Step \(index + 1) of \(steps.count), \(step.title)"
                                        + (done.contains(step.id) ? ", done" : isLetOff(step) ? ", not needed any more" : "") + (step.id == currentId ? ", the step you are on" : ""))
                }
            }
            .paperPage()
            .navigationTitle("All \(steps.count) steps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}
