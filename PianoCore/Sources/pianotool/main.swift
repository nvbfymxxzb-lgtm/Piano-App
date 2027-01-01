import Foundation
import MusicModel
import ScoreImport
import PracticeEngine
import Difficulty
import Curriculum
import TheoryKit

// A small command-line helper for checking content without the iPad.
//   pianotool rank                 list bundled songs in learning order with their difficulty
//   pianotool export-xml <folder>  write each bundled song as MusicXML, as the practice screen draws it
//   pianotool export-xml <folder> <lesson-id>  the same for a lesson's own exercises (p7.5#1, p7.5#2, …)
//   pianotool export-questions <folder>  the bars the lessons ask about, without their finger numbers and with them
//   pianotool export-xml <folder> rungs        the same for the warm-ups that grow (rung13#1, in every key they come in)
//   pianotool hand-svg <file.svg>  draw the suggested hands over a keyboard, as the app does
//   pianotool hand-svg-song <file.svg> <song-id> <first bar> [last bar]  the hands a song's bars show, one row per change
//                                  (`warmup:<song-id>` for that song's warm-up, `p7.6#1` for a lesson's first exercise)
//   pianotool hand-overlap [song-id] [-v]  every moment the two drawn hands overlap or touch, and why
//   pianotool check <file>         import a MusicXML/MXL file and report what the app makes of it
//   pianotool analyse <file>       import a file and work out everything the app does with it (crash probes)
//   pianotool export-comparisons <folder>  "Hear the difference": its short pages for every song, for the browser test
//   pianotool hard-parts [song-id] [-v] [-xml <folder>]  "Learn the hard parts first": each song's parts, why, (-v) their
//                                  stages, and (-xml) each drill as MusicXML
//   pianotool windows <song-id> [1|2]   the hardest stretches of bars, as "Hardest spot" scores them, and why
//   pianotool positions <song-id>  per bar: each hand's five-key position, hand moves and chord fingers (for lessons)
//   pianotool finger-numbers [song-id] [-v]    compare the finger numbers the music, keys and hints show, and list the gaps
//   pianotool teach [song-id or chords.txt …] [-v]   "Teach me this song": its lessons, and every sentence checked against
//                                  the notes; without a song it checks every song and counts the faults (-notes: the notes)
//   pianotool lead [song-id or chords.txt …] [learner …] [-days=n]   the lessons the app leads, turn by turn, as a made-up
//                                  learner plays them (right, oneBar, weakLeft, uneven, late, lot, worse); without a song
//                                  every song and learner, the times through and the broken rules
//   pianotool whole-lesson [learner] [song-id] [-days=n]   today's lesson as one, part by part, as a made-up learner plays
//                                  it; without a learner all are counted; "rungs" prints the warm-ups
//   pianotool noted <file>         read the notes "Something's off" made: each place and moment, and what the app says there today
//   pianotool grade <song-id> <trace.jsonl>   grade a recorded performance
//   pianotool chords                           list the chord names worked out for each song
//   pianotool from-chords <file.txt> [folder] [--beats 6/8] [--speed n] [--move n] [--steps]   a song from its chords:
//                                  what the app reads, and each way of playing it as MusicXML with its level
//   pianotool ratings <progress.json>          compare "how did it feel" ratings with the computed levels
//   pianotool diagnostics <file.json> [tolerance overrides]   re-grade every recording in an exported diagnostics file
//        default: each recording is graded with its own recorded settings and notes, and compared with its original grade
//        experiment: --on-time-ms N  --accept-ms N  --chord-ms N  --offset-ms N  --strict

let args = Array(CommandLine.arguments.dropFirst())

// Before the bundled songs are read: the crash probes start this once per file, and it needs none of them.
if args.first == "analyse" {
    guard args.count > 1 else { print("usage: pianotool analyse <file>"); exit(2) }
    exit(try AnalyseFile.run(URL(fileURLWithPath: args[1])) ? 0 : 1)
}

if args.first == "from-chords" { exit(try FromChords.run(Array(args.dropFirst())) ? 0 : 1) }

let pack = ContentPack.loadBundled()
if args.first == "touch" { exit(try Touch.run(Array(args.dropFirst()), pack: pack) ? 0 : 1) }   // the touch lessons (Touch.swift)

/// A lesson's own exercises as pieces, named after it: `p7.6#1` is the first one in p7.6. The lines it asks about are not
/// exercises (`export-questions`).
func exercises(_ lesson: Lesson) -> [SongEntry] {
    lesson.blocks.filter { $0.type != .exercise }.compactMap(\.inlineSong).enumerated().map { i, song in var s = song; s.id = "\(lesson.id)#\(i + 1)"; return s }
}
/// The warm-ups that grow, in every key they come in without a song and in a song's: `rung13#1` is the first one of warm-up 13.
func rungs() -> [SongEntry] {
    WarmUpRung.all.flatMap { r -> [SongEntry] in
        var had: Set<String> = []
        let keys = ([nil] + pack.songs.map { Optional($0) }).flatMap(r.keysOffered).filter { had.insert($0.name).inserted }
        return keys.compactMap(r.entry(in:)).enumerated().map { i, e in var e = e; e.id = "rung\(r.number)#\(i + 1)"; return e }
    }
}
func exercise(_ id: String) -> SongEntry? { id.hasPrefix("rung") ? rungs().first { $0.id == id } : pack.lesson(String(id.prefix { $0 != "#" })).flatMap { exercises($0).first { $0.id == id } } }

func describe(_ song: SongEntry) -> String {
    let level = song.levelIsEstimated ? "L\(song.level) (estimated)" : "L\(song.level)"
    return "\(level)  \(String(format: "%5.1f", song.difficulty.score))  \(song.title) — \(song.difficulty.topReasons.joined(separator: "; "))"
}

switch args.first {
case "rank":
    for p in pack.problems { print("PROBLEM: \(p)") }
    for s in pack.songs { print(describe(s)) }
case "export-xml":
    guard args.count > 1 else { print("usage: pianotool export-xml <folder>"); exit(2) }
    let folder = URL(fileURLWithPath: args[1])
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let pieces = args.count > 2 ? (args[2] == "rungs" ? rungs() : pack.lesson(args[2]).map(exercises) ?? []) : pack.songs
    for s in pieces {
        // What the practice screen draws: finger numbers, with the suggested ones on chords, and chord names off and on.
        let plain = s.notation(chordNames: false, fingering: true), named = s.notation(chordNames: true, fingering: true)
        try Data(plain.utf8).write(to: folder.appendingPathComponent("\(s.id).musicxml"))
        if named != plain {
            try Data(named.utf8).write(to: folder.appendingPathComponent("\(s.id)-chords.musicxml"))
        }
        let keys = s.score.timeline(passage: s.score.wholePassage).attacks.map { $0.matchKey }
        try JSONEncoder().encode(Array(Set(keys)).sorted()).write(to: folder.appendingPathComponent("\(s.id).keys.json"))
        try JSONEncoder().encode(Array(Set(keys)).sorted()).write(to: folder.appendingPathComponent("\(s.id)-chords.keys.json"))
        // Each pair of arrows the music shows for the hands' next moves, in order, for tools/notation-test/move-arrows.js.
        struct Arrow: Encodable, Equatable { let key: String; let right: Bool; let way: Int }
        let shown = CaptionAudit(piece: s).shown(.init(measures: 0...(s.score.measures.count - 1)))
        var arrows: [[Arrow]] = []
        for now in shown.arrows.map({ $0.map { Arrow(key: $0.matchKey, right: $0.hand == .right, way: $0.direction) } }) where now != arrows.last { arrows.append(now) }
        for name in [s.id, s.id + "-chords"] { try JSONEncoder().encode(arrows).write(to: folder.appendingPathComponent("\(name).moves.json")) }
        // Easier versions: the notes each step greys out, so the browser test can check they are all found and greyed.
        if let easier = EasierVersions.make(for: s) {
            let grey = Dictionary(uniqueKeysWithValues: easier.steps.map { ($0.id, $0.part.droppedMatchKeys) })
            try JSONEncoder().encode(grey).write(to: folder.appendingPathComponent("\(s.id).dropped.json"))
        }
    }
    print("wrote \(pieces.count) \(args.count > 2 ? "exercises" : "songs") to \(folder.path)")
case "export-questions":
    // The bars the lessons ask about, as the question draws them: without finger numbers, and with them once answered.
    guard args.count > 1 else { print("usage: pianotool export-questions <folder>"); exit(2) }
    let folder = URL(fileURLWithPath: args[1])
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var asked = 0
    for l in pack.lessons {
        for (i, block) in l.blocks.enumerated() {
            guard let music = QuestionMusic(block, song: { id in pack.songs.first { $0.id == id } }) else { continue }
            asked += 1
            for (name, numbered) in [("before", false), ("after", true)] {
                try Data(music.xml(numbered: numbered, handSize: .average).utf8).write(to: folder.appendingPathComponent("\(l.id)-\(i).\(name).musicxml"))
            }
            try JSONEncoder().encode(music.excerpt(handSize: .average).notes.filter(\.isAttack).map(\.matchKey)).write(to: folder.appendingPathComponent("\(l.id)-\(i).keys.json"))
            print("\(l.id)-\(i) \(music.spoken(numbered: true, handSize: .average))")
        }
    }
    print("wrote \(asked) questions to \(folder.path)")
case "export-comparisons":
    // A run with one missed note, near the start, in the middle and at the end of each song, for each hand: the page of
    // the bar and its neighbours, with the notes the page must find and what the app marks on it.
    guard args.count > 1 else { print("usage: pianotool export-comparisons <folder>"); exit(2) }
    let folder = URL(fileURLWithPath: args[1])
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    struct ComparisonPage: Encodable { let keys: [String]; let marks: [String: [String]]; let first: Int; let last: Int; let measures: Int }
    var written = 0
    for s in pack.songs {
        for hand in HandSelection.allCases {
            let t = s.score.timeline(passage: s.score.wholePassage)
            let notes = t.attacks(for: hand).filter { !$0.unscored }
            guard notes.count > 4 else { continue }
            for (name, slip) in [("start", notes[1]), ("middle", notes[notes.count / 2]), ("end", notes[notes.count - 1])] {
                var events: [PerformanceEvent] = []
                for a in notes.strikes where a.timeUs != slip.timeUs || a.midi != slip.midi {
                    events.append(PerformanceEvent(seq: Int64(events.count), type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
                }
                let report = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                guard let c = PerformanceComparison(score: s.score, timeline: t, hand: hand, events: events, report: report),
                      let span = c.spans.first, span != .whole else { continue }
                let page = c.page(span)
                let id = "\(s.id).\(hand.rawValue).\(name)"
                let heads = page.score.notes.filter { $0.tie != .stop && $0.tie != .continue }.map(\.matchKey)
                try Data(MusicXMLWriter.write(page.score, showFingering: false, singleStaff: page.singleStaff, showTempo: false).utf8)
                    .write(to: folder.appendingPathComponent("\(id).musicxml"))
                try JSONEncoder().encode(ComparisonPage(keys: Array(Set(heads)).sorted(), marks: c.marks(on: page),
                                                        first: page.highlighted.lowerBound, last: page.highlighted.upperBound,
                                                        measures: page.score.measures.count))
                    .write(to: folder.appendingPathComponent("\(id).json"))
                written += 1
            }
        }
    }
    print("wrote \(written) comparison pages to \(folder.path)")
case "teach":
    if args.contains("-notes") { for s in pack.songs where args.contains(s.id) { Teach.printNotes(s) } }
    else if args.contains("-places") { for s in pack.songs where args.contains(s.id) { print(TeachPlan.places(s)) } }
    else if let i = args.firstIndex(of: "-way"), i + 1 < args.count {
        for s in pack.songs where args.contains(s.id) { try Data(Teach.wayPictures(s).utf8).write(to: URL(fileURLWithPath: args[i + 1])) }
    }
    else {
        // Songs named are printed; all of them are only checked, unless -v asks for both.
        let files = args.dropFirst().filter { $0.hasSuffix(".txt") }, all = files.isEmpty && !pack.songs.contains { args.contains($0.id) }
        let songs = try pack.songs.filter { all || args.contains($0.id) } + files.flatMap(Teach.fromChords)
        if !Teach.check(songs, printing: !all || args.contains("-v")) { exit(1) }
    }
case "lead":
    // `lead <song-id or chords.txt> [learner] [-days=n]` prints the lessons; without a song every song and learner is counted.
    let files = args.dropFirst().filter { $0.hasSuffix(".txt") }, all = files.isEmpty && !pack.songs.contains { args.contains($0.id) }
    let named = LeadLearner.Kind.allCases.filter { args.contains($0.rawValue) }
    let days = args.first { $0.hasPrefix("-days=") }.flatMap { Int($0.dropFirst(6)) }
    // `-part=2/4`: every fourth song from the second on, so that a long count can run in parts at the same time.
    let part = args.first { $0.hasPrefix("-part=") }.map { $0.dropFirst(6).split(separator: "/").compactMap { Int($0) } } ?? [1, 1]
    if !Lead.run(try pack.songs.enumerated().filter { $0.offset % max(1, part.last ?? 1) == (part.first ?? 1) - 1 }.map(\.element).filter { all || args.contains($0.id) } + files.flatMap(Teach.fromChords),
                 learners: named.isEmpty ? (all ? LeadLearner.Kind.allCases : [.right]) : named, days: days, printing: !all) { exit(1) }
case "whole-lesson":
    if !WholeLesson.run(Array(args.dropFirst()), songs: pack.songs) { exit(1) }
case "path":
    try Path.run(Array(args.dropFirst()), pack: pack)
case "hand-svg":
    guard args.count > 1 else { print("usage: pianotool hand-svg <file.svg> [white key width] [key height]"); exit(2) }
    let svg = HandPreview.svg(whiteWidth: args.count > 2 ? Double(args[2]) ?? 32 : 32, keyHeight: args.count > 3 ? Double(args[3]) ?? 112 : 112)
    try Data(svg.utf8).write(to: URL(fileURLWithPath: args[1]))
    print("wrote \(args[1])")
case "hand-svg-song":
    // `warmup:<song-id>` draws that song's warm-up (the song page's "Warm up in …").
    let found = args.count > 2 ? (args[2].hasPrefix("warmup:") ? pack.songs.first { "warmup:" + $0.id == args[2] }.map(WarmUp.entry(for:))
                                                               : pack.songs.first { $0.id == args[2] } ?? exercise(args[2])) : nil
    guard args.count > 3, let song = found, let first = Int(args[3]) else {
        print("usage: pianotool hand-svg-song <file.svg> <song-id> <first bar> [last bar] [white key width] [key height]"); exit(2)
    }
    let last = args.count > 4 ? Int(args[4]) ?? first : first
    let svg = HandPreview.songSVG(song, bars: first...max(first, last), whiteWidth: args.count > 5 ? Double(args[5]) ?? 32 : 32,
                                  keyHeight: args.count > 6 ? Double(args[6]) ?? 112 : 112)
    try Data(svg.utf8).write(to: URL(fileURLWithPath: args[1]))
    print("wrote \(args[1])")
case "hand-overlap":
    let verbose = args.contains("-v")
    let rest = args.dropFirst().filter { $0 != "-v" }
    let chosen = rest.first.map { id in pack.songs.filter { $0.id == id } } ?? pack.songs
    HandOverlapAudit.run(chosen, whiteWidth: rest.count > 1 ? Double(rest[1]) ?? 37 : 37, keyHeight: rest.count > 2 ? Double(rest[2]) ?? 130 : 130,
                         verbose: verbose)
case "positions":
    guard args.count > 1, let song = pack.songs.first(where: { $0.id == args[1] }) else { print("usage: pianotool positions <song-id>"); exit(2) }
    let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
    let prepared = HandGuide.Prepared(attacks: attacks)
    let tips = FingeringTips.all(score: song.score, level: song.hintLevel)
    for m in song.score.measures {
        let mine = attacks.filter { $0.measureIndex == m.index }
        guard let start = mine.map(\.timeUs).min() else { continue }
        let spans = prepared.spans(atUs: start).map { s in
            "\(s.hand == .right ? "R" : "L") \(MIDINote.name(s.lowMidi))–\(MIDINote.name(s.highMidi))"
        }
        var line = "m\(m.index) (bar \(m.number))  " + spans.joined(separator: ", ")
        // The hand-position hints' changes (moves, thumb passes) and the chord fingers, as the hint strip has them.
        for tip in tips[m.index] ?? [] { line += "  | " + tip.text }
        print(line)
    }
case "finger-numbers":
    // Where two places show different finger numbers for one note, and the notes with none.
    let rest = args.dropFirst().filter { $0 != "-v" }
    FingerNumbersReport.run(rest.first.map { id in pack.songs.filter { $0.id == id } } ?? pack.songs, verbose: args.contains("-v"))
case "captions":
    // What each hand's line says at every moment of a passage, or the checker's counts over every song.
    Captions.run(Array(args.dropFirst()), pack: pack)
case "noted":
    // The text "Things you noted" sends: each note's place and moments, and what today's app says there.
    guard args.count > 1 else { print("usage: pianotool noted <file>"); exit(2) }
    exit(try Noted.run(URL(fileURLWithPath: args[1]), pack: pack) ? 0 : 1)
case "hard-parts":
    // "Learn the hard parts first": the parts the app picks for a song (or every song), why, and with -v the stages.
    let verbose = args.contains("-v")
    // `-xml <folder>`: also write each part's drill as MusicXML, as the practice screen would draw it.
    let xmlFolder = args.firstIndex(of: "-xml").flatMap { $0 + 1 < args.count ? URL(fileURLWithPath: args[$0 + 1]) : nil }
    let rest = args.dropFirst().filter { $0 != "-v" && $0 != "-xml" && $0 != xmlFolder?.path }
    let chosen = rest.first.map { id in pack.songs.filter { $0.id == id } } ?? pack.songs
    if let xmlFolder { try FileManager.default.createDirectory(at: xmlFolder, withIntermediateDirectories: true) }
    for song in chosen {
        let plan = HardParts.plan(for: song)
        if let xmlFolder {
            for part in plan.parts {
                guard let drill = HardParts.drillEntry(for: part, in: song) else { continue }
                try Data(drill.notation(chordNames: false, fingering: true).utf8).write(to: xmlFolder.appendingPathComponent("\(drill.id).musicxml"))
            }
        }
        print("\(song.id) (level \(song.level)): \(plan.parts.count) parts, about \(plan.minutes) min")
        for part in plan.parts {
            let keys = part.keys.map { k in k.map { "\($0.pitch.name)\($0.finger.map { "/\($0)" } ?? "")" }.joined(separator: " ") }
            print("  [\(part.kind.rawValue)] \(part.title) (\(HardParts.barsText(part.first, part.last, in: song.score)), \(part.hand.rawValue))"
                  + (keys.isEmpty ? "" : " keys: " + keys.joined(separator: " → ")))
            print("      \(part.why)")
            if verbose {
                for s in part.stages {
                    let whereText = s.source == .piece ? HardParts.barsText(s.first, s.last, in: song.score) : "drill bars \(s.first + 1)–\(s.last + 1)"
                    print("      - \(s.title): \(whereText), \(s.hand.rawValue), \(s.kind == .tap ? "tap" : s.mode.rawValue)\(s.mode == .rhythm ? " \(s.tempoPercent)%" : ""). \(s.detail)")
                }
            }
        }
    }
case "windows":
    // The hardest stretches of measures, scored as "Hardest spot" scores them, with each feature's share.
    guard args.count > 1, let song = pack.songs.first(where: { $0.id == args[1] }) else { print("usage: pianotool windows <song-id> [length]"); exit(2) }
    let length = args.count > 2 ? Int(args[2]) ?? 2 : 2
    for w in DifficultyAnalyzer.windows(song.score, length: length).sorted(by: { $0.total > $1.total }).prefix(12) {
        let parts = w.contributions.filter { $0.value > 0.5 }.sorted { $0.value > $1.value }.map { "\($0.key) \(String(format: "%.1f", $0.value))" }
        print("\(HardParts.barsText(w.measures.lowerBound, w.measures.upperBound, in: song.score))  \(String(format: "%.1f", w.total))  " + parts.joined(separator: ", "))
    }
case "check":
    guard args.count > 1 else { print("usage: pianotool check <file>"); exit(2) }
    let url = URL(fileURLWithPath: args[1])
    do {
        let result = try ScoreImporter.importFile(data: try Data(contentsOf: url), filename: url.lastPathComponent)
        let entry = SongEntry(id: "check", origin: .imported, score: result.score, displayXML: result.displayXML)
        print(describe(entry))
        print("\(result.score.measures.count) measures, \(result.score.notes.count) notes, tempo \(result.score.baseTempo)")
        for w in result.score.warnings { print("warning: \(w.message)") }
        if !result.score.unscoredMeasures.isEmpty { print("not graded: measures \(result.score.unscoredMeasures.sorted().map { result.score.measures[$0].number }.joined(separator: ", "))") }
    } catch { print("could not import: \(error)"); exit(1) }
case "grade":
    guard args.count > 2, let song = pack.songs.first(where: { $0.id == args[1] }) else { print("usage: pianotool grade <song-id> <trace.jsonl>"); exit(2) }
    let trace = try PerformanceTrace(jsonLines: String(contentsOf: URL(fileURLWithPath: args[2]), encoding: .utf8))
    let timeline = song.score.timeline(passage: trace.header.passage, tempoPercent: trace.header.tempoPercent)
    var tolerances = Tolerances(); tolerances.calibrationOffsetUs = trace.header.calibrationOffsetUs
    let report: AttemptReport
    if trace.header.mode == .wait {
        var session = WaitModeSession(timeline: timeline, hand: trace.header.hand, tolerances: tolerances)
        for e in trace.events { _ = session.handle(e) }
        report = session.report()
    } else {
        report = RhythmEvaluator.evaluate(timeline: timeline, hand: trace.header.hand, events: trace.events, tolerances: tolerances)
    }
    print("result: \(report.result.rawValue)  matched \(report.matchedCount)/\(report.scoredCount)  missed \(report.missedCount)  wrong \(report.wrongCount)  extra \(report.extraCount)  not graded \(report.excludedCount)")
    let technique = TechniqueMetrics.measure(timeline: timeline, report: report, events: trace.events, intent: trace.header.intent ?? song.intent)
    if let t = technique.timingSpreadMs { print(String(format: "timing spread %.1f ms", t)) }
    if let l = technique.legatoShare { print(String(format: "legato joins %.0f%%", l * 100)) }
case "chords":
    // Chord names the app worked out for each bundled song, for proofreading.
    for song in pack.songs {
        let names = ChordFinder.labels(for: song.score)
        let labelled = Set(names.keys.map { $0.measureIndex }).count
        let shown = !song.chordNames.isEmpty
        print("\(song.title): \(labelled) of \(song.score.measures.count) measures named\(shown ? "" : " (too few: names not shown)")")
        if shown {
            print("  " + song.chordNames.map { "m\(song.score.measures[$0.position.measureIndex].number) \($0.chord.symbol)" }.joined(separator: "  "))
        }
    }
case "ratings":
    guard args.count > 1 else { print("usage: pianotool ratings <progress.json>"); exit(2) }
    let progress = try ProgressStore.decodeBackup(Data(contentsOf: URL(fileURLWithPath: args[1])))
    let words = [1: "too easy", 2: "comfortable", 3: "about right", 4: "hard", 5: "too hard"]
    print("level  computed  felt          song")
    var pairs: [(Int, Int)] = []
    for song in pack.songs {
        let rating = progress.songs[song.id]?.userRating ?? 0
        if rating > 0 { pairs.append((song.level, rating)) }
        print("L\(song.level)     \(String(format: "%5.1f", song.difficulty.score))     \((words[rating] ?? "-").padding(toLength: 12, withPad: " ", startingAt: 0))  \(song.title)")
    }
    if pairs.count >= 3 {
        let agree = pairs.filter { (level, rating) in abs((level >= 4 ? 4 : level >= 2 ? 3 : 2) - rating) <= 1 }.count
        print("\n\(agree) of \(pairs.count) rated songs feel roughly as hard as their level suggests.")
    } else {
        print("\nRate at least three songs (on each song's page) to compare.")
    }
case "diagnostics":
    guard args.count > 1 else { print("usage: pianotool diagnostics <file.json> [--on-time-ms N --accept-ms N --chord-ms N --offset-ms N]"); exit(2) }
    let bundle = try DiagnosticsBundle.decode(Data(contentsOf: URL(fileURLWithPath: args[1])))
    print("\(bundle.device), \(bundle.system), app \(bundle.appVersion), recorded \(bundle.createdAt)")
    print("inputs: \(bundle.midiInputs.joined(separator: ", "))   outputs: \(bundle.midiOutputs.joined(separator: ", "))")
    print("settings at export (each recording carries its own): timing correction \(bundle.settings.calibrationOffsetMs) ms, strict chords \(bundle.settings.strictChords)")
    func option(_ name: String) -> Int64? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count, let v = Int64(args[i + 1]) else { return nil }
        return v * 1000
    }
    let experimental = ["--offset-ms", "--on-time-ms", "--accept-ms", "--chord-ms", "--strict"].contains { args.contains($0) }
    print(experimental ? "EXPERIMENT: re-grading with changed settings (not a reproduction of the original grades)\n"
                       : "Replaying with each recording's own settings and notes; MATCH means the original grade was reproduced exactly.\n")
    var errorsMs: [Double] = []
    var matched = 0, differed = 0, unknown = 0
    for recording in bundle.recordings {
        guard let trace = try? bundle.trace(recording) else { print("unreadable \(recording.fileName)"); continue }
        let fallback = pack.songs.first { $0.id == trace.header.songId }?.score
        var overrides: Tolerances? = nil
        if experimental {
            var t = trace.header.tolerances ?? { var d = Tolerances(); d.calibrationOffsetUs = trace.header.calibrationOffsetUs; return d }()
            if let v = option("--offset-ms") { t.calibrationOffsetUs = v }
            if let v = option("--on-time-ms") { t.onTimeUs = v }
            if let v = option("--accept-ms") { t.acceptUs = v }
            if let v = option("--chord-ms") { t.chordSpreadUs = v }
            if args.contains("--strict") { t.strictChords = true }
            overrides = t
        }
        guard let outcome = Replay.run(trace, fallbackScore: fallback, overrides: overrides) else {
            print("cannot replay \(recording.fileName): it has no copy of its notes and the song is not in this build"); continue
        }
        let report = outcome.report
        if trace.header.mode == .rhythm { errorsMs += report.evaluations.compactMap { $0.onsetErrorUs }.map { Double($0) / 1000 } }
        let check: String
        switch outcome.matchesOriginal {
        case .some(true): check = "MATCH  "; matched += 1
        case .some(false): check = "DIFFERS"; differed += 1
        case .none: check = experimental ? "       " : "no orig"; unknown += 1
        }
        let title = pack.songs.first { $0.id == trace.header.songId }?.title ?? trace.header.songId
        print("\(check) \(RunLabel(report).title.padding(toLength: 26, withPad: " ", startingAt: 0)) \(trace.header.mode.rawValue.padding(toLength: 6, withPad: " ", startingAt: 0)) \(trace.header.tempoPercent)%  right \(report.matchedCount)/\(report.scoredCount)  on time \(report.onTimeCount)  mistakes \(report.mistakeCount)  \(title)")
        for l in outcome.limitations { print("        note: \(l)") }
    }
    if !experimental { print("\n\(matched) reproduced exactly, \(differed) differ, \(unknown) without an original grade to compare.") }
    if errorsMs.count >= 10 {
        let sorted = errorsMs.sorted()
        let median = sorted[sorted.count / 2]
        print(String(format: "\nrhythm-mode timing: median %+.0f ms, middle half %+.0f to %+.0f ms (positive = late after correction)",
                     median, sorted[sorted.count / 4], sorted[sorted.count * 3 / 4]))
    }
default:
    print("usage: pianotool rank | export-xml <folder> | check <file> | grade <song-id> <trace.jsonl> | ratings <progress.json> | diagnostics <file.json>")
}
