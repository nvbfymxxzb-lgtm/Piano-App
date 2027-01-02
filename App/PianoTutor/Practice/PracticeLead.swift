import AVFoundation
import SwiftUI
import PianoCore

/// What a lesson is opened with: its plan, which lesson (nil: the one the big button promises), and a part of it.
struct LeadOpening: Hashable {
    let plan: LeadPlan
    var lesson: String?
    var part: String?

    static func == (a: LeadOpening, b: LeadOpening) -> Bool { a.plan.songId == b.plan.songId && a.lesson == b.lesson && a.part == b.part }
    func hash(into hasher: inout Hasher) { hasher.combine(plan.songId); hasher.combine(lesson); hasher.combine(part) }
}

/// Where the lesson's screen stands.
enum LeadStage: Equatable {
    /// A card, or the pattern from memory, over the whole screen.
    case card
    /// My turn: the app plays, or is about to.
    case mine
    /// Your turn, before its first key.
    case wait
    /// Your turn: a run, shapes to hold, a rhythm to tap.
    case yours
    /// Playing for yourself: nothing is marked.
    case free
    case stopped, end
}

/// What the lesson shows, worked out when something changes and never on a key press.
struct LeadLook: Equatable {
    struct Cell: Equatable, Identifiable {
        let bars: String, words: String
        let help: LeadHelp
        var id: String { bars }
    }
    enum Over: Equatable { case card(LeadItem, String), find(LeadItem, String), memory(LeadItem, String), end(LeadEnd) }

    var stage: LeadStage
    /// "Lesson 1 · Bars 1–4", and under it whose turn it is about: "Bar 4 · Left hand".
    var title = "", under = ""
    /// "Lesson 1", where a narrow window has no room for the bars twice.
    var shortTitle = ""
    /// `under` below the whole title: the bars are not said twice.
    var underWide: String {
        guard let said = title.components(separatedBy: " \u{00B7} ").dropFirst().last, under.hasPrefix(said + " \u{00B7} ") else { return under }
        return String(under.dropFirst(said.count + 3))
    }
    /// What to do, and why, before and between runs.
    var line = "", why = ""
    /// Under "My turn" and "Your turn".
    var mine = "", yours = ""
    var isHeard = false, canHear = true
    var cells: [Cell] = []
    /// The strip of the pattern's boxes has a place: some of these bars still show help.
    var showsBoxes = false
    /// "Skip this", past what is asked now; and "Skip: I know these bars", past the lesson.
    var skipsThis = false, skipsLesson: String?
    var canSlow = false, canShowDots = false, ownHints = false
    /// From memory it is the music that comes back.
    var dots = "Show the dots"
    /// The learner's turn waits for a piano.
    var needsPiano = false
    var goesOn: String?
    var over: Over?
}

/// Which hands show less than everything in a bar.
struct LeadLess {
    /// Where the hand lies, without dots; and nothing of the hand at all.
    var bare: Set<Hand> = [], gone: Set<Hand> = []
    func has(_ hand: Hand?) -> Bool { hand.map { bare.contains($0) || gone.contains($0) } ?? false }
}

/// Where a turn stands on this screen. The core knows nothing of it.
struct LeadRun {
    static let wrongKeysToShow = 3
    /// Raised by everything new: what was waiting for an earlier turn does nothing any more.
    var token = 0
    var began = Date()
    /// The app's turns, the one that sounds, and the seconds they took.
    var demos: [LeadDemo] = [], demo = 0
    var isHeard = false
    /// The learner's keys that begin the turn.
    var opening: Set<Int> = []
    /// Bars whose dots came back during this turn.
    var back: Set<Int> = []
    var hold: LeadHold?
    var line = ""
    var tapped = false
    var keyboard: ClosedRange<Int>?
    /// What was going on when Stop was pressed.
    var stoppedIn = LeadStage.mine
}

/// The lesson (docs/THE-APP-LEADS.md). `LeadSession` decides what comes; this plays the app's turns, waits for the
/// learner's first key, hands each run back, and shows less on the keys where a bar is known. A run is an ordinary run of
/// this screen, graded, saved and ticked as always; only of the one faster try nothing but the minutes is kept (`finishTry`).
extension PracticeViewModel {
    var leadTurn: LeadTurn? { if case .turn(let t)? = lead?.now { return t }; return nil }
    var leadStage: LeadStage? { leadLook?.stage }

    // MARK: What the keys show

    /// Nil where the lesson does not choose: every other screen, the learner's own hints, and My turn, which shows it all.
    func leadLess(in bar: Int?) -> LeadLess? {
        guard let lead, !lead.state.ownHints, phase != .demo, leadRun.hold == nil, let bar, let t = leadTurn else { return nil }
        var less = LeadLess()
        for hand in [Hand.left, .right] where t.help[LeadSpot(bar, hand)] != nil {
            switch t.shows(hand, in: bar, back: leadRun.back) {
            case .all: break
            case .hands: less.bare.insert(hand)
            case .music: less.gone.insert(hand)
            }
        }
        return less
    }
    /// Nil where the lesson does not choose. What the run is saved with.
    var leadShowsNames: Bool? {
        guard let lead, !lead.state.ownHints else { return nil }
        guard let t = leadTurn else { return true }
        return t.showsNames || !leadRun.back.isEmpty
    }
    /// The keys to play now have their dots.
    var leadShowsDots: Bool { leadLess(in: dueBar).map { $0.bare.isEmpty && $0.gone.isEmpty } ?? true }
    /// Before a turn's first key, and while shapes are looked for, the keys asked for are shown as in a run.
    var leadAsksForKeys: Bool { lead != nil && (leadStage == .wait || leadRun.hold != nil) }

    /// A few wrong keys at the same notes: the dots of that bar come back by themselves.
    func leadWrongKey(_ session: WaitModeSession) {
        guard session.wrongOnCurrent >= LeadRun.wrongKeysToShow, !leadShowsDots, let bar = dueBar else { return }
        leadRun.back.insert(bar)
        namesCameOn()
        leadLook?.cells = leadCells()
        updateWaitCursor()
    }

    /// The learner chose the hints, or gave them back to the lesson.
    func leadHintsChosen(_ own: Bool) {
        guard lead != nil, lead?.state.ownHints != own else { return }
        guard leadDoes({ $0.setOwnHints(own) }, { $0.setOwnHints(own) }) else { return }
        if !own { ordinaryHints() }
        saveLead()
        // After the setting itself is set.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.leadStage == .wait { self.showOpening() } else { self.refreshHandPosition(atUs: nil); self.refreshKeyboard() }
            self.leadShow(self.leadStage ?? .wait)
        }
    }

    // MARK: Today's lesson, when this is one turn of it (docs/WHOLE-LESSON.md)

    /// Set before the screen appears. A warm-up and a piece to read are played like an exercise: no song's run is saved.
    func openWhole(_ lesson: WholeLessonModel, _ turn: WholeTurn) {
        whole = lesson; wholeTurn = turn
        lead = turn.session
        unassisted = turn.isUnassisted
        if !turn.isSaved { onExerciseFinished = { _, _, _ in } }
        fromMemory = turn.isFromMemory
        leadSettings()
    }

    /// Something was done, or is asked for. A song's lesson decides itself what comes; in today's lesson the whole of it
    /// does. False: what comes is on another screen, and this one is over.
    private func leadDoes(_ own: (inout LeadSession) -> Void, _ today: (inout WholeLessonSession) -> Void, moves: Bool = false, played: Bool = false) -> Bool {
        guard let whole, let was = wholeTurn, moves || was.session.isAlone == false else {
            // The end of today's lesson says it for the song's part inside it.
            lead?.needsRest = whole == nil && app.needsRest
            if lead != nil { own(&lead!) }
            return true
        }
        guard let turn = whole.does(today, on: was, played: played) else {
            leadRun.token += 1
            leadRun.hold = nil
            return false
        }
        wholeTurn = turn; lead = turn.session
        return true
    }

    // MARK: Opening, saving, leaving

    func openLead(_ opening: LeadOpening) {
        let p = app.progress
        lead = LeadSession(plan: opening.plan, lesson: opening.lesson, progress: p.lead[song.id] ?? LeadProgress(), done: app.songProgress(song.id).completedSteps,
                           teachDone: p.teachMe[song.id]?.done ?? [], today: Self.today)
        if let part = opening.part { lead?.go(to: part) }
        leadSettings()
    }

    /// The bars, hand, mode and speed of what comes now, and the song's step it can tick.
    private func leadSettings() {
        guard let lead else { return }
        var bars = lead.lesson.bars
        switch lead.now {
        case .turn(let t):
            step = t.step.flatMap { id in song.steps.first { $0.id == id } }
            bars = t.ask.bars; hand = t.ask.hand; mode = t.ask.mode; tempoPercent = t.ask.percent
        case .find(let i, _): step = nil; bars = i.bars; hand = i.hand; mode = .wait; tempoPercent = 100
        case .card, .memory, .end: step = nil
        }
        firstMeasure = bars.lowerBound; lastMeasure = bars.upperBound
        leadRun.keyboard = min(bars.lowerBound, lead.lesson.bars.lowerBound)...max(bars.upperBound, lead.lesson.bars.upperBound)
    }

    /// Without a piano nothing was played, so nothing is kept.
    private func saveLead() {
        guard let lead, canStart, whole == nil else { return }
        if app.progress.lead[song.id] != lead.state { app.progress.lead[song.id] = lead.state }
        var teach = app.progress.teachMe[song.id] ?? TeachProgress()
        teach.done.formUnion(lead.teachDone)
        if let id = lead.plan.teachLesson(lead.lesson) { teach.lesson = id; teach.day = Self.today }
        if app.progress.teachMe[song.id] != teach { app.progress.teachMe[song.id] = teach }
    }

    func leadCloses() {
        guard lead != nil else { return }
        leadRun.token += 1
        LeadVoice.shared.stop()
        if leadStage != .end, whole == nil { lead?.stop() }
        saveLead()
    }

    /// iOS stops the app: My turn and a run in time cannot go on by themselves.
    func leadLeftApp() {
        guard lead != nil else { return }
        LeadVoice.shared.stop()
        if leadStage == .mine || mode == .rhythm && leadStage == .yours && phase != .idle { leadStop() }
    }

    func leadConnectionChanged() {
        guard let stage = leadStage else { return }
        leadShow(stage)
    }

    // MARK: What comes now

    /// `after`: a run just ended, whose marks stay on the music while the learner reads what comes.
    func presentLead(after run: Bool = false) {
        guard let lead else { return }
        leadRun = LeadRun(token: leadRun.token + 1)
        teach = nil
        leadSettings()
        passageChanged(keepsMarks: run)
        saveLead()
        if fromMemory { notation.cover(Set(score.measures.indices), fading: []) }
        switch lead.now {
        case .card, .memory: leadShow(.card)
        case .end: leadShow(.end)
        case .find(let item, _): hold(item.teach.map(LeadHold.init))
        case .turn(let t):
            leadRun.demos = t.demos
            leadRun.opening = t.ask.isGraded ? openingKeys : []
            leadRun.line = t.line
            guideTheEye(t)
            if t.demos.isEmpty { say(whole?.happened ?? "", t.why, t.line); leadYourTurn(isFirst: true) } else { leadShow(.mine); leadMyTurn(says: true) }
        }
        if let look = leadLook, case .end(let end)? = look.over { say(end.title + ".", end.why, (end.lines + [end.rest ?? ""]).joined(separator: " ")) }
    }

    /// The pattern's boxes over these bars, where Teach me has some.
    private func guideTheEye(_ t: LeadTurn) {
        guard let lead else { return }
        for item in lead.lesson.items where item.isPlayed && item.bars.contains(t.ask.first) && item.bars.contains(t.ask.last) && (item.hand == t.ask.hand || item.hand == .both) {
            guard let step = item.teach, let from = lead.plan.teachLesson(of: item), let strip = lead.plan.teach.strip(for: step, in: from) else { continue }
            teach = TeachGuide(strip: strip, names: song.barNames)
            return
        }
    }

    private func leadShow(_ stage: LeadStage) {
        guard let lead else { return }
        let plan = lead.plan, lesson = lead.lesson
        var look = LeadLook(stage: stage)
        look.title = lead.heading; look.shortTitle = lead.shortHeading
        look.under = song.title
        look.ownHints = lead.state.ownHints
        look.isHeard = leadRun.isHeard
        let know = lesson.isWhole ? "Skip this lesson" : "Skip: I know these bars"
        switch lead.now {
        case .card(let i, let why): look.over = .card(i, why); look.skipsLesson = know
        case .memory(let i, let why): look.over = .memory(i, why); look.skipsThis = true
        case .find(let i, let why):
            look.over = .find(i, why); look.skipsThis = true
            look.line = "Hold each shape down, one after the other."; look.why = "A shape lights up. When all its keys are down, the next one comes."
            if i.teach?.route != nil { look.line = "Play one key for each place, in order."; look.why = "Say or think the finger and the key first. When the key is down, the next one lights up." }
            look.mine = "Tap to hear these bars"; look.yours = canStart ? (i.teach?.route != nil ? "Play the key that lights up" : "Hold the keys that light up") : "Connect your piano to take your turn"
            look.under = "\(capital(plan.bars(i.bars))) · \(words(i.hand))"
            look.needsPiano = !canStart
            look.showsBoxes = true
        case .end(let e): look.over = .end(e)
        case .turn(let t):
            let ask = t.ask
            look.under = "\(capital(plan.bars(ask.bars))) · \(words(ask.hand))"
            look.line = t.line; look.why = t.why
            // The first time a line comes it sounds with both hands, then the hand by itself.
            let sounds = leadRun.demos.indices.contains(leadRun.demo) ? leadRun.demos[leadRun.demo].hand : ask.hand
            look.mine = stage == .mine ? (sounds == ask.hand ? "Listen, and watch the keys" : "First with both hands, as it sounds") : leadRun.isHeard ? "Done. Tap to hear it again" : "Tap to hear it"
            look.cells = leadCells()
            look.showsBoxes = t.help.values.contains { $0 != .music } || ask.kind == .chord
            look.needsPiano = !canStart && ask.kind != .free
            look.yours = yours(t, stage)
            let isRoute = [.route, .again].contains(ask.kind)
            look.skipsThis = !isRoute && ask.kind != .free || stage == .stopped && ask.kind != .free
            look.skipsLesson = isRoute || stage == .stopped ? know : nil
            look.canSlow = ask.isGraded && !ask.isOnlyATry && (ask.mode == .rhythm ? ask.percent > 40 : stage != .yours && (t.demos.last?.percent ?? 70) > 30)
            look.canShowDots = ask.isGraded && !look.ownHints && t.help.values.contains { $0 != .all }
            if ask.kind == .free { look.goesOn = "Go on" }
        }
        if whole != nil { inWhole(&look, stage) }
        if stage == .stopped { look.goesOn = "Go on"; look.line = "Stopped."; look.why = "This turn waits for you as it was." }
        if leadLook != look { leadLook = look }
    }

    /// What today's lesson has otherwise: how the last thing went, and the warm-ups, looks back and pieces of its own.
    private func inWhole(_ look: inout LeadLook, _ stage: LeadStage) {
        guard let lead, let turn = wholeTurn, let whole else { return }
        if !whole.happened.isEmpty { look.why = look.why.isEmpty || whole.happened.count + look.why.count > 110 ? whole.happened : "\(whole.happened) \(look.why)" }
        guard lead.isAlone, let t = leadTurn else { return }
        look.under = "\(turn.isSaved ? capital(lead.plan.bars(t.ask.bars)) : turn.song.title) \u{00B7} \(words(t.ask.hand))"
        look.skipsThis = t.ask.kind != .free || stage == .stopped
        look.skipsLesson = nil; look.canSlow = false
        look.needsPiano = !canStart
        if turn.isFromMemory {
            look.cells = []; look.canShowDots = true; look.dots = "Show the music"
            if stage == .yours, canStart { look.yours = "From memory, with the beat" }
        }
    }

    private func yours(_ t: LeadTurn, _ stage: LeadStage) -> String {
        let less = lead?.state.ownHints == false && t.help.values.contains { $0 != .all }
        switch stage {
        case .stopped: return "Press Go on when you are ready"
        case .free: return "As you like. Nothing is marked"
        case _ where !canStart: return "Connect your piano to take your turn"
        case .mine:
            if t.ask.kind == .tap { return "Then you tap the same rhythm" }
            return leadRun.demos.isEmpty || leadRun.demos.last?.bars == t.ask.bars ? "Then you play the same bar\(t.ask.bars.count == 1 ? "" : "s")" : "Then you play"
        case .wait:
            let first = leadRun.opening.count > 1 ? "first keys" : "first key"
            return t.ask.mode == .rhythm ? "Play the \(first), then count in" : "Play the \(first) to begin"
        default:
            if t.ask.kind == .chord { return "Hold the keys that light up" }
            return less ? "With less help on the keys" : t.ask.mode == .rhythm ? "With the beat" : "The music waits for you"
        }
    }

    private func leadCells() -> [LeadLook.Cell] {
        guard let lead, !lead.state.ownHints, let t = leadTurn, t.ask.isGraded else { return [] }
        return t.strip(back: leadRun.back, hands: handGuideLevel != .off).map { LeadLook.Cell(bars: capital(lead.plan.bars($0.bars)), words: $0.help.words, help: $0.help) }
    }
    private func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    private func words(_ hand: HandSelection) -> String { hand == .left ? "Left hand" : hand == .right ? "Right hand" : "Both hands" }

    // MARK: My turn

    /// Waits until the keys are up and there was time to read, then plays. `says`: "Say each step aloud" comes first.
    private func leadMyTurn(says: Bool = false) {
        let token = leadRun.token
        if says, let t = leadTurn { say(t.why, t.line) }
        // About three seconds; a tap on My turn does not wait.
        let read = Date().addingTimeInterval(leadLook?.why.isEmpty == false ? 1 : 0)
        leadPause(token: token, from: read, gate: nil) { [weak self] in self?.playLeadDemo() }
    }

    private func leadPause(token: Int, from: Date, gate: HandsFreePause?, _ then: @escaping () -> Void) {
        guard leadRun.token == token, leadStage == .mine, phase == .idle else { return }
        let now = ProcessInfo.processInfo.systemUptime
        var gate = gate
        if gate != nil {
            switch gate!.check(now: now, valid: true, released: app.readyForCountIn) {
            case .start: return then()
            case .cancel: return leadStop()
            case .wait, .release: break
            }
        } else if !drawingMusic, Date() >= from, !LeadVoice.shared.isSpeaking { gate = HandsFreePause(now: now) }
        let next = gate
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.leadPause(token: token, from: from, gate: next, then) }
    }

    private func playLeadDemo() {
        guard leadRun.demos.indices.contains(leadRun.demo) else { return leadYourTurn() }
        let demo = leadRun.demos[leadRun.demo]
        leadShow(.mine)
        firstMeasure = demo.bars.lowerBound; lastMeasure = demo.bars.upperBound
        hand = demo.hand; tempoPercent = demo.percent
        playDemo()
    }

    /// One of the app's turns came to its end: the next one, or the learner's.
    func leadDemoEnded() -> Bool {
        guard lead != nil else { return false }
        leadRun.demo += 1
        guard leadRun.demos.indices.contains(leadRun.demo) else { leadRun.isHeard = true; leadYourTurn(); return true }
        let token = leadRun.token
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self, self.leadRun.token == token, self.leadStage == .mine, self.phase == .idle else { return }
            self.playLeadDemo()
        }
        return true
    }

    /// A tap on "My turn": at once, before the learner's turn or in the middle of it.
    func leadHear() {
        guard let lead, !drawingMusic, phase != .demo, phase != .observing else { return }
        LeadVoice.shared.stop()
        leadRun.token += 1
        if isBusy { stop() }
        if leadStage == .mine, !leadRun.demos.isEmpty { return playLeadDemo() }
        let t = leadTurn
        leadRun.demo = 0
        if t?.demos.isEmpty != false { leadRun.demos = [LeadDemo(bars: firstMeasure...lastMeasure, hand: hand, percent: mode == .wait ? 70 : tempoPercent)] }
        if case .find(let i, _) = lead.now { leadRun.demos = [LeadDemo(bars: i.bars, hand: i.hand, percent: 70)]; leadRun.hold = nil }
        if t?.ask.kind == .chord { leadRun.hold = nil }
        leadShow(.mine)
        playLeadDemo()
    }

    // MARK: Your turn

    /// The learner's turn waits for its first key. `isFirst`: there was no turn of the app's before it.
    func leadYourTurn(isFirst: Bool = false) {
        guard let lead else { return }
        if !isFirst {
            leadRun.token += 1
            if isBusy { stop() }
            leadSettings()
            passageChanged()
        }
        if case .find(let i, _) = lead.now { return hold(i.teach.map(LeadHold.init)) }
        guard let t = leadTurn else { return }
        switch t.ask.kind {
        case .free:
            leadShow(.free)
            refreshHandPosition(atUs: nil)
            if isFirst { leadClearsMarks() }
        case .chord: hold(LeadHold(shapes: t.chords, cells: t.chordCells, hand: t.ask.hand == .left ? .left : .right))
        case .tap:
            leadShow(.wait)
            openLeadTap()
        default:
            leadShow(.wait)
            showOpening()
            if isFirst { leadClearsMarks() }
        }
    }

    /// The last turn's marks stay while the learner reads, then go: green notes in a turn not yet played look done.
    private func leadClearsMarks() {
        let token = leadRun.token
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.leadRun.token == token, self.phase == .idle, self.leadStage == .wait || self.leadStage == .free else { return }
            self.notation.clearMarks()
            if self.leadStage == .wait { self.showOpening() }
        }
    }

    /// A tap on "Your turn": past the app's turn, or, in time, to begin without a key.
    func leadYourTurnTapped() {
        LeadVoice.shared.stop()
        switch leadStage {
        case .mine: leadYourTurn()
        case .wait where leadTurn?.ask.kind == .tap: openLeadTap()
        case .wait where mode == .rhythm: leadBegin()
        case .stopped: leadGoOn()
        default: break
        }
    }

    /// From `handle`, for every message while nothing is being played or graded. True when the message does nothing more:
    /// a key that is not the turn's first is not a mistake.
    func leadHears(_ message: MIDIDecoder.Message, held: Set<Int>) -> Bool {
        if leadRun.hold != nil { leadHolds(held); return true }
        guard message.type == .noteOn, let key = message.pitch else { return true }
        switch leadStage {
        case .card:
            // Any key goes on from a card, once there was time to see it. "From memory" listens for itself.
            if case .card? = lead?.now, Date().timeIntervalSince(leadRun.began) > 1.2 { leadGoOn() }
            return true
        case .mine, .wait:
            guard let t = leadTurn, t.ask.isGraded, leadRun.opening.contains(key), canStart, !drawingMusic else { return true }
            leadBegin()
            return phase != .playing
        default: return true
        }
    }

    /// In Wait for me the key that began it is its first note; in time the count-in comes first.
    private func leadBegin() {
        LeadVoice.shared.stop()
        leadRun.token += 1
        if leadStage == .mine {
            // My turn is cut short, or was still to come: back from its bars to the learner's.
            if phase == .demo { stop(silencing: false) }
            leadSettings()
            passageChanged()
        }
        leadShow(.yours)
        start(silencing: false)
        if !phase.isRunning { leadShow(.wait) }
    }

    /// A run came to its end, was saved, and is handed to the lesson.
    func continueLead(after result: AttemptReport, timeline t: PassageTimeline, seconds: Double) -> Bool {
        guard lead != nil else { return false }
        notation.outlineMeasure(nil)
        phase = .idle
        let ticked = app.songProgress(song.id).completedSteps, saved = app.progress
        guard leadDoes({ $0.played(result, timeline: t, seconds: seconds, ticked: ticked) },
                       { $0.played(result, timeline: t, seconds: seconds, progress: saved) }, moves: true, played: true) else { return true }
        presentLead(after: true)
        return true
    }

    // MARK: Shapes to hold

    private func hold(_ shapes: LeadHold?) {
        guard let shapes, !shapes.isFinished else { return leadWent() }
        leadRun.hold = shapes
        teach = TeachGuide(strip: TeachStrip(cells: shapes.cells, hand: shapes.hand), names: song.barNames, isNumbered: false)
        leadShow(.yours)
        showShape()
    }
    private func showShape(found: Set<Int> = []) {
        guard let hold = leadRun.hold else { return }
        teach?.show(box: hold.box)
        showKeys(hold.wanted.map(\.midi), hand: hold.hand, found: found)
    }
    private func leadHolds(_ held: Set<Int>) {
        guard var hold = leadRun.hold else { return }
        let asked = Set(hold.wanted.map(\.midi))
        guard hold.hear(held) else { return }
        leadRun.hold = hold
        showShape(found: asked)
        guard hold.isFinished else { return }
        let token = leadRun.token
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self, self.leadRun.token == token else { return }
            self.leadWent()
        }
    }

    /// The shapes with their fingers: this hand's card came before.
    func leadShapes(of item: LeadItem) -> [TeachShape] {
        let hand: Hand = item.hand == .left ? .left : .right
        guard let items = lead?.lesson.items, let at = items.firstIndex(where: { $0.id == item.id }) else { return [] }
        return items[..<at].last { $0.teach?.card?.hand == hand }?.teach?.card?.shapes ?? []
    }

    // MARK: The rhythm alone

    private func openLeadTap() {
        guard canStart else { return }
        leadRun.tapped = false
        tapRhythm = TapRhythm(first: firstMeasure, last: lastMeasure)
    }
    /// Tapped: the result is seen for a moment, and the lesson goes on. It is not graded.
    func leadTapped(_ result: AttemptReport) {
        guard result.result.isGraded else { return }
        leadRun.tapped = true
        let token = leadRun.token
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.leadRun.token == token, self.tapRhythm != nil else { return }
            self.tapRhythm = nil
        }
    }
    func leadTapClosed() {
        if leadRun.tapped { leadWent() } else { leadStop() }
    }

    // MARK: Buttons

    /// A card read, shapes found, the pattern remembered, a rhythm tapped, a time for yourself: on along the lesson.
    func leadWent() {
        let seconds = Date().timeIntervalSince(leadRun.began)
        if leadDoes({ $0.went(seconds: seconds) }, { $0.went(seconds: seconds) }, moves: true) { presentLead() }
    }

    func leadGoOn() {
        guard leadStage == .stopped else { return leadWent() }
        if leadRun.stoppedIn == .mine { leadShow(.mine); leadRun.token += 1; leadMyTurn() } else { leadYourTurn() }
    }

    func leadStop() {
        guard lead != nil, whole?.isMoving != true, let stage = leadStage, stage != .stopped else { return }
        LeadVoice.shared.stop()
        leadRun.token += 1
        leadRun.stoppedIn = stage
        leadRun.hold = nil
        stop()
        leadSettings()
        passageChanged()
        if whole == nil { lead?.stop() }
        saveLead()
        leadShow(.stopped)
    }

    /// `lesson`: "I know these bars", the rest of the lesson. Otherwise only what is asked now.
    func leadSkip(lesson: Bool) {
        LeadVoice.shared.stop()
        leadRun.token += 1
        if isBusy { stop() }
        if leadDoes({ if lesson { $0.skipLesson() } else { $0.skip() } }, { if lesson { $0.skipLesson() } else { $0.skip() } }, moves: true) { presentLead() }
    }

    func leadSlower() {
        leadRun.token += 1
        if isBusy { stop() }
        if leadDoes({ $0.slower() }, { $0.slower() }) { presentLead() }
    }

    /// During a run it goes on, with the dots.
    func leadShowDots() {
        if fromMemory {
            if isBusy { stop() }
            _ = leadDoes({ _ in }, { $0.withMusic() }, moves: true)
            return
        }
        guard leadDoes({ $0.showDots() }, { $0.showDots() }) else { return }
        guard let stage = leadStage else { return }
        if phase.isRunning {
            namesCameOn()
            if mode == .wait { updateWaitCursor() } else { showInTimeDue(scroll: false) }
        } else if stage == .wait { showOpening() }
        leadShow(stage)
    }

    /// "Say each step aloud": never while music sounds.
    private func say(_ lines: String...) {
        guard app.progress.settings.saysSteps, phase == .idle, !UIAccessibility.isVoiceOverRunning else { return }
        LeadVoice.shared.say(lines.filter { !$0.isEmpty }.joined(separator: " "))
    }
}

/// The iPad's own voice, for "Say each step aloud" (Settings). One sentence at a time; the first key silences it.
final class LeadVoice {
    static let shared = LeadVoice()
    private lazy var voice = AVSpeechSynthesizer()
    private var hasSpoken = false
    var isSpeaking: Bool { hasSpoken && voice.isSpeaking }

    func say(_ text: String) {
        guard !text.isEmpty else { return }
        stop()
        hasSpoken = true
        // "Bars 1–4" is read as "bars 1 to 4".
        let words = AVSpeechUtterance(string: text.replacingOccurrences(of: "–", with: " to ").replacingOccurrences(of: "%", with: " percent"))
        words.voice = AVSpeechSynthesisVoice(language: "en-US")
        voice.speak(words)
    }
    func stop() { if hasSpoken, voice.isSpeaking { voice.stopSpeaking(at: .immediate) } }
}
