import Foundation
import MusicModel
import ScoreImport
import PracticeEngine
import Difficulty
import TheoryKit

public struct ContentProblem: Hashable, Sendable, CustomStringConvertible {
    public var file: String
    public var message: String
    public var description: String { "\(file): \(message)" }
}

/// The songs and lessons shipped with the app.
enum ContentError: Error, CustomStringConvertible {
    case songHasNoNotes(String)
    var description: String {
        switch self {
        case .songHasNoNotes(let id): return "song \(id) has neither notation nor a score file"
        }
    }
}

public struct ContentPack: Sendable {
    public var skills: [Skill]
    public var units: [Unit]
    public var songs: [SongEntry]
    public var problems: [ContentProblem]

    public static var bundledURL: URL? { Bundle.module.resourceURL?.appendingPathComponent("Content") }

    public static func loadBundled() -> ContentPack { load(from: bundledURL) }

    public static func load(from root: URL?) -> ContentPack {
        var pack = ContentPack(skills: [], units: [], songs: [], problems: [])
        guard let root else { pack.problems.append(ContentProblem(file: "Content", message: "content folder not found")); return pack }
        let fm = FileManager.default
        let decoder = JSONDecoder()

        if let data = try? Data(contentsOf: root.appendingPathComponent("skills.json")) {
            do { pack.skills = try decoder.decode([Skill].self, from: data) }
            catch { pack.problems.append(ContentProblem(file: "skills.json", message: "\(error)")) }
        }

        func jsonFiles(_ folder: String) -> [URL] {
            ((try? fm.contentsOfDirectory(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        }

        for url in jsonFiles("lessons") {
            do { pack.units.append(try decoder.decode(Unit.self, from: Data(contentsOf: url))) }
            catch { pack.problems.append(ContentProblem(file: url.lastPathComponent, message: "\(error)")) }
        }
        pack.units.sort { ($0.track.rawValue, $0.order) < ($1.track.rawValue, $1.order) }

        for url in jsonFiles("songs") {
            do {
                let file = try decoder.decode(SongFile.self, from: Data(contentsOf: url))
                let score: Score
                var drawnFromFile: String?
                var noteElements: [String: Int] = [:]
                if let name = file.scoreFile {
                    // A converted published score: read through the same importer as a learner's own files.
                    let data = try Data(contentsOf: root.appendingPathComponent("scores").appendingPathComponent(name))
                    let imported = try ScoreImporter.importXML(data, fallbackTitle: file.id)
                    score = imported.score
                    drawnFromFile = imported.displayXML
                    noteElements = imported.noteElementIndex
                } else if let source = file.source {
                    score = try TinyNotation.parse(source)
                } else {
                    throw ContentError.songHasNoNotes(file.id)
                }
                let phrases = file.phrases?.compactMap { $0.count == 2 && $0[0] <= $0[1] ? $0[0]...$0[1] : nil }
                var changes: [ScorePosition] = []
                var tasks: [PedalTask] = []
                if let named = file.pedalTasks, named.count != (file.chordChanges ?? []).count {
                    pack.problems.append(ContentProblem(file: url.lastPathComponent, message: "pedalTasks has \(named.count) entries for \((file.chordChanges ?? []).count) chord changes"))
                }
                for (i, c) in (file.chordChanges ?? []).enumerated() {
                    guard c.count == 3, c[2] > 0, score.measures.indices.contains(c[0]),
                          Rational(c[1], c[2]) < score.measures[c[0]].length, c[1] >= 0 else {
                        pack.problems.append(ContentProblem(file: url.lastPathComponent, message: "bad chord change \(c)")); continue
                    }
                    changes.append(ScorePosition(measureIndex: c[0], onset: Rational(c[1], c[2])))
                    let name = file.pedalTasks.flatMap { i < $0.count ? $0[i] : nil } ?? PedalTask.clearAndRepedal.rawValue
                    guard let task = PedalTask(rawValue: name) else {
                        pack.problems.append(ContentProblem(file: url.lastPathComponent, message: "unknown pedal task \(name)"))
                        tasks.append(.unknown); continue
                    }
                    tasks.append(task)
                }
                pack.songs.append(SongEntry(id: file.id, origin: .bundled, level: file.level, about: file.about, skillIds: file.skillIds,
                                            reviewState: file.reviewState, score: score, displayXML: drawnFromFile, phrases: phrases, chordChanges: changes,
                                            pedalTasks: tasks, intent: file.intent ?? .unknown,
                                            provenance: file.provenance, rights: file.rights, noteElementIndex: noteElements,
                                            style: file.style))
                pack.songs[pack.songs.count - 1].ownHintLevel = file.hintLevel
            } catch { pack.problems.append(ContentProblem(file: url.lastPathComponent, message: "\(error)")) }
        }
        pack.songs = ContentPack.ranked(pack.songs)
        pack.problems.append(contentsOf: pack.validate())
        return pack
    }

    /// Songs in learning order: by level, then by measured difficulty within a level.
    public static func ranked(_ songs: [SongEntry]) -> [SongEntry] {
        songs.sorted { ($0.level, $0.difficulty.score, $0.title) < ($1.level, $1.difficulty.score, $1.title) }
    }

    public var lessons: [Lesson] { units.flatMap { $0.lessons } }
    public func units(in track: Track) -> [Unit] { units.filter { $0.track == track }.sorted { $0.order < $1.order } }
    public func lesson(_ id: String) -> Lesson? { lessons.first { $0.id == id } }
    public func skill(_ id: String) -> Skill? { skills.first { $0.id == id } }

    /// The skills a lesson builds on that are worth naming in the lesson list (UX plan 5.7): those taught somewhere the
    /// list does not already show above the lesson, so on the other tab or further down. A skill taught by an earlier
    /// lesson of the same track is left out, because the list's order says it already ("Builds on: Sitting and hand
    /// shape" was under eight lessons below that one). In the order the lesson's own skills give them.
    public func prerequisitesWorthNaming(for lesson: Lesson) -> [String] {
        guard let home = units.first(where: { $0.lessons.contains { $0.id == lesson.id } }) else { return [] }
        let list = units(in: home.track).flatMap { $0.lessons }
        let above = Set(list.prefix { $0.id != lesson.id }.flatMap { $0.skillIds })
        var named: [String] = []
        for id in lesson.skillIds {
            for wanted in skill(id)?.prerequisites ?? []
            where !lesson.skillIds.contains(wanted) && !above.contains(wanted) && !named.contains(wanted) {
                named.append(wanted)
            }
        }
        return named
    }

    /// The track whose lessons teach a skill, for "Builds on: Intervals, in Music theory".
    public func track(teaching skillId: String) -> Track? {
        units.first { $0.lessons.contains { $0.skillIds.contains(skillId) } }?.track
    }

    /// Lessons that teach a skill a song uses.
    public func lessons(for song: SongEntry) -> [Lesson] {
        lessons.filter { !Set($0.skillIds).isDisjoint(with: song.skillIds) }
    }
    /// Songs that use a skill a lesson teaches, easiest first.
    public func songs(for lesson: Lesson) -> [SongEntry] {
        songs.filter { !Set($0.skillIds).isDisjoint(with: lesson.skillIds) }
    }

    /// Checks that everything in the pack refers to things that exist and that every question has a valid answer.
    public func validate() -> [ContentProblem] {
        var problems: [ContentProblem] = []
        let skillIds = Set(skills.map { $0.id })
        let songIds = Set(songs.map { $0.id })
        var seen: Set<String> = []
        for s in skills {
            for p in s.prerequisites where !skillIds.contains(p) { problems.append(ContentProblem(file: "skills.json", message: "\(s.id) needs unknown skill \(p)")) }
        }
        for song in songs {
            if !seen.insert("song:" + song.id).inserted { problems.append(ContentProblem(file: song.id, message: "duplicate song id")) }
            for id in song.skillIds where !skillIds.contains(id) { problems.append(ContentProblem(file: song.id, message: "unknown skill \(id)")) }
            if !(1...6).contains(song.level) { problems.append(ContentProblem(file: song.id, message: "level must be 1–6")) }
            if !(1...6).contains(song.hintLevel) { problems.append(ContentProblem(file: song.id, message: "hint level must be 1–6")) }
            if song.origin == .bundled && song.style == nil { problems.append(ContentProblem(file: song.id, message: "no style for the song list's filter")) }
            // A song is shown as checked only with a sign-off; a review state that claims more is a content error.
            if song.origin == .bundled && song.reviewState != .draft && song.provenance?.isChecked != true {
                problems.append(ContentProblem(file: song.id, message: "marked \(song.reviewState.rawValue) without a musician's sign-off on every check"))
            }
            if let p = song.provenance {
                for name in p.checks.keys where !SongProvenance.checkNames.contains(name) {
                    problems.append(ContentProblem(file: song.id, message: "unknown check \(name)"))
                }
            }
        }
        for unit in units {
            for lesson in unit.lessons {
                if !seen.insert("lesson:" + lesson.id).inserted { problems.append(ContentProblem(file: unit.id, message: "duplicate lesson id \(lesson.id)")) }
                for id in lesson.skillIds where !skillIds.contains(id) { problems.append(ContentProblem(file: lesson.id, message: "unknown skill \(id)")) }
                for (i, block) in lesson.blocks.enumerated() {
                    let place = "\(lesson.id) block \(i + 1)"
                    switch block.type {
                    case .text: if (block.text ?? "").isEmpty { problems.append(ContentProblem(file: place, message: "empty text")) }
                    case .keyboard: if (block.keys ?? []).isEmpty { problems.append(ContentProblem(file: place, message: "keyboard with no keys")) }
                    case .scale:
                        if NoteName(block.scaleTonic ?? "") == nil || block.scaleType == nil { problems.append(ContentProblem(file: place, message: "scale needs a tonic and type")) }
                    case .chords, .listen:
                        if (block.chords ?? []).isEmpty && (block.keys ?? []).isEmpty { problems.append(ContentProblem(file: place, message: "nothing to show or play")) }
                        for c in block.chords ?? [] where NoteName(c.root) == nil { problems.append(ContentProblem(file: place, message: "bad chord root \(c.root)")) }
                    case .exercise:
                        guard let e = block.exercise else { problems.append(ContentProblem(file: place, message: "missing exercise")); continue }
                        problems.append(contentsOf: ContentPack.check(e).map { ContentProblem(file: place, message: $0) })
                        // A question about some bars: they have to be there, with something to show.
                        if block.songId != nil || block.notation != nil {
                            let music = QuestionMusic(block) { id in songs.first { $0.id == id } }
                            if music?.excerpt(handSize: .average).notes.isEmpty ?? true { problems.append(ContentProblem(file: place, message: "a question's music needs bars of a song or a line, and one hand")) }
                        }
                    case .generated:
                        guard let g = block.generator else { problems.append(ContentProblem(file: place, message: "missing generator")); continue }
                        let made = ExerciseGenerator.make(g, seed: 1)
                        if made.count < g.count { problems.append(ContentProblem(file: place, message: "generator made \(made.count) of \(g.count) questions")) }
                        for e in made { problems.append(contentsOf: ContentPack.check(e).map { ContentProblem(file: place, message: $0) }) }
                    case .songLink:
                        if !songIds.contains(block.songId ?? "") { problems.append(ContentProblem(file: place, message: "unknown song \(block.songId ?? "")")) }
                    case .checklist: if (block.items ?? []).isEmpty { problems.append(ContentProblem(file: place, message: "empty checklist")) }
                    case .phrase:
                        if let notation = block.notation {
                            do { _ = try TinyNotation.parse(notation) } catch {
                                problems.append(ContentProblem(file: place, message: "phrase notation: \(error)")); continue
                            }
                        }
                        guard let song = block.inlineSong ?? songs.first(where: { $0.id == block.songId }) else { problems.append(ContentProblem(file: place, message: "unknown song \(block.songId ?? "")")); continue }
                        guard let m = block.measures, m.count == 2, m[0] <= m[1], song.score.measures.indices.contains(m[0]), song.score.measures.indices.contains(m[1]) else {
                            problems.append(ContentProblem(file: place, message: "phrase needs [first, last] measures inside \(song.id)")); continue
                        }
                        if block.phraseMode == nil { problems.append(ContentProblem(file: place, message: "phrase needs a mode")) }
                        if block.loudness != nil, ListenLoudness.written(block.loudness, score: song.score, first: m[0], last: m[1]).isEmpty {
                            problems.append(ContentProblem(file: place, message: "loudness needs one number for each moment of a hand"))
                        }
                    }
                }
            }
        }
        return problems
    }

    static func check(_ e: Exercise) -> [String] {
        var out: [String] = []
        switch e.kind {
        case .choice, .earInterval, .earChord:
            guard let options = e.options, let answer = e.answer, options.indices.contains(answer) else { return ["\(e.id): needs options and a valid answer"] }
            if Set(options).count != options.count { out.append("\(e.id): repeated options") }
            if e.kind == .earInterval && (e.rootMidi == nil || e.semitones == nil) { out.append("\(e.id): needs notes to play") }
            if e.kind == .earChord && e.chord == nil { out.append("\(e.id): needs a chord to play") }
        case .playChord:
            if e.chord == nil || NoteName(e.chord!.root) == nil { out.append("\(e.id): needs a valid chord") }
        case .playProgression:
            if (e.chords ?? []).isEmpty { out.append("\(e.id): needs chords") }
        case .playScale:
            if NoteName(e.scaleTonic ?? "") == nil || e.scaleType == nil { out.append("\(e.id): needs a scale") }
        case .playInterval:
            if e.rootMidi == nil || e.semitones == nil { out.append("\(e.id): needs a start note and size") }
        case .playNote:
            // The key to press must be exactly the note drawn.
            guard let shown = e.staffNotes?.first.flatMap(SpelledPitch.init), shown.midi == e.rootMidi, e.staffNotes?.count == 1 else {
                out.append("\(e.id): needs one staff note matching the key to play"); break
            }
        }
        if let notes = e.staffNotes, notes.contains(where: { SpelledPitch($0) == nil }) { out.append("\(e.id): bad staff note") }
        return out
    }
}

/// Songs the learner has imported, kept as files in the app's own folder.
public struct ImportedSongStore: Sendable {
    public var folder: URL
    public init(folder: URL) { self.folder = folder }

    /// What is kept beside each imported score: the file's name (never its path), so a score with no title inside keeps
    /// the name it had when imported after the app restarts (audit finding 8, 16 December 2026; it became "Imported song").
    struct Record: Codable { var id: String; var filename: String; var importedAt: Date }

    private func scoreURL(_ id: String) -> URL { folder.appendingPathComponent("\(id).musicxml") }
    private func recordURL(_ id: String) -> URL { folder.appendingPathComponent("\(id).json") }

    /// The name a song takes from its file when the score has no title of its own: the file name without its extension.
    static func title(fromFilename filename: String) -> String {
        ((filename as NSString).lastPathComponent as NSString).deletingPathExtension
    }

    public func add(data: Data, filename: String, now: Date = Date()) throws -> SongEntry {
        let result = try ScoreImporter.importFile(data: data, filename: filename)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let id = "import-" + UUID().uuidString.prefix(8).lowercased()
        let name = (filename as NSString).lastPathComponent
        // Keep the readable XML (already unpacked if the file was compressed) and never the original path.
        try Data(result.displayXML.utf8).write(to: scoreURL(id), options: .atomic)
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(Record(id: id, filename: name, importedAt: now)).write(to: recordURL(id), options: .atomic)
        return SongEntry(id: id, origin: .imported, about: "Imported from \(name).", score: result.score, displayXML: result.displayXML)
    }

    public func loadAll() -> [SongEntry] {
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "musicxml" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return files.compactMap { url in
            let id = url.deletingPathExtension().lastPathComponent
            // Imports saved before the record existed have none: they keep the old generic name.
            let record = (try? Data(contentsOf: recordURL(id))).flatMap { try? decoder.decode(Record.self, from: $0) }
            let title = record.map { Self.title(fromFilename: $0.filename) } ?? "Imported song"
            guard let data = try? Data(contentsOf: url), let r = try? ScoreImporter.importXML(data, fallbackTitle: title) else { return nil }
            return SongEntry(id: id, origin: .imported, about: record.map { "Imported from \($0.filename)." } ?? "Imported score.",
                             score: r.score, displayXML: r.displayXML)
        }
    }

    public func delete(id: String) {
        try? FileManager.default.removeItem(at: scoreURL(id))
        try? FileManager.default.removeItem(at: recordURL(id))
    }
}
