import SwiftUI
import PianoCore

/// Where a time through by heart stands, and what was last sent to the music page.
struct ByHeartRun {
    var place: ByHeartPlace?
    /// The bar being played, as a place in the order played.
    var at: Int?
    /// The bars whose notes are off the page.
    var covered: Set<Int> = []
    /// Bars the last time through hid: these are seen to fade.
    var justHidden: Set<Int> = []
    /// The line under the music for this bar, back after "Not that key".
    var line = ""
    /// What the last time through changed ("Right! Bar 4 is hidden now."), until the first hidden bar of the next.
    var news: String?
    /// Lines of hand hints this passage has, so that their room stays while a hidden bar leaves them off.
    var cueLines = 0
    /// Times through since the screen opened.
    var times = 0
}

/// Learn it by heart (docs/BY-HEART.md). The rules, and every line the learner reads while a bar is hidden, are in the
/// core (`ByHeartSession`, `ByHeartScreen`); this keeps the music, the keys, the hands and the words in step with them.
/// Each time through is an ordinary run without a step, as in Just play. `showDue` is the one place that moves on, so
/// `fromMemory` is true for every display while the notes due are in a hidden bar.
extension PracticeViewModel {
    static var today: String { PracticeLog.dayKey(Date(), calendar: .current) }

    func openByHeart() {
        byHeart = ByHeartSession(plan: ByHeartPlan(song), progress: app.progress.byHeart[song.id] ?? ByHeartProgress(), today: Self.today)
        if let part = byHeart?.part { firstMeasure = part.range.lowerBound; lastMeasure = part.range.upperBound }
    }

    private func saveByHeart() {
        guard let progress = byHeart?.progress, app.progress.byHeart[song.id] != progress else { return }
        app.progress.byHeart[song.id] = progress
    }

    // MARK: What is off the page

    /// `ahead`: the bars still to be played, nil when nothing is being played. `due`: the bar the notes due are in.
    private func cover(ahead: Set<Int>?, due: Int?) {
        guard let byHeart else { return }
        let covered = byHeart.covered(ahead: ahead)
        if covered != byHeartRun.covered {
            byHeartRun.covered = covered
            // Only bars just learned fade, and not the one to play now: a slow fade is time to read it.
            notation.cover(covered, fading: byHeartRun.justHidden.subtracting([due ?? -1]))
            byHeartRun.justHidden = []
        }
        if let due, fromMemory != covered.contains(due) { fromMemory = covered.contains(due) }
    }

    /// Before Start and after Stop: every hidden bar is off the page, and no bar is being played.
    func coverBeforePlaying() {
        guard let byHeart else { return }
        cover(ahead: nil, due: byHeart.part.bars.first)
        byHeartRun.cueLines = startCueLines
        notation.markBar(nil, scroll: false)
    }

    /// From `showDue`, on every change of notes. Only a new bar does any work.
    func byHeartMoved(to due: [ExpectedAttack], scroll: Bool) {
        guard let session = byHeart, let first = due.first else { return }
        if byHeartRun.place == nil { byHeartRun.place = timeline.map(ByHeartPlace.init) }
        guard let place = byHeartRun.place, let at = place.occurrence(atUs: first.timeUs, bar: first.measureIndex), at != byHeartRun.at else { return }
        let begins = byHeartRun.at == nil, wasHidden = fromMemory, bar = place.bar(at)
        byHeartRun.at = at
        cover(ahead: place.ahead(from: at), due: bar)
        notation.markBar(bar, scroll: scroll && fromMemory)
        if fromMemory { notation.setCurrent([], scroll: false) }

        if fromMemory && !begins { byHeartRun.news = nil }
        byHeartRun.line = byHeartRun.news ?? session.line(entering: bar, hidden: fromMemory, afterHidden: wasHidden && !begins)
            ?? (mode == .wait ? "Play the keys with a dot." : PracticeViewModel.inTimeLine)
        // In time, "Count in…" stays until the music starts.
        if phase == .playing { feedback = byHeartRun.line }
    }

    /// The time of the next notes, unless they are in a hidden bar: "Next: move …" would point at them.
    func byHeartNext(_ time: Int64?) -> Int64? {
        guard let time, let place = byHeartRun.place, let at = place.occurrence(atUs: time), !byHeartRun.covered.contains(place.bar(at)) else { return nil }
        return time
    }

    /// Something else is hidden or shown now, in the middle of a time through or before one.
    private func byHeartChanged() {
        byHeartRun.at = nil
        byHeartRun.news = nil
        if phase == .playing || phase == .countIn || phase == .paused {
            if mode == .wait { updateWaitCursor() } else { showInTimeDue(scroll: false) }
        } else if phase == .idle || phase == .finished {
            coverBeforePlaying()
            refreshHandPosition(atUs: nil)
            refreshKeyboard()
            feedback = openingHint
        }
    }

    // MARK: Showing and hiding

    /// A tap on the music. True when it was about a hidden bar, or there is nothing else for it to do.
    func byHeartTapped(_ bar: Int) -> Bool {
        guard let session = byHeart, phase != .demo else { return true }
        let ahead = byHeartRun.at.flatMap { at in byHeartRun.place?.ahead(from: at) }
        if session.hidden.contains(bar), byHeartRun.covered.contains(bar), ahead?.contains(bar) ?? true {
            showBar(bar)
            return true
        }
        // While playing, a tap on a finished bar goes back to it, as on every practice screen.
        return !(phase == .playing || phase == .countIn)
    }

    /// The bar being played, while it is hidden: what "Show this bar" shows.
    var hiddenBarNow: Int? {
        guard fromMemory, phase == .playing || phase == .countIn, let at = byHeartRun.at else { return nil }
        return byHeartRun.place?.bar(at)
    }
    func showThisBar() { if let bar = hiddenBarNow { showBar(bar) } }

    private func showBar(_ bar: Int) {
        byHeart?.show(bar: bar)
        byHeartChanged()
        UIAccessibility.post(notification: .announcement, argument: feedback)
    }

    func showAllMusic(_ on: Bool) {
        guard phase != .demo else { return }
        if on { byHeart?.showMusic() } else { byHeart?.hideAgain() }
        byHeartChanged()
    }

    func hideAllMusic() {
        guard !isBusy else { return }
        byHeart?.hideAll()
        saveByHeart()
        byHeartCard = nil
        byHeartChanged()
    }

    /// A wrong key where the notes are hidden: never which key, and after a few the bar comes back by itself.
    func byHeartWrongKey(_ session: WaitModeSession, says: Bool) {
        if session.wrongOnCurrent >= ByHeartSession.wrongKeysToShow { showThisBar() }
        else if says { feedback = ByHeartSession.wrongKeyLine }
    }

    // MARK: A time through

    func byHeartCanStart() -> Bool {
        guard let byHeart, !byHeart.hasNotes(in: score) else { return true }
        feedback = byHeart.restsLine
        return false
    }

    func byHeartBegins() {
        guard byHeart != nil else { return }
        if byHeartCard != nil { byHeartCard = nil }
        byHeart?.begin()
        saveByHeart()
        byHeartRun.place = nil
        byHeartRun.at = nil
    }

    func byHeartWentBack() {
        guard byHeart != nil else { return }
        byHeartRun.at = nil
        byHeartRun.news = nil
    }

    /// The last bar is played: it shows its notes too.
    func byHeartPlayedThrough() {
        guard byHeart != nil else { return }
        cover(ahead: [], due: nil)
        notation.markBar(nil, scroll: false)
    }

    /// `cutOff`: in the middle of a time through, so nothing changes.
    func byHeartStopped(cutOff: Bool) {
        guard byHeart != nil else { return }
        if cutOff { byHeart?.stop(); byHeartRun.news = nil }
        byHeartRun.place = nil
        byHeartRun.at = nil
        coverBeforePlaying()
    }

    /// Listen shows everything while it plays.
    func byHeartListens() {
        guard byHeart != nil else { return }
        if byHeartCard != nil { byHeartCard = nil }
        byHeartRun.covered = []
        notation.cover([], fading: [])
        if fromMemory { fromMemory = false }
    }

    /// The hand chosen on screen, or another part.
    func byHeartPassageChanged() {
        guard byHeart != nil else { return }
        if byHeartCard != nil { byHeartCard = nil }
        if byHeart?.hand != hand { byHeart?.choose(hand: hand); saveByHeart() }
        byHeartRun.news = nil
        coverBeforePlaying()
        feedback = openingHint
    }

    /// A time through was just saved like any run. The next begins by itself; a card comes when a part is known.
    func continueByHeart(after result: AttemptReport, spec: AttemptSpec) -> Bool {
        guard byHeart != nil else { return false }
        notation.outlineMeasure(nil)
        if case .stop(let why) = JustPlay.next(after: result, length: .bars(1), heardNotes: heardRun != nil) {
            byHeart?.stop()
            phase = .finished
            coverBeforePlaying()
            feedback = JustPlay.line(why)
            return true
        }
        guard let outcome = byHeart?.finish(result, today: Self.today) else { return false }
        byHeartRun.times += 1
        saveByHeart()
        if case .hid(let bars) = outcome.change { byHeartRun.justHidden = Set(bars) }
        if outcome.change.stops {
            phase = .finished
            feedback = ""
            byHeartCard = outcome
            UIAccessibility.post(notification: .announcement, argument: "\(outcome.title). \(outcome.detail)")
        } else if stoppingInTail {
            phase = .finished
            coverBeforePlaying()
            feedback = "Stopped. \(outcome.line)"
        } else {
            byHeartRun.news = outcome.line
            if spec.mode == .wait {
                start(silencing: false)
            } else {
                phase = .betweenTakes
                feedback = outcome.line
                checkRoundPause(HandsFreePause(now: ProcessInfo.processInfo.systemUptime), token: attemptToken, played: spec)
            }
        }
        return true
    }

    // MARK: Going to a part

    func byHeartGo(toPhrase i: Int) {
        guard !isBusy, let session = byHeart else { return }
        byHeart?.go(toPhrase: i)
        partChosen()
        if let same = session.plan.sameLine(phrase: i) { feedback = "\(same) \(feedback)" }
    }

    func byHeartGoToWhole() {
        guard !isBusy, let whole = byHeart?.plan.whole else { return }
        byHeart?.go(to: whole)
        partChosen()
    }

    /// The card's big button: the next part, starting at once.
    func byHeartGoOn() {
        guard !isBusy else { return }
        byHeart?.goOn()
        partChosen()
        startIfReady()
    }

    func byHeartOnceMore() {
        guard !isBusy, let part = byHeart?.part else { return }
        byHeart?.go(to: part)
        partChosen()
        startIfReady()
    }

    func closeByHeartCard() {
        guard byHeartCard != nil else { return }
        byHeartCard = nil
        byHeartChanged()
    }

    private func partChosen() {
        guard let part = byHeart?.part else { return }
        firstMeasure = part.range.lowerBound
        lastMeasure = part.range.upperBound
        passageChanged()
    }
    private func startIfReady() { if canStart && !drawingMusic { start() } }
}

// MARK: Scripted runs (the cloud build only)

extension PracticeViewModel {
    /// What on the screen gives the notes due away while they are in a hidden bar. Empty when nothing does. The music
    /// itself is checked in a browser (`tools/notation-test/by-heart.js`).
    private var byHeartLeaks: [String] {
        guard fromMemory else { return [] }
        var out: [String] = []
        if keyMarks.values.contains(.expected) || !keyHands.isEmpty { out.append("dots") }
        if keyMarks.values.contains(.shown) { out.append("shown keys") }
        if !keyLabels.isEmpty { out.append("key names") }
        if !handCues.isEmpty { out.append("hand hints") }
        if !drawnHands.parts.isEmpty { out.append("drawn hands") }
        if pedalCue != nil { out.append("pedal") }
        if harmonyHint != nil { out.append("chord box") }
        if feedback.contains("dot") || feedback.contains("The note") || feedback.hasPrefix("Not ") && feedback != ByHeartSession.wrongKeyLine { out.append("line: \(feedback)") }
        return out
    }

    /// `by-heart-learn` plays phrase 1 right until it is known, `by-heart-again` says what is saved after the app has been
    /// started again. `by-heart-slip`: a wrong key in a hidden bar. `by-heart-shown`: three of them, so the bar comes back.
    /// `by-heart-in-time`: on the beat. `by-heart-before`, `-half`, `-stuck` and `-known` stop at a moment for the pictures.
    func autoPlayByHeart(_ script: String) {
        guard let session = byHeart else { return }
        var leaks: Set<String> = [], hiddenTimes = 0, cameBack = false, hiddenEachTime: [[Int]] = [], lines: [String] = []
        func look() {
            leaks.formUnion(byHeartLeaks)
            if fromMemory { hiddenTimes += 1 }
            if byHeart?.shown.isEmpty == false { cameBack = true }
        }
        func result(_ extra: [String: Any] = [:]) {
            guard let now = byHeart else { return }
            let saved = app.songProgress(song.id)
            var fields: [String: Any] = ["script": script, "title": now.title, "line": now.progress.line(in: now.plan), "leaks": leaks.sorted(),
                                         "lookedWhileHidden": hiddenTimes > 0, "cameBack": cameBack, "hidden": now.hidden.sorted(), "attempts": saved.attempts,
                                         "steps": saved.completedSteps.count, "resultCard": showSummary, "phase": "\(phase)"]
            fields.merge(extra) { _, new in new }
            app.writeAutoPlayResult(fields)
        }
        /// One time through, `slips` wrong keys before the first note of a bar. Looks at the screen before every chord.
        func play(slips: [Int: Int] = [:], until stop: Int = .max, then: @escaping (PracticeViewModel) -> Void) {
            guard let now = wait else { return }
            hiddenEachTime.append((byHeart?.covered() ?? []).filter(session.part.bars.contains).sorted())
            lines.append(byHeartRun.line)
            var at = 0.2, slipped: Set<Int> = []
            let before = byHeartRun.times
            for group in now.groups {
                guard let bar = group.attacks.first?.measureIndex, bar < stop else { break }
                if let n = slips[bar], slipped.insert(bar).inserted {
                    let wrong = (group.pitches.max() ?? 60) + 1
                    for _ in 0..<n { press(wrong, at: at, hold: 0.08); at += 0.2 }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + at - 0.03) { look() }
                for p in group.pitches { press(p, at: at, hold: 0.12) }
                at += 0.22
            }
            if stop < .max { DispatchQueue.main.asyncAfter(deadline: .now() + at + 0.4) { [weak self] in if let self { then(self) } } }
            else { autoPlayWhen({ $0.byHeartRun.times > before && ($0.byHeartCard != nil || $0.phase == .playing) }, then: then) }
        }
        func learn(tries: Int = 8) {
            play { model in
                if model.byHeartCard == nil, tries > 1 { return learn(tries: tries - 1) }
                result(["hiddenEachTime": hiddenEachTime, "lines": lines, "card": model.byHeartCard?.title ?? "",
                        "next": model.byHeart?.nextTitle ?? "", "times": model.byHeartRun.times])
            }
        }
        let bars = session.part.bars
        switch script {
        case "by-heart-again":
            result(["goal": session.goal.isCheck ? "check" : "learn", "opening": feedback])
        case "by-heart-slip":
            hideAllMusic()
            start()
            play(slips: [bars[1]: 1]) { model in
                result(["said": model.feedback, "back": bars.filter { !(model.byHeart?.hidden.contains($0) ?? true) }])
                model.stopPressed()
            }
        case "by-heart-shown":
            hideAllMusic()
            start()
            play(slips: [bars[1]: ByHeartSession.wrongKeysToShow]) { model in
                result(["said": model.feedback, "back": bars.filter { !(model.byHeart?.hidden.contains($0) ?? true) }])
                model.stopPressed()
            }
        case "by-heart-in-time":
            // The whole phrase from memory on the beat: nothing gives it away in the count-in or later, and it is known.
            mode = .rhythm
            modeChanged()
            hideAllMusic()
            start()
            autoPlayRound()
            for i in 1...150 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.1) { look() } }
            autoPlayWhen({ $0.byHeartRun.times == 1 }) { model in result(["card": model.byHeartCard?.title ?? ""]) }
        case "by-heart-before":
            // As `by-heart-half`, held in the last bar that shows: the music and the keyboard must stand where they do there.
            start()
            play { _ in play { _ in play(until: bars[1]) { _ in result() } } }
        case "by-heart-half":
            // Twice right, so half of the phrase is hidden, then on into the first hidden bar.
            start()
            play { _ in play { model in
                let first = bars.first { model.byHeart?.hidden.contains($0) == true } ?? bars[0]
                play(until: first) { _ in result() }
            } }
        case "by-heart-stuck":
            // A hidden bar shown on the way.
            hideAllMusic()
            start()
            play(until: bars[min(2, bars.count - 1)]) { model in
                model.showThisBar()
                result(["said": model.feedback, "shownNow": !model.fromMemory])
            }
        case "by-heart-known":
            hideAllMusic()
            start()
            learn()
        default:
            start()
            learn()
        }
    }
}
