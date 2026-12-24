import Foundation
import PracticeEngine
import Curriculum

/// `pianotool from-chords <file.txt> [folder] [--beats 6/8] [--speed 60] [--move n]`: reads a text file of chords as the
/// app reads a pasted page, says what it made of it, and writes each way of playing as MusicXML, as the app draws it.
enum FromChords {
    static func run(_ arguments: [String]) throws -> Bool {
        var files: [String] = [], beats = ChordSheet.Beats.four, speed = 80, move = 0, steps = false
        var it = arguments.makeIterator()
        while let a = it.next() {
            switch a {
            case "--beats": beats = it.next().flatMap(ChordSheet.Beats.init) ?? beats
            case "--speed": speed = it.next().flatMap { Int($0) } ?? speed
            case "--move": move = it.next().flatMap { Int($0) } ?? 0
            case "--steps": steps = true
            default: files.append(a)
            }
        }
        guard let file = files.first else {
            print("usage: pianotool from-chords <file.txt> [folder] [--beats 4/4|3/4|6/8] [--speed n] [--move n] [--steps]")
            return false
        }
        let url = URL(fileURLWithPath: file)
        let reading = ChordText.read(try String(contentsOf: url, encoding: .utf8), beats: beats)
        var sheet = ChordSheet(name: url.deletingPathExtension().lastPathComponent, beats: beats, speed: speed)
        sheet.add(reading, to: nil)
        sheet.move(by: move)
        print(reading.summary + (reading.capo.map { " Capo \($0)." } ?? ""))
        for p in sheet.parts { print("  \(p.name): \(p.boxes.map { $0.shown + ($0.length == 4 ? "" : "(\($0.length)/4)") }.joined(separator: "  "))") }
        print("  order: \(sheet.order.compactMap { sheet.part($0)?.name }.joined(separator: ", ")); \(sheet.barCount) bars, \(Int(sheet.seconds)) s; \(sheet.key.name)")
        for p in sheet.parts { for b in p.boxes { if let h = b.reading.help { print("  marked: \(b.text): \(h.message)") } } }
        if let problem = sheet.problem { print(problem); return false }
        let folder = files.count > 1 ? URL(fileURLWithPath: files[1]) : nil
        if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        for way in ChordWay.allCases {
            guard let song = sheet.preview(way) else { print("could not make \(way.title)"); return false }
            print("  L\(song.level) \(String(format: "%5.1f", song.difficulty.score))  \(way.title): \(song.steps.count) steps, \(song.phrases.count) phrases; \(song.difficulty.topReasons.joined(separator: ", "))"
                  + (sheet.easierMove(way).map { "; easier moved by \($0)" } ?? ""))
            if steps, way == .held { for s in song.steps { print("      \(s.title) [\(s.firstMeasure + 1)–\(s.lastMeasure + 1)] \(s.id)") } }
            if let folder {
                let name = "\(url.deletingPathExtension().lastPathComponent)-\(way.rawValue)"
                try Data(song.notation(chordNames: true, fingering: true, handSize: .average).utf8).write(to: folder.appendingPathComponent(name + ".musicxml"))
                // For the browser test (tools/notation-test/own-songs.js): the notes and the chord names it must find.
                let keys = song.score.timeline(passage: song.score.wholePassage).attacks.map(\.matchKey)
                try JSONEncoder().encode(Array(Set(keys)).sorted()).write(to: folder.appendingPathComponent(name + ".keys.json"))
                let names = sheet.parts.flatMap(\.boxes).map { $0.reading.chord.map(sheet.key.spelled)?.symbol ?? "N.C." }
                try JSONEncoder().encode(Array(Set(names)).sorted()).write(to: folder.appendingPathComponent(name + ".names.json"))
            }
        }
        return true
    }
}
