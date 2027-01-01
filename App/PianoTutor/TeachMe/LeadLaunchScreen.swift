import SwiftUI
import PianoCore

/// A lesson opened by `-uiScreen lead:<song>` for the cloud build's pictures and scripted lessons. No effect in normal use.
/// `lead:own` is a song made from chords, the making page's own example.
///
/// `lead:<song>` opens the lesson the big button opens; `@2` lesson 2, `@2.3` its third part. `@next` opens it on the day
/// after a made-up learner's first lesson (`@next.weakLeft`: another learner of `LeadLearner`), `@first` shows the song's
/// page before the first lesson, `@song` its page then, `@ways` the same with "More ways to practise" open, `@lessons` all the lessons with the parts of the first,
/// `@moves` the same page with "How the hands move" open,
/// `@songs` the Songs page.
struct LeadLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String
    @State private var song: SongEntry?
    @State private var plan: LeadPlan?

    private var bits: [String] { page.split(separator: "@").map(String.init) }
    private var what: [String] { (bits.count > 1 ? bits[1] : "").split(separator: ".").map(String.init) }

    var body: some View {
        if let song, let plan {
            if what.first == "songs" { SongsView() } else {
                NavigationStack {
                    switch what.first {
                    case "first", "song", "ways": SongDetailView(song: song)
                    case "lessons": TeachMePage(song: song, unfolded: plan.lessons.first?.id)
                    case "moves": TeachMePage(song: song, showsMoves: true)
                    default: PracticeView(app: app, song: song, lead: opening(plan))
                    }
                }
            }
        } else {
            Color.paper.task { await prepare() }
        }
    }

    private func opening(_ plan: LeadPlan) -> LeadOpening {
        guard let n = what.first.flatMap({ Int($0) }), let lesson = plan.lessons.first(where: { $0.number == n }) else { return LeadOpening(plan: plan) }
        let part = what.count > 1 ? (Int(what[1]) ?? 1) - 1 : 0
        return LeadOpening(plan: plan, lesson: lesson.id, part: lesson.items.indices.contains(part) && part > 0 ? lesson.items[part].id : nil)
    }

    private func prepare() async {
        let id = bits.first ?? ""
        let found = id == "own" ? app.finishChordSong("example", sheet: .example, way: .broken).flatMap { app.song($0) } : app.song(id)
        guard let found, let made = await LeadPlans.plan(for: found, handSize: app.progress.settings.handSize) else { return }
        // `lead-again` goes on from what the run before it saved.
        if LaunchScreen.autoPlay?.hasPrefix("lead-again") != true {
            var p = app.progress
            p.lead[found.id] = nil; p.teachMe[found.id] = nil; p.songs[found.id] = nil
            if let name = what.first, Int(name) == nil, name != "first" {
                let trial = LeadTrial(found, plan: made, what.count > 1 ? LeadLearner.Kind(rawValue: what[1]) ?? .right : .right, mostDays: 1, lessonsADay: 1)
                p.lead[found.id] = trial.progress
                var saved = SongProgress(songId: found.id)
                saved.completedSteps = trial.done
                saved.lastPracticed = Date().addingTimeInterval(-86_400)
                p.songs[found.id] = saved
                // Its cards were seen too.
                var teach = TeachProgress()
                for lesson in made.lessons where Set(lesson.items.compactMap(\.songStep)).isSubset(of: trial.done) { teach.done.formUnion(lesson.items.filter { !$0.isPlayed }.map(\.id)) }
                p.teachMe[found.id] = teach
            }
            app.progress = p
        }
        UserDefaults.standard.set(what.first == "ways", forKey: "moreWaysOpen")
        song = found
        plan = made
    }
}

// MARK: Scripted lessons

extension PracticeViewModel {
    /// `lead-right`: every note right. `lead-slip`: a wrong key in bar 3 the first two times it is played in Wait for me.
    /// `lead-left`: a wrong note in bar 4 every time, so that it is left for tomorrow. `lead-again`: what comes after the
    /// app was closed and opened again. `lead-fast`: bar 4 wrong the first time with the beat, then right, so that the one
    /// faster try comes. Then where to stop and which time: `lead-slip-spot-1`; without it, the lesson's end.
    /// Used only by the cloud build, which checks what each lesson asked and saved.
    func autoPlayLead(_ script: String) { LeadRobot(self, script).tick() }

    /// What can be stopped at, as of now.
    fileprivate func leadMoments(pressed: Int) -> Set<String> {
        guard let look = leadLook, !drawingMusic else { return [] }
        var out: Set<String> = []
        switch look.stage {
        case .card:
            if case .memory? = look.over { out.insert("memory") } else { out.insert("card") }
        case .mine: if phase == .demo { out.insert("mine") }
        case .wait:
            out.insert("wait")
            if mode == .rhythm { out.insert("beat") }
            if hand == .both { out.insert("both") }
            if !look.cells.isEmpty { out.insert("less") }
            if let t = leadTurn {
                if t.ask.place != nil { out.insert("spot") }
                if t.ask.isOnlyATry { out.insert("faster") }
                if [.hand, .oneBar, .slower, .noBeat, .chord, .lessHand, .half].contains(t.ask.kind) { out.insert("easier") }
            }
        case .yours:
            if leadRun.hold != nil { out.insert("find") }
            if phase == .playing, mode == .wait, pressed >= 4 { out.insert("run") }
            if phase == .playing, mode == .rhythm { out.insert("time") }
        case .free: out.insert("free")
        case .stopped: out.insert("stopped")
        case .end: out.insert("end")
        }
        return out
    }
}

/// Plays a lesson through the same path as a real piano, looking at the screen four or five times a second.
final class LeadRobot {
    private weak var model: PracticeViewModel?
    private let script: String, who: String, stop: String, nth: Int
    private var token = -1, turns = -1, stage: LeadStage?, ticks = 0, pressed = 0, slipped = false, slips = 0, beatSlips = 0, met = 0, metIn = -1
    private var asked: [String] = [], leaks: Set<String> = [], hidden = false

    init(_ model: PracticeViewModel, _ script: String) {
        self.model = model; self.script = script
        let bits = script.split(separator: "-").map(String.init)
        who = bits.count > 1 ? bits[1] : "right"
        stop = bits.count > 2 ? bits[2] : who == "again" ? "any" : "end"
        nth = bits.count > 3 ? Int(bits[3]) ?? 1 : 1
        slips = who == "slip" ? 2 : who == "left" ? 999 : 0
        beatSlips = who == "left" ? 999 : who == "fast" ? 1 : 0
    }
    private var badBar: Int { who == "left" || who == "fast" ? 3 : 2 }

    /// One look and one move, for the scripted whole lesson (`WholeRobot`), which says itself where to stop.
    func play() {
        guard let m = model, let look = m.leadLook else { return }
        if token != m.leadRun.token || stage != look.stage { ticks = 0; pressed = 0; stage = look.stage }
        if token != m.leadRun.token { token = m.leadRun.token; slipped = false }
        watch(m)
        ticks += 1
        act(m, look)
    }
    var foundLeaks: [String] { leaks.sorted() }

    func tick() {
        guard let m = model, let look = m.leadLook else { return }
        if token != m.leadRun.token || stage != look.stage { ticks = 0; pressed = 0; stage = look.stage }
        if token != m.leadRun.token {
            token = m.leadRun.token; slipped = false
        }
        // Each thing the lesson asked for, the same twice running too.
        if let done = m.lead?.log.count, done != turns {
            turns = done
            if let t = m.leadTurn { asked.append("\(t.ask.kind.rawValue) \(t.ask.first + 1)-\(t.ask.last + 1) \(t.ask.hand.rawValue) \(t.ask.mode.rawValue) \(t.ask.percent)") }
        }
        watch(m)
        let moments = m.leadMoments(pressed: pressed)
        if moments.contains(stop) || stop == "any" && !moments.isEmpty {
            if metIn != token { metIn = token; met += 1 }
            // A moment later, so that a picture has it whole; before a turn, when the last one's marks have gone.
            let waits = look.stage == .wait || look.stage == .free
            if met >= nth {
                if ticks >= (waits ? 14 : stop == "mine" || stop == "time" ? 8 : 3) { return write(m, look) }
                if waits {
                    ticks += 1
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { self.tick() }
                    return
                }
            }
        }
        ticks += 1
        act(m, look)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { self.tick() }
    }

    private func act(_ m: PracticeViewModel, _ look: LeadLook) {
        guard !m.drawingMusic else { return }
        switch look.stage {
        // "From memory" is answered by the card itself (`TeachTurnView`) and goes on by itself.
        case .card: if case .card? = look.over, ticks >= 6, ticks % 6 == 0 { m.leadGoOn() }
        // The app's turns are cut short, except where a picture of one is wanted.
        case .mine: if stop != "mine", m.phase == .demo, ticks > 3 { m.leadYourTurnTapped() }
        case .wait:
            guard ticks % 6 == 4 else { return }
            for key in m.leadRun.opening.sorted() { m.press(key, at: 0, hold: 0.1) }
            pressed += 1
        case .yours:
            if let hold = m.leadRun.hold {
                if ticks % 4 == 2, !hold.isFinished { for key in hold.wanted { m.press(key.midi, at: 0, hold: 0.3) } }
            } else if m.mode == .wait {
                guard m.phase == .playing, !m.keysNow.isEmpty else { return }
                if m.dueBar == badBar, !slipped, slips > 0, m.hand != .right {
                    slipped = true; slips -= 1
                    m.press((m.keysNow.max() ?? 60) + 1, at: 0, hold: 0.08)
                } else {
                    for key in m.keysNow.sorted() { m.press(key, at: 0, hold: 0.1) }
                    pressed += 1
                }
            } else if pressed == 0, m.phase.isRunning {
                pressed = 1
                let slips = beatSlips > 0 && m.hand != .right
                if slips { beatSlips -= 1 }
                m.autoPlayRound(wrongIn: slips ? badBar : nil)
            }
        case .free: if ticks >= 6, ticks % 6 == 0 { m.leadGoOn() }
        case .stopped, .end: break
        }
    }

    /// Where the lesson shows less, nothing else on the screen may give the keys away.
    private func watch(_ m: PracticeViewModel) {
        guard m.phase == .playing || m.leadStage == .wait, let less = m.leadLess(in: m.dueBar) else { return }
        for hand in less.bare.union(less.gone) {
            hidden = true
            if m.keysNow.contains(where: { m.keyMarks[$0] == .expected && m.keyHands[$0] == hand }) { leaks.insert("dots") }
        }
        for hand in less.gone where m.drawnHands.parts.contains(where: { $0.hand == hand }) || m.handCues.contains(where: { $0.hand == hand }) { leaks.insert("hands") }
    }

    private func write(_ m: PracticeViewModel, _ look: LeadLook) {
        let saved = m.app.songProgress(m.song.id), lead = m.app.progress.lead[m.song.id]
        var rest = ""
        if case .end(let end)? = look.over { rest = end.rest ?? "" }
        m.app.writeAutoPlayResult([
            "script": script, "stage": "\(look.stage)", "title": look.title, "under": look.under, "line": look.line, "why": look.why,
            "asked": asked, "cells": look.cells.map { "\($0.bars): \($0.words)" }, "lookedWhileHidden": hidden, "leaks": leaks.sorted(),
            "rest": rest, "bestPercent": saved.bestFullTempoPercent, "recordings": m.app.traceStore.files(songId: m.song.id).count,
            "completedSteps": saved.completedSteps.sorted(), "attempts": saved.attempts, "songsSaved": m.app.progress.songs.count,
            "teachDone": (m.app.progress.teachMe[m.song.id]?.done ?? []).sorted(), "left": (lead?.left ?? []).map { "\($0.bars.lowerBound + 1)-\($0.bars.upperBound + 1)" },
            "lesson": m.lead?.lesson.number ?? 0, "resultCard": m.showSummary])
    }
}
