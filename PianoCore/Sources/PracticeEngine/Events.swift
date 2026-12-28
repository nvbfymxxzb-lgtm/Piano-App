import Foundation
import MusicModel

/// Where an event came from. `midi` means a MIDI input whose route (USB or Bluetooth) was not identified.
public enum InputSource: String, Codable, Sendable { case bleMidi, usbMidi, midi, virtual, replay, screen }
public enum EventType: String, Codable, Sendable {
    case noteOn, noteOff, pedal, allNotesOff, disconnect, reconnect
    /// The learner tapped the music. `timeUs` is the passage time the run resumed from (the start of a measure), not the moment of the tap.
    case seek
}

/// One thing the learner did, with its time in microseconds from the start of the passage.
public struct PerformanceEvent: Codable, Hashable, Sendable {
    public var seq: Int64
    public var type: EventType
    public var pitch: Int?
    public var velocity: Int?
    public var channel: Int?
    public var pedalValue: Int?
    public var timeUs: Int64
    public var source: InputSource

    public init(seq: Int64, type: EventType, pitch: Int? = nil, velocity: Int? = nil, channel: Int? = nil,
                pedalValue: Int? = nil, timeUs: Int64, source: InputSource = .replay) {
        self.seq = seq; self.type = type; self.pitch = pitch; self.velocity = velocity; self.channel = channel
        self.pedalValue = pedalValue; self.timeUs = timeUs; self.source = source
    }

    public static func noteOn(_ pitch: Int, at timeUs: Int64, velocity: Int = 80, seq: Int64 = 0) -> PerformanceEvent {
        PerformanceEvent(seq: seq, type: .noteOn, pitch: pitch, velocity: velocity, timeUs: timeUs)
    }
    public static func noteOff(_ pitch: Int, at timeUs: Int64, seq: Int64 = 0) -> PerformanceEvent {
        PerformanceEvent(seq: seq, type: .noteOff, pitch: pitch, velocity: 0, timeUs: timeUs)
    }
}

/// Turns raw MIDI 1.0 messages into the app's events.
public enum MIDIDecoder {
    public struct Message: Equatable, Sendable {
        public var type: EventType
        public var pitch: Int?
        public var velocity: Int?
        public var channel: Int
        public var pedalValue: Int?
    }

    /// Decodes one channel message. Returns nil for messages the app ignores.
    public static func decode(status: UInt8, data1: UInt8, data2: UInt8) -> Message? {
        let kind = status & 0xF0
        let channel = Int(status & 0x0F) + 1
        switch kind {
        case 0x90:
            // A note-on with velocity 0 means note-off.
            if data2 == 0 { return Message(type: .noteOff, pitch: Int(data1), velocity: 0, channel: channel) }
            return Message(type: .noteOn, pitch: Int(data1), velocity: Int(data2), channel: channel)
        case 0x80:
            return Message(type: .noteOff, pitch: Int(data1), velocity: Int(data2), channel: channel)
        case 0xB0:
            if data1 == 64 { return Message(type: .pedal, channel: channel, pedalValue: Int(data2)) }
            if data1 == 120 || data1 == 123 { return Message(type: .allNotesOff, channel: channel) }
            return nil
        default:
            return nil
        }
    }

    /// Decodes a Universal MIDI Packet word that carries a MIDI 1.0 channel message (message type 2).
    public static func decode(umpWord word: UInt32) -> Message? {
        guard (word >> 28) & 0xF == 0x2 else { return nil }
        return decode(status: UInt8((word >> 16) & 0xFF), data1: UInt8((word >> 8) & 0x7F), data2: UInt8(word & 0x7F))
    }
}

/// Keeps track of which keys and pedal are down.
public struct ActiveNotes: Sendable {
    public private(set) var held: Set<Int> = []
    public private(set) var pedalDown = false
    public init() {}

    public mutating func apply(_ e: PerformanceEvent) {
        switch e.type {
        case .noteOn: if let p = e.pitch { held.insert(p) }
        case .noteOff: if let p = e.pitch { held.remove(p) }
        case .pedal: pedalDown = (e.pedalValue ?? 0) >= 64
        case .allNotesOff, .disconnect: held.removeAll(); pedalDown = false
        case .reconnect, .seek: break
        }
    }
}

public enum PracticeMode: String, Codable, Sendable, CaseIterable { case wait, rhythm }

/// Everything needed to grade a recording again exactly as it was graded live.
///
/// Version 2 (November 15, 2026) adds the effective grading settings, the help level, a snapshot of the song's notes with
/// its identity hash, and the original result with its hash. Version-1 recordings still load; replaying them uses today's
/// default settings and the current song, and says so.
///
/// Version 3 (17 December 2026, audit finding 11) saves the song's notes once per song version, beside the recordings
/// (`TraceStore`), instead of in every recording: a saved version-3 file has `scoreHash` and no `scoreSnapshot`, and
/// `TraceStore.load` puts the shared copy back before replaying. Version-2 files, with their own copy, load as before.
public struct TraceHeader: Codable, Hashable, Sendable {
    public static let currentVersion = 3
    public var traceVersion = TraceHeader.currentVersion
    public var evaluatorVersion = Evaluator.version
    public var toleranceVersion = Tolerances.version
    public var songId: String
    public var passage: Passage
    public var hand: HandSelection
    public var mode: PracticeMode
    public var tempoPercent: Int
    public var calibrationOffsetUs: Int64
    public var inputName: String
    /// The full grading settings in force (chord strictness, windows, hint threshold, calibration).
    public var tolerances: Tolerances?
    public var helpLevel: String?
    /// The song as it was when this was recorded, so later edits or a missing imported song cannot change the replay.
    /// In memory it is always here when the run had a song; a saved version-3 file leaves it out and names it by `scoreHash`.
    public var scoreSnapshot: Score?
    public var scoreHash: String?
    public var originalResult: AttemptResult?
    public var originalReportHash: String?
    /// The input route the events came from.
    public var source: InputSource?
    /// The musical intent the technique figures were measured against (melody hand, touch, dynamics).
    public var intent: MusicalIntent?
    /// For a run of an easier version: the notes it kept (`ScoreNote.id`, sorted). The rest were shown but not graded.
    /// Nil (and absent from the file) for every ordinary run.
    public var keptNoteIds: [String]?

    public init(songId: String, passage: Passage, hand: HandSelection, mode: PracticeMode, tempoPercent: Int,
                calibrationOffsetUs: Int64 = 0, inputName: String = "", tolerances: Tolerances? = nil, helpLevel: String? = nil,
                score: Score? = nil, originalReport: AttemptReport? = nil, source: InputSource? = nil,
                intent: MusicalIntent? = nil, keptNoteIds: [String]? = nil) {
        self.songId = songId; self.passage = passage; self.hand = hand; self.mode = mode
        self.tempoPercent = tempoPercent; self.inputName = inputName
        self.calibrationOffsetUs = tolerances?.calibrationOffsetUs ?? calibrationOffsetUs
        self.tolerances = tolerances; self.helpLevel = helpLevel
        self.scoreSnapshot = score; self.scoreHash = score.map(Replay.hash)
        self.originalResult = originalReport?.result; self.originalReportHash = originalReport.map(Replay.hash)
        self.source = source; self.intent = intent; self.keptNoteIds = keptNoteIds
    }
}

/// A recorded performance that can be replayed through the grader to get the same result again.
public struct PerformanceTrace: Hashable, Sendable {
    public var header: TraceHeader
    public var events: [PerformanceEvent]

    public init(header: TraceHeader, events: [PerformanceEvent]) { self.header = header; self.events = events }

    static var encoder: JSONEncoder { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; return e }

    /// One JSON object per line: the header first, then each event.
    public func jsonLines() throws -> String {
        var lines = [String(decoding: try PerformanceTrace.encoder.encode(header), as: UTF8.self)]
        for e in events { lines.append(String(decoding: try PerformanceTrace.encoder.encode(e), as: UTF8.self)) }
        return lines.joined(separator: "\n") + "\n"
    }

    public init(jsonLines text: String) throws {
        let lines = text.split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard let first = lines.first else { throw CocoaError(.fileReadCorruptFile) }
        let d = JSONDecoder()
        header = try d.decode(TraceHeader.self, from: Data(first.utf8))
        events = try lines.dropFirst().map { try d.decode(PerformanceEvent.self, from: Data($0.utf8)) }
    }
}

/// Everything a recording is made from, gathered at the end of a run without any of the costly work (hashing the song and
/// the result, encoding, writing). `make()` does that work later, off the main thread (audit finding 11).
public struct TraceDraft: Sendable {
    public let songId: String
    public let passage: Passage
    public let hand: HandSelection
    public let mode: PracticeMode
    public let tempoPercent: Int
    public let inputName: String
    public let tolerances: Tolerances?
    public let helpLevel: String?
    public let score: Score?
    public let report: AttemptReport?
    public let source: InputSource?
    public let intent: MusicalIntent?
    public let keptNoteIds: [String]?
    public let events: [PerformanceEvent]

    public init(songId: String, passage: Passage, hand: HandSelection, mode: PracticeMode, tempoPercent: Int, inputName: String = "",
                tolerances: Tolerances? = nil, helpLevel: String? = nil, score: Score? = nil, originalReport: AttemptReport? = nil,
                source: InputSource? = nil, intent: MusicalIntent? = nil, keptNoteIds: [String]? = nil, events: [PerformanceEvent]) {
        self.songId = songId; self.passage = passage; self.hand = hand; self.mode = mode; self.tempoPercent = tempoPercent
        self.inputName = inputName; self.tolerances = tolerances; self.helpLevel = helpLevel; self.score = score
        self.report = originalReport; self.source = source; self.intent = intent; self.keptNoteIds = keptNoteIds; self.events = events
    }

    /// The recording, exactly as `PerformanceTrace(header: TraceHeader(...), events:)` with the same values makes it.
    public func make() -> PerformanceTrace {
        PerformanceTrace(header: TraceHeader(songId: songId, passage: passage, hand: hand, mode: mode, tempoPercent: tempoPercent,
                                             inputName: inputName, tolerances: tolerances, helpLevel: helpLevel, score: score,
                                             originalReport: report, source: source, intent: intent, keptNoteIds: keptNoteIds),
                         events: events)
    }
}

/// Grades a recording again. By default it uses exactly what was recorded; anything else is a labelled experiment.
public enum Replay {
    public struct Outcome: Sendable {
        public let report: AttemptReport
        /// True when the recording's own snapshot of the song was used.
        public let usedRecordedScore: Bool
        /// True when the recording's own grading settings were used.
        public let usedRecordedSettings: Bool
        /// True when settings were overridden on purpose: not a reproduction of the original.
        public let isExperiment: Bool
        /// Whether the result matches the original exactly. Nil for experiments or when no original was recorded.
        public let matchesOriginal: Bool?
        /// Plain statements of anything that makes this replay less than exact.
        public let limitations: [String]
    }

    /// FNV-1a over a canonical JSON encoding: a stable identity for scores and reports across runs and machines.
    public static func hash<T: Encodable>(_ value: T) -> String {
        guard let data = try? canonical(value) else { return "unencodable" }
        return hash(bytes: data)
    }

    /// The canonical encoding `hash` is taken over (JSON with sorted keys).
    public static func canonical<T: Encodable>(_ value: T) throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        return try e.encode(value)
    }

    /// FNV-1a over these bytes: `hash(bytes: canonical(x)) == hash(x)`.
    public static func hash(bytes data: Data) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in data { h ^= UInt64(byte); h = h &* 0x0000_0100_0000_01B3 }
        return String(format: "%016llx", h)
    }

    /// Nil when there is nothing to grade against: no snapshot in the recording and no song supplied.
    public static func run(_ trace: PerformanceTrace, fallbackScore: Score?, overrides: Tolerances? = nil) -> Outcome? {
        let h = trace.header
        var limits: [String] = []
        guard let score = h.scoreSnapshot ?? fallbackScore else { return nil }
        // A saved version-3 recording names its notes by hash: the current song is the recorded one when the hashes agree.
        let sameAsRecorded = h.scoreSnapshot != nil || (h.scoreHash != nil && hash(score) == h.scoreHash)
        if !sameAsRecorded {
            limits.append(h.scoreHash == nil
                ? "This recording has no copy of the notes, so it was graded against the current version of the song."
                : "This recording's copy of the notes could not be found, so it was graded against the current version of the song.")
        }
        var tolerances: Tolerances
        if let overrides { tolerances = overrides }
        else if let recorded = h.tolerances { tolerances = recorded }
        else {
            tolerances = Tolerances(); tolerances.calibrationOffsetUs = h.calibrationOffsetUs
            limits.append("This recording does not store its grading settings, so today's defaults were used (only the timing correction was recorded).")
        }
        // The pass rule of the recording's own grader version applies, so an old run keeps its grade.
        var timeline = score.timeline(passage: h.passage, tempoPercent: h.tempoPercent)
        if let kept = h.keptNoteIds { timeline = timeline.keeping(noteIds: Set(kept)) }
        let report: AttemptReport
        if h.mode == .wait {
            var session = WaitModeSession(timeline: timeline, hand: h.hand, tolerances: tolerances, grader: h.evaluatorVersion)
            for e in trace.events { _ = session.handle(e) }
            report = session.report(grader: h.evaluatorVersion)
        } else {
            report = RhythmEvaluator.evaluate(timeline: timeline, hand: h.hand, events: trace.events, tolerances: tolerances,
                                              grader: h.evaluatorVersion)
        }
        let matches: Bool? = (overrides == nil && h.originalReportHash != nil) ? (hash(report) == h.originalReportHash) : nil
        return Outcome(report: report, usedRecordedScore: sameAsRecorded, usedRecordedSettings: overrides == nil && h.tolerances != nil,
                       isExperiment: overrides != nil, matchesOriginal: matches, limitations: limits)
    }
}

/// A MIDI endpoint as the app sees it. `id` is Core MIDI's unique ID, which survives renaming and reconnection.
public struct MIDIEndpointInfo: Hashable, Codable, Sendable {
    public var id: Int32
    public var name: String
    /// The driver that owns the endpoint, used only to say which route it is.
    public var driver: String
    public init(id: Int32, name: String, driver: String) { self.id = id; self.name = name; self.driver = driver }

    public var route: InputSource {
        let d = driver.lowercased()
        if d.contains("bluetooth") { return .bleMidi }
        if d.contains("usb") { return .usbMidi }
        return .midi
    }
}

/// Which input to listen to and which output to send demonstrations to.
///
/// Rules: with exactly one input, use it. With several (including the same piano over USB and Bluetooth), wait for the
/// learner to choose: never take the first in a list. A saved choice is kept even while that device is absent, and then
/// the piano counts as disconnected; another input does not take over. The output follows the chosen input's device and
/// route unless one was chosen separately.
public enum MIDIRouting {
    public struct Choice: Equatable, Sendable {
        public var input: Int32?
        public var output: Int32?
        public var needsChoice: Bool
        public var route: InputSource
        public var isConnected: Bool { input != nil }
        public init(input: Int32?, output: Int32?, needsChoice: Bool, route: InputSource) {
            self.input = input; self.output = output; self.needsChoice = needsChoice; self.route = route
        }
    }

    public static func choose(inputs: [MIDIEndpointInfo], outputs: [MIDIEndpointInfo], savedInput: Int32?, savedOutput: Int32?) -> Choice {
        var input: Int32? = nil
        var needsChoice = false
        if let saved = savedInput {
            input = inputs.contains { $0.id == saved } ? saved : nil
        } else if inputs.count == 1 {
            input = inputs[0].id
        } else if inputs.count > 1 {
            needsChoice = true
        }
        let chosen = inputs.first { $0.id == input }
        var output: Int32? = nil
        if let savedOutput, outputs.contains(where: { $0.id == savedOutput }) {
            output = savedOutput
        } else if let chosen {
            // Same device and route: same name and same driver. Only if that is unambiguous.
            let matches = outputs.filter { $0.name == chosen.name && $0.driver == chosen.driver }
            if matches.count == 1 { output = matches[0].id }
            else if outputs.count == 1 && inputs.count == 1 { output = outputs[0].id }
        }
        return Choice(input: input, output: output, needsChoice: needsChoice, route: chosen?.route ?? .midi)
    }
}

extension MIDIRouting {
    /// A change of the input being listened to.
    public enum Change: Hashable, Sendable { case connected(Int32), disconnected(Int32) }

    /// Keeps the input stable across refreshes (review R4). An automatically chosen input is pinned for the session:
    /// if it disappears, the piano counts as disconnected until it returns or the learner chooses, even when another
    /// input is present. Any change of the chosen endpoint is reported as a disconnect, then a connect, so an attempt
    /// never carries on silently with a different device.
    public struct Tracker: Sendable {
        public private(set) var pinned: Int32?
        public private(set) var current: Int32?
        public init() {}

        public mutating func update(inputs: [MIDIEndpointInfo], outputs: [MIDIEndpointInfo], savedInput: Int32?, savedOutput: Int32?)
            -> (choice: Choice, changes: [Change]) {
            var choice = MIDIRouting.choose(inputs: inputs, outputs: outputs, savedInput: savedInput ?? pinned, savedOutput: savedOutput)
            if savedInput == nil {
                if pinned == nil, let auto = choice.input { pinned = auto }
                // Pinned input absent: wait for it, or for the learner to choose another.
                if let pinned, choice.input == nil { choice.needsChoice = !inputs.isEmpty && !inputs.contains { $0.id == pinned } }
            }
            var changes: [Change] = []
            if choice.input != current {
                if let old = current { changes.append(.disconnected(old)) }
                if let new = choice.input { changes.append(.connected(new)) }
                current = choice.input
            }
            return (choice, changes)
        }

        /// The learner asked for a new automatic choice (for example after removing the old piano for good).
        public mutating func forgetAutomaticChoice() { pinned = nil }
    }
}

/// Cancels demonstrations that are still scheduled (review T13): every scheduled note takes the current token,
/// and leaving a screen moves the generation on, so notes queued earlier never sound afterwards.
public struct DemoSchedule: Sendable {
    public private(set) var generation = 0
    public init() {}
    public var token: Int { generation }
    public mutating func cancel() { generation &+= 1 }
    public func isCurrent(_ token: Int) -> Bool { token == generation }
}
