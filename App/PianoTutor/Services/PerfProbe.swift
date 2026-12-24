import Foundation
import Combine
import UIKit
import os
import PianoCore

// Speed measurements (docs/UX-PLAN.md, Phase 0).
//
// 1. Timing points for Instruments, in every build: subsystem "PianoTutor", category "Performance".
//    They cost next to nothing when nothing is recording, and add no other work to the per-note path.
//    - ScoreDraw: the score is sent to the page, until the page reports it drawn and shown ("loaded").
//    - KeyToScreen: a key press to the score update (the JavaScript call finishing). It begins when the call is sent,
//      carrying the key's age since its MIDI time stamp. Outside a performance run it ends as the call is sent.
//    - StartToFirstNote: Start, until the first note to play is shown.
// 2. A performance run, only with the launch argument `-perfRun` (the cloud build's speed check). See `PerfProbe`.

enum PerfSignpost {
    static let signposter = OSSignposter(subsystem: "PianoTutor", category: "Performance")

    /// Times the repaint a key press causes. Returns what to run when the page has finished it, only in a performance run.
    static func keyRepaint(stampUs: Int64) -> (() -> Void)? {
        let state = signposter.beginInterval("KeyToScreen", id: signposter.makeSignpostID(), "key age \(Clock.nowUs - stampUs) us")
        guard let probe = PerfProbe.shared else {
            signposter.endInterval("KeyToScreen", state)
            return nil
        }
        return {
            PerfSignpost.signposter.endInterval("KeyToScreen", state)
            probe.keyRepainted(stampUs: stampUs)
        }
    }
}

/// Score sent to the page, until the page reports it drawn.
struct ScoreDrawSignpost {
    private let state = PerfSignpost.signposter.beginInterval("ScoreDraw", id: PerfSignpost.signposter.makeSignpostID())
    private let startedUs = Clock.nowUs

    init() {}

    func drawn() {
        PerfSignpost.signposter.endInterval("ScoreDraw", state)
        PerfProbe.shared?.scoreDrawn(afterUs: Clock.nowUs - startedUs)
    }

    func failed(_ message: String) {
        PerfSignpost.signposter.endInterval("ScoreDraw", state, "failed")
        PerfProbe.shared?.failed("The score could not be drawn: \(message)")
    }
}

/// Start, until the first note to play is shown.
struct FirstNoteSignpost {
    private var state: OSSignpostIntervalState?
    private var startedUs: Int64 = 0

    var isOpen: Bool { state != nil }

    mutating func begin() {
        if let state { PerfSignpost.signposter.endInterval("StartToFirstNote", state, "no note shown") }
        state = PerfSignpost.signposter.beginInterval("StartToFirstNote", id: PerfSignpost.signposter.makeSignpostID())
        startedUs = Clock.nowUs
    }

    /// The first notes are being shown. Returns what to run when the page has shown them, only in a performance run.
    mutating func noteShown() -> (() -> Void)? {
        guard let open = state else { return nil }
        state = nil
        let started = startedUs
        guard let probe = PerfProbe.shared else {
            PerfSignpost.signposter.endInterval("StartToFirstNote", open)
            return nil
        }
        return {
            PerfSignpost.signposter.endInterval("StartToFirstNote", open)
            probe.firstNoteShown(afterUs: Clock.nowUs - started)
        }
    }
}

/// The cloud build's speed check. Exists only when the app is launched with `-perfRun` (together with
/// `-uiScreen practice:<song> -uiHandGuide full`); in normal use `shared` is nil and nothing here runs.
///
/// Once the score is drawn it plays the opening of the piece, both hands, In time at full speed, through the same path
/// real MIDI uses: each key is time-stamped off the main thread, as Core MIDI stamps it, then handed to
/// `MIDIManager.deliver` on the main thread, the same code real MIDI input runs. It records the score draw time,
/// each key's time from its stamp to the score update (the JavaScript call finishing), and frame gaps over 50 ms
/// on the main thread, then writes `Documents/perf-result.json`.
final class PerfProbe: NSObject {
    static let shared: PerfProbe? = LaunchScreen.perfRun ? PerfProbe() : nil

    /// The run plays the first measures that last at least this long, so it scrolls through several lines.
    static let passageSeconds = 40.0
    /// A gap between frames longer than this is a stutter a learner would notice.
    static let stutterMs = 50.0

    static var resultURL: URL {
        (FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("perf-result.json")
    }

    private weak var model: PracticeViewModel?
    private var drawUs: Int64?
    private var startToFirstNoteUs: Int64?
    private var firstNoteDueUs: Int64?
    private var latenciesUs: [Int64] = []
    private var keysSent = 0
    private var displayLink: CADisplayLink?
    private var lastFrame: CFTimeInterval = 0
    private var frames = 0
    private var gapsMs: [Double] = []
    private var longestGapMs = 0.0
    private var windowEndUs = Int64.max
    private var phaseWatch: AnyCancellable?
    private var started = false
    private var finished = false

    private override init() {
        super.init()
        try? FileManager.default.removeItem(at: PerfProbe.resultURL)
    }

    // MARK: Set up

    /// The practice screen has appeared. Chooses the passage and the mode; the run starts once the score is drawn.
    func attach(_ model: PracticeViewModel) {
        guard self.model == nil else { return }
        self.model = model
        let score = model.score
        var last = 0
        while last < score.measures.count - 1,
              Double(score.timeline(passage: score.passage(measures: 0, last)).totalUs) < PerfProbe.passageSeconds * 1_000_000 {
            last += 1
        }
        model.step = nil
        model.hand = .both
        model.mode = .rhythm
        model.tempoPercent = 100
        model.firstMeasure = 0
        model.lastMeasure = last
        model.passageChanged()
        if drawUs != nil { scheduleRun() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 180) { [weak self] in self?.failed("The run did not finish within 180 seconds.") }
    }

    func scoreDrawn(afterUs us: Int64) {
        guard drawUs == nil else { return }
        drawUs = us
        if model != nil { scheduleRun() }
    }

    private func scheduleRun() {
        // Like a learner: the screen settles after the changes above before Start is pressed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.beginRun() }
    }

    // MARK: The run

    private struct Key: Sendable { let atUs: Int64; let pitch: Int; let on: Bool }

    private func beginRun() {
        guard let model, !started, !finished else { return }
        // Start waits while the music is drawn again (audit finding 4): so does the run, or its keys would go unheard.
        if model.drawingMusic {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.beginRun() }
            return
        }
        started = true
        model.start()
        let startUs = model.startUs
        let timeline = model.score.timeline(passage: model.score.passage(measures: model.firstMeasure, model.lastMeasure),
                                            tempoPercent: model.tempoPercent)
        let attacks = timeline.attacks(for: model.hand)
        var keys: [Key] = []
        for a in attacks {
            keys.append(Key(atUs: startUs + a.timeUs, pitch: a.midi, on: true))
            keys.append(Key(atUs: startUs + a.timeUs + max(80_000, a.durationUs * 9 / 10), pitch: a.midi, on: false))
        }
        // A release before a press at the same moment, as fingers do.
        keys.sort { $0.atUs != $1.atUs ? $0.atUs < $1.atUs : (!$0.on && $1.on) }
        keysSent = attacks.count
        firstNoteDueUs = attacks.map(\.timeUs).min().map { startUs + $0 - Clock.nowUs }
        // Stutters count from Start (count-in included) until just after the music ends, before the grade is worked out.
        windowEndUs = startUs + timeline.totalUs + 250_000

        phaseWatch = model.$phase.sink { [weak self] phase in
            guard phase == .finished else { return }
            DispatchQueue.main.async { self?.runFinished() }
        }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
        play(keys, into: model.app.midi)
    }

    /// A stand-in for the Core MIDI thread: waits for each key's moment, stamps it, and hands it to the main thread,
    /// where `MIDIManager.deliver` runs the same code real MIDI input runs.
    private func play(_ keys: [Key], into midi: MIDIManager) {
        let thread = Thread {
            for key in keys {
                while true {
                    let wait = key.atUs - Clock.nowUs
                    if wait <= 0 { break }
                    usleep(useconds_t(min(wait, 200_000)))
                }
                let stamp = Clock.nowUs
                guard let message = MIDIDecoder.decode(status: key.on ? 0x90 : 0x80, data1: UInt8(clamping: key.pitch), data2: key.on ? 80 : 0) else { continue }
                DispatchQueue.main.async { midi.deliver(message, timeUs: stamp) }
            }
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        defer { lastFrame = now }
        guard lastFrame > 0, Clock.nowUs <= windowEndUs else { return }
        frames += 1
        let gap = (now - lastFrame) * 1000
        longestGapMs = max(longestGapMs, gap)
        if gap > PerfProbe.stutterMs { gapsMs.append(gap) }
    }

    func keyRepainted(stampUs: Int64) {
        guard started, !finished else { return }
        latenciesUs.append(Clock.nowUs - stampUs)
    }

    func firstNoteShown(afterUs us: Int64) {
        guard started, !finished, startToFirstNoteUs == nil else { return }
        startToFirstNoteUs = us
    }

    // MARK: Results

    func failed(_ reason: String) {
        finish(error: reason)
    }

    private func runFinished() {
        finish(error: nil)
    }

    private static func ms(_ us: Int64) -> Double { (Double(us) / 10).rounded() / 100 }
    private static func ms(_ value: Double) -> Double { (value * 100).rounded() / 100 }

    private func finish(error: String?) {
        guard !finished else { return }
        finished = true
        displayLink?.invalidate()
        displayLink = nil
        phaseWatch = nil
        let sorted = latenciesUs.sorted()
        func percentile(_ p: Double) -> Double? {
            guard !sorted.isEmpty else { return nil }
            let rank = Int((p * Double(sorted.count)).rounded(.up))
            return PerfProbe.ms(sorted[min(max(rank, 1), sorted.count) - 1])
        }
        var fields: [String: Any] = [:]
        fields["system"] = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        fields["device"] = UIDevice.current.model
        if let model {
            fields["song"] = model.song.id
            fields["mode"] = model.mode.rawValue
            fields["hand"] = model.hand.rawValue
            fields["tempoPercent"] = model.tempoPercent
            fields["handGuide"] = model.app.progress.settings.handGuide.rawValue
            fields["firstMeasure"] = model.firstMeasure
            fields["lastMeasure"] = model.lastMeasure
        }
        fields["keysSent"] = started ? keysSent : 0
        fields["keyToScreenMs"] = latenciesUs.map { PerfProbe.ms($0) }
        fields["frames"] = frames
        fields["stutters50"] = gapsMs.count
        fields["frameGapsOver50Ms"] = gapsMs.map { PerfProbe.ms($0) }
        fields["longestFrameGapMs"] = PerfProbe.ms(longestGapMs)
        if let drawUs { fields["drawMs"] = PerfProbe.ms(drawUs) }
        // The part of drawMs after the score was drawn, until the page had shown it.
        if let shown = model?.notation.lastDrawing?["shownMs"] as? Int { fields["shownMs"] = shown }
        if let startToFirstNoteUs { fields["startToFirstNoteMs"] = PerfProbe.ms(startToFirstNoteUs) }
        if let firstNoteDueUs { fields["firstNoteDueMs"] = PerfProbe.ms(firstNoteDueUs) }
        if let p50 = percentile(0.5) { fields["keyToScreenP50Ms"] = p50 }
        if let p95 = percentile(0.95) { fields["keyToScreenP95Ms"] = p95 }
        if let longest = sorted.last { fields["keyToScreenMaxMs"] = PerfProbe.ms(longest) }
        if let report = model?.report {
            fields["result"] = report.result.rawValue
            fields["matched"] = report.matchedCount
            fields["scored"] = report.scoredCount
        }
        if let error { fields["error"] = error }
        guard let data = try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys, .prettyPrinted]) else { return }
        try? data.write(to: PerfProbe.resultURL, options: .atomic)
    }
}
