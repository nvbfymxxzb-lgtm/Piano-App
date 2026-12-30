import Foundation
import MusicModel
import ScoreImport
import PracticeEngine
import Difficulty
import Curriculum

/// `pianotool analyse <file>`: imports a MusicXML/MXL file and works out everything the app works out for an imported
/// song: its page (level, steps, outline, hard parts, warm-up) and its practice screen (hints, hand guide, hand places,
/// chord fingers, the drawn hands, the music written as MusicXML, grading). `tools/crash-probes/run.sh` runs it over
/// files made to break the app (audit finding 14 c). Each part's name is printed before it starts, so when the process
/// crashes or is stopped, the last line says where.
enum AnalyseFile {
    /// The longest passage the drawn hands and the run through the graders are worked out for, in moments: a hostile
    /// file is short, and a long real one says nothing more after this.
    static let moments = 400

    /// False when the file was refused.
    static func run(_ url: URL) throws -> Bool {
        let began = Date()
        func part(_ name: String) {
            print(String(format: "%7.2f s  %@", Date().timeIntervalSince(began), name))
            fflush(stdout)
        }
        part("import")
        let result: ImportResult
        do { result = try ScoreImporter.importFile(data: try Data(contentsOf: url), filename: url.lastPathComponent) } catch {
            print("refused: \(error)")
            return false
        }
        print("           \(result.score.measures.count) bars, \(result.score.notes.count) notes")
        part("song entry (difficulty, phrases, steps, chord names, MusicXML)")
        let song = SongEntry(id: "analyse", origin: .imported, score: result.score, displayXML: result.displayXML)
        practise(song, part: part)

        part("outline")
        _ = PieceOutline.make(song).summary
        part("hard parts")
        let plan = HardParts.plan(for: song)
        for hard in plan.parts {
            _ = HardParts.barsText(hard.first, hard.last, in: song.score)
            if let drill = HardParts.drillEntry(for: hard, in: song) { practise(drill, part: { part("hard part \(hard.id): \($0)") }) }
        }
        part("warm-up")
        practise(WarmUp.entry(for: song), part: { part("warm-up: \($0)") })
        part("lessons (teach me)")
        if let lessons = TeachPlan.make(song) {
            let faults = TeachCheck.faults(lessons, song)
            for f in faults { print("           a sentence that is not true of the notes: \(f)") }
            if !faults.isEmpty { return false }
        }
        part("done")
        return true
    }

    /// What the practice screen works out for a song, at both hand sizes and for each choice of hand.
    static func practise(_ song: SongEntry, part: (String) -> Void) {
        let score = song.score
        part("MusicXML written")
        for names in [false, true] { for fingers in [false, true] { _ = song.notation(chordNames: names, fingering: fingers) } }
        // The app's own writing of the song must be readable again (a hard part's drill and a warm-up are drawn from it).
        do { _ = try ScoreImporter.importXML(Data(MusicXMLWriter.write(score).utf8)) } catch { print("           not readable again: \(error)") }
        var spelled: [String: String] = [:]
        for n in score.notes { spelled[n.id] = n.pitch.name }
        // Each step's own passage, as pressing Start on it would make it, up to a few; then the whole piece.
        for step in song.steps.prefix(8) {
            let t = score.timeline(passage: score.passage(measures: step.firstMeasure, step.lastMeasure), tempoPercent: step.tempoPercent)
            _ = HandGuide.Prepared(attacks: t.attacks(for: step.hand)).shapes(atUs: 0)
        }
        for size in HandSize.allCases {
            part("bar hints (\(size.rawValue) hand)")
            _ = HarmonyHints.make(score: score, chordNames: song.chordNames, handSize: size, level: song.hintLevel)
            _ = FingeringTips.all(score: score, handSize: size, level: song.hintLevel)
            part("chord fingers (\(size.rawValue) hand)")
            let chordNumbers = ChordFingers.suggested(for: score, size: size)
            let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
            for hand in HandSelection.allCases {
                let attacks = t.attacks(for: hand)
                part("hand guide (\(size.rawValue) hand, \(hand.rawValue))")
                let guide = HandGuide.Prepared(attacks: attacks, handSize: size)
                part("hand places (\(size.rawValue) hand, \(hand.rawValue))")
                let places = HandPlaces(attacks: attacks, handSize: size, names: spelled, guide: guide, level: song.hintLevel, preferFlats: score.prefersFlats)
                let captions = [false, true].map { inTime in
                    HandCaptions(attacks: attacks, places: places, guide: guide, names: spelled, level: song.hintLevel,
                                 preferFlats: score.prefersFlats, barStartsUs: t.measureStartsUs, inTime: inTime)
                }
                _ = captions.flatMap(\.changes)
                part("drawn hands (\(size.rawValue) hand, \(hand.rawValue))")
                let byTime = Dictionary(grouping: attacks, by: \.timeUs)
                let times = byTime.keys.sorted()
                for time in times.prefix(moments) {
                    let due = byTime[time] ?? []
                    let lines = captions[0].lines(atUs: time, nextAtUs: time + 1)
                    _ = captions.flatMap { $0.lines(atUs: time, nextAtUs: time + 1) + $0.lines(atUs: time, nextAtUs: nil, wentBackTo: time) }.map(\.sentence)
                    _ = PracticeHands(shapes: guide.shapes(atUs: time), due: due, cues: lines, chordNumbers: chordNumbers)
                }
            }
        }
        part("grading")
        let whole = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        for hand in HandSelection.allCases {
            var events: [PerformanceEvent] = []
            for a in whole.attacks(for: hand).strikes.prefix(moments) {
                events.append(PerformanceEvent(seq: Int64(events.count), type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
            }
            _ = RhythmEvaluator.evaluate(timeline: whole, hand: hand, events: events)
            var wait = WaitModeSession(timeline: whole, hand: hand)
            for e in events { _ = wait.handle(e) }
            _ = wait.report()
        }
    }
}
