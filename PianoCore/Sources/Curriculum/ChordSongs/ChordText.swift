import Foundation

/// Reads chords from text: a line typed on the page, or a whole page pasted from somewhere else. Only the chords, the
/// names of the parts ("Chorus") and a capo come out of it. The words are counted and let go of: nothing here keeps,
/// returns or logs them.
public enum ChordText {
    public struct Found: Hashable, Sendable {
        /// "Chorus", or nil for chords before any heading.
        public var name: String?
        public var boxes: [ChordSheet.Box]
    }

    public struct Reading: Hashable, Sendable {
        public var parts: [Found] = []
        /// Indexes into `parts`, as they are played.
        public var order: [Int] = []
        /// Chords read, once for each box.
        public var chords = 0
        /// Lines left out because they were not chords.
        public var linesLeftOut = 0
        public var capo: Int?
        /// Some was past the limit and was not read.
        public var cutShort = false
        /// Bars that held more chords than the beats can show evenly.
        public var crowded = false
        /// Headings that came back with no chords of their own and play the earlier part's.
        public var reused: [String] = []
        public init() {}
        public var isEmpty: Bool { parts.allSatisfy(\.boxes.isEmpty) }

        /// What happened, in one or two plain sentences.
        public var summary: String {
            guard chords > 0 else {
                return linesLeftOut > 0 ? "No chords found. \(ChordText.lines(linesLeftOut)) of words \(linesLeftOut == 1 ? "was" : "were") left out and not kept." : "No chords found."
            }
            var s = "\(chords) chord\(chords == 1 ? "" : "s") read."
            if linesLeftOut > 0 { s += " \(ChordText.lines(linesLeftOut)) of words \(linesLeftOut == 1 ? "was" : "were") left out and not kept." }
            if let name = reused.first { s += " \(name) had no chords written, so it plays the earlier ones." }
            if crowded { s += " Some bars had more chords than fit evenly: check their lengths." }
            if cutShort { s += " It was too long to read to the end." }
            return s
        }
    }

    static func lines(_ n: Int) -> String { "\(n) line\(n == 1 ? "" : "s")" }

    /// More than this is not a page of chords.
    public static let mostCharacters = 20_000

    /// What was pasted: a page, or a line. Small letters count only when the page has no chords in capitals, and even
    /// then a line with any other word in it is words, so none of them can end up in the song.
    public static func readPasted(_ text: String, beats: ChordSheet.Beats = .four) -> Reading {
        let page = read(text, beats: beats)
        guard page.isEmpty else { return page }
        let small = read(text, beats: beats, typed: false, anyCase: true)
        return small.isEmpty ? page : small
    }

    /// - Parameter typed: one line typed on the page. Small letters count as chords ("em g7"), and a word that is no
    ///   chord becomes a marked box instead of being left out, unless most of the line is words. A pasted page is
    ///   stricter, as it holds words too.
    public static func read(_ text: String, beats: ChordSheet.Beats = .four, typed: Bool = false) -> Reading {
        read(text, beats: beats, typed: typed, anyCase: typed)
    }

    /// What one box is given when its chord is typed: one name, or nil for several of them or for words.
    public static func oneName(_ text: String) -> String? {
        if ChordReading.read(text, anyCase: true).help == nil { return text.filter { !$0.isWhitespace } }
        let boxes = read(text, typed: true).parts.first?.boxes ?? []
        return boxes.count == 1 ? boxes[0].text : nil
    }

    private static func read(_ text: String, beats: ChordSheet.Beats, typed: Bool, anyCase: Bool) -> Reading {
        var out = Reading()
        out.cutShort = text.count > mostCharacters
        let pageLines = text.prefix(mostCharacters).split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        let letters = !typed && sectionLetters(pageLines, beats: beats)
        var current: Int?
        // Headings with nothing under them yet, and how often each is played.
        var waiting: (name: String, times: Int)?
        var total = 0

        func settle() {
            // A heading with no chords of its own plays the earlier part of that name ("Verse 2" plays "Verse 1").
            guard let w = waiting else { return }
            waiting = nil
            let stem = ChordSheet.stem(w.name)
            guard let i = out.parts.firstIndex(where: { $0.name == w.name }) ?? out.parts.lastIndex(where: { $0.name.map(ChordSheet.stem) == stem }) else { return }
            if out.parts[i].name != w.name, !out.reused.contains(w.name) { out.reused.append(w.name) }
            out.order += Array(repeating: i, count: w.times)
        }

        for raw in pageLines {
            var line = raw
            guard !line.isEmpty else { continue }
            if let fret = capo(line) { if out.capo == nil { out.capo = fret }; continue }
            if isTuning(line) { out.linesLeftOut += 1; continue }
            if let (name, times, rest) = letters ? sectionLetter(line) ?? heading(line) : heading(line) {
                settle()
                waiting = (name, times)
                current = nil
                line = rest
                if line.isEmpty { continue }
            }
            guard let (boxes, crowded) = chords(line, beats: beats, typed: typed, anyCase: anyCase, before: current.map { out.parts[$0].boxes } ?? []) else {
                out.linesLeftOut += 1
                continue
            }
            if boxes.isEmpty { continue }
            out.crowded = out.crowded || crowded
            let i: Int
            if let c = current { i = c } else {
                i = out.parts.count
                out.parts.append(Found(name: waiting?.name, boxes: []))
                out.order += Array(repeating: i, count: waiting?.times ?? 1)
                waiting = nil
                current = i
            }
            let room = ChordSheet.mostBars * 2 - total
            if boxes.count > room { out.cutShort = true }
            out.parts[i].boxes += boxes.prefix(max(room, 0))
            total += min(boxes.count, max(room, 0))
        }
        settle()
        mergeSame(&out)
        out.chords = out.parts.reduce(0) { $0 + $1.boxes.count }
        return out
    }

    /// Two parts with the same chords are one part played twice: a page that writes the chorus out each time still
    /// makes one chorus. Two parts with one name and other chords become "Verse" and "Verse 2".
    private static func mergeSame(_ out: inout Reading) {
        var kept: [Found] = [], at: [Int] = []
        for p in out.parts {
            if let i = kept.firstIndex(where: { $0.boxes == p.boxes && ($0.name.map(ChordSheet.stem) == p.name.map(ChordSheet.stem)) }) {
                // "Verse 1" and "Verse 2" with the same chords are both "Verse".
                if kept[i].name != p.name, let n = kept[i].name {
                    let stem = ChordSheet.stem(n)
                    if !kept.contains(where: { $0.name == stem }) { kept[i].name = stem }
                }
                at.append(i)
            } else {
                at.append(kept.count)
                kept.append(p)
            }
        }
        out.parts = kept
        out.order = out.order.map { at[$0] }
    }

    // MARK: One line

    /// The boxes of a line of chords, or nil when the line is words. An empty list is a line of signs alone.
    static func chords(_ line: String, beats: ChordSheet.Beats, typed: Bool, anyCase: Bool? = nil, before: [ChordSheet.Box] = []) -> (boxes: [ChordSheet.Box], crowded: Bool)? {
        let anyCase = anyCase ?? typed
        var text = line
        for (a, b) in [("│", "|"), ("｜", "|"), ("‖", "|"), ("||", "|"), ("|", " | "), ("\u{00A0}", " "), ("\t", " "), ("→", " "), (",", " "), ("×", "x"), (";", " ")] {
            text = text.replacingOccurrences(of: a, with: b)
        }
        // Chords set inside the words, "[G]la la [D]la": the brackets hold the chords and the rest is words.
        if !typed, let inside = bracketed(text) { text = inside }
        var words = text.split(separator: " ").map(String.init)
        // A remark in brackets, "(let it ring)", is not a chord: it goes, unless it is "(G)" or "(x2)".
        words = withoutRemarks(words)
        // "Em /// C ///": strokes written together are as many beats.
        words = words.flatMap { w in w.count > 1 && w.allSatisfy { $0 == "/" } ? w.map(String.init) : [w] }
        words = withKindsJoined(words, anyCase: anyCase)
        // "G-D-Em" typed without spaces.
        words = words.flatMap { w -> [String] in
            guard w.contains("-"), ChordReading.read(w, anyCase: anyCase).help != nil else { return [w] }
            let bits = w.split(separator: "-").map(String.init)
            return bits.count > 1 && bits.allSatisfy { ChordReading.read($0, anyCase: anyCase).help == nil } ? bits : [w]
        }
        guard !words.isEmpty else { return nil }

        enum Token { case chord(String), bar, repeatStart, repeatEnd, same, beat, times(Int), skip }
        var tokens: [Token] = []
        var known = 0, meant = 0, other = 0
        for w in words {
            switch w {
            case "|": tokens.append(.bar)
            case ":": tokens.append(.skip)      // from "|:" and ":|", told apart below
            case "%", "‰", "·/·", "./.": tokens.append(.same)
            case "/", ".", "\\": tokens.append(.beat)
            case "-", "–", "—", "~", ">", "...", "…", "*", "[", "]": tokens.append(.skip)
            default:
                if let n = times(w) { tokens.append(.times(n)); continue }
                let reading = ChordReading.read(w, anyCase: anyCase)
                if reading.help == nil { known += 1; meant += 1; tokens.append(.chord(w)) }
                else if ChordReading.looksLikeChord(w) { meant += 1; tokens.append(.chord(w)) }
                else { other += 1; tokens.append(.chord(w)) }
            }
        }
        // On a pasted page every word must be a chord. Typed, one that is not is marked, so a slip can be mended; a
        // line that is mostly other words is words there too (a pasted line can land there), unless it is a single try.
        guard meant > 0 || (typed && other == 1 && words.count == 1) else {
            return other == 0 && !tokens.isEmpty && words.allSatisfy({ $0.count <= 3 }) && known == 0 && tokens.contains(where: { if case .same = $0 { return true }; return false }) ? sameAgain(before) : nil
        }
        guard other == 0 || (typed && (other <= meant || words.count == 1)) else { return nil }

        // "|:" and ":|" came apart at the bar lines: a ":" next to one makes it a repeat sign.
        var signs: [Token] = []
        for (i, w) in words.enumerated() {
            if w == ":" { continue }
            if w == "|", i + 1 < words.count, words[i + 1] == ":" { signs.append(.repeatStart); continue }
            if w == "|", i > 0, words[i - 1] == ":" { signs.append(.repeatEnd); continue }
            signs.append(tokens[i])
        }

        var boxes: [ChordSheet.Box] = []
        var crowded = false
        let most = ChordSheet.mostBars * 2
        /// The line so far, played `times` times. "x16 x16 x16" would soon fill the iPad's memory: it stops at the most a
        /// song can hold.
        func again(_ times: Int) {
            let line = boxes
            for _ in 0..<(times - 1) where boxes.count <= most { boxes += line }
        }
        let hasBars = words.contains("|")
        if hasBars {
            var bar: [(name: String, beats: Int)] = []
            var same = false
            var start = 0            // where a repeat goes back to
            var latest = lastBar(of: before)
            func close() {
                defer { bar = []; same = false }
                if same, bar.isEmpty { boxes += latest; return }
                guard !bar.isEmpty else { return }
                let (made, tight) = lengths(bar, beats: beats)
                crowded = crowded || tight
                boxes += made; latest = made
            }
            for s in signs {
                switch s {
                case .chord(let n): bar.append((n, 1))
                case .beat: if !bar.isEmpty { bar[bar.count - 1].beats += 1 }
                case .same: same = true
                case .bar: close()
                case .repeatStart: close(); start = boxes.count
                case .repeatEnd: close(); if boxes.count <= most { boxes += boxes[start...] }; start = boxes.count
                case .times(let n): close(); again(n)
                case .skip: break
                }
            }
            close()
        } else {
            for s in signs {
                switch s {
                case .chord(let n): boxes.append(ChordSheet.Box(n))
                case .same: if let last = boxes.last ?? before.last { boxes.append(last) }
                case .times(let n): again(n)
                default: break
                }
            }
        }
        return (Array(boxes.prefix(most)), crowded)
    }

    /// "C maj7  A m7" with a space inside the name: a kind goes with the bare root before it.
    private static func withKindsJoined(_ words: [String], anyCase: Bool) -> [String] {
        var out: [String] = []
        for w in words {
            if let root = out.last, w.first?.isLetter == true, ChordReading.isBareRoot(root, anyCase: anyCase),
               ChordReading.read(w, anyCase: anyCase).help != nil, ChordReading.isKind(w) {
                out[out.count - 1] = root + w
            } else { out.append(w) }
        }
        return out
    }

    private static func sameAgain(_ before: [ChordSheet.Box]) -> (boxes: [ChordSheet.Box], crowded: Bool)? {
        let last = lastBar(of: before)
        return last.isEmpty ? nil : (last, false)
    }

    /// The boxes of the last full bar.
    private static func lastBar(of boxes: [ChordSheet.Box]) -> [ChordSheet.Box] {
        guard let last = boxes.last else { return [] }
        if last.length >= 4 { return [ChordSheet.Box(last.text)] }
        var out: [ChordSheet.Box] = [], sum = 0
        for b in boxes.reversed() where sum < 4 && b.length < 4 { out.insert(b, at: 0); sum += b.length }
        return out
    }

    /// The chords of one bar and how the bar is shared: evenly, or by the beat strokes written after them ("G / / D").
    private static func lengths(_ bar: [(name: String, beats: Int)], beats: ChordSheet.Beats) -> ([ChordSheet.Box], Bool) {
        func box(_ i: Int, _ length: Int) -> ChordSheet.Box { ChordSheet.Box(bar[i].name, length: length) }
        if bar.count == 1 { return ([box(0, 4)], false) }
        let counted = bar.reduce(0) { $0 + $1.beats }
        if beats == .four, counted == 4, counted > bar.count { return (bar.indices.map { box($0, bar[$0].beats) }, false) }
        switch (beats, bar.count) {
        case (.three, 2): return ([box(0, bar[0].beats == 1 && bar[1].beats == 2 ? 1 : 2), box(1, 2)], false)
        case (.three, 3): return (bar.indices.map { box($0, 1) }, false)
        case (_, 2): return ([box(0, 2), box(1, 2)], false)
        case (.four, 3): return ([box(0, 2), box(1, 1), box(2, 1)], true)
        case (.four, 4): return (bar.indices.map { box($0, 1) }, false)
        default: return (bar.indices.map { box($0, beats == .six ? 2 : 1) }, true)
        }
    }

    /// "x2", "2x", "(x2)" → 2.
    private static func times(_ word: String) -> Int? {
        let s = word.lowercased().filter { $0 != "(" && $0 != ")" && $0 != "." }
        guard s.count >= 2, s.count <= 3 else { return nil }
        let n = s.hasPrefix("x") ? Int(s.dropFirst()) : s.hasSuffix("x") ? Int(s.dropLast()) : nil
        guard let n, (1...16).contains(n) else { return nil }
        return n
    }

    private static func withoutRemarks(_ words: [String]) -> [String] {
        var out: [String] = [], inside: [String] = []
        var open = false
        for w in words {
            if !open, w.hasPrefix("("), !w.contains(")") { open = true; inside = [w]; continue }
            if open {
                inside.append(w)
                if w.contains(")") {
                    open = false
                    // "(G D)": chords played once more, or softly. They count.
                    let bare = inside.map { $0.filter { $0 != "(" && $0 != ")" } }.filter { !$0.isEmpty }
                    if bare.allSatisfy({ ChordReading.read($0).help == nil || times($0) != nil }) { out += bare }
                    inside = []
                }
                continue
            }
            if w.hasPrefix("("), w.hasSuffix(")"), times(w) == nil {
                let bare = String(w.dropFirst().dropLast())
                if ChordReading.read(bare).help == nil { out.append(bare) }
                continue
            }
            out.append(w)
        }
        return out + inside
    }

    /// The chords of a line that sets them inside the words in square brackets. Nil for any other line.
    private static func bracketed(_ line: String) -> String? {
        guard line.contains("[") else { return nil }
        var names: [String] = []
        for piece in line.split(separator: "[").dropFirst(line.hasPrefix("[") ? 0 : 1) {
            guard let end = piece.firstIndex(of: "]") else { return nil }
            let name = String(piece[..<end])
            guard ChordReading.looksLikeChord(name) else { return nil }
            names.append(name)
        }
        return names.isEmpty ? nil : names.joined(separator: " ")
    }

    // MARK: Headings, capo and tuning

    /// "[A]" alone on its line, on a page that writes its chords without brackets, names a section, not a chord.
    private static func sectionLetter(_ line: String) -> (name: String, times: Int, rest: String)? {
        guard line.count == 3, line.hasPrefix("["), line.hasSuffix("]"), let c = line.dropFirst().first, "ABCDEFG".contains(c) else { return nil }
        return ("Part \(c)", 1, "")
    }

    private static func sectionLetters(_ lines: [String], beats: ChordSheet.Beats) -> Bool {
        guard lines.contains(where: { sectionLetter($0) != nil }) else { return false }
        let others = lines.filter { sectionLetter($0) == nil }
        return !others.contains { bracketed($0) != nil }
            && others.contains { heading($0) == nil && chords($0, beats: beats, typed: false, anyCase: false).map { !$0.boxes.isEmpty } ?? false }
    }

    /// The parts of a song as pages name them, and what the app calls each. Only these names are kept: whatever else
    /// a heading says (who sings it) goes with the words.
    private static let sections: [(words: String, name: String)] = [
        ("pre-chorus", "Pre-chorus"), ("pre chorus", "Pre-chorus"), ("prechorus", "Pre-chorus"), ("post-chorus", "Post-chorus"),
        ("post chorus", "Post-chorus"), ("chorus", "Chorus"), ("refrain", "Chorus"), ("verse", "Verse"), ("strophe", "Verse"), ("bridge", "Bridge"),
        ("middle eight", "Bridge"), ("middle 8", "Bridge"), ("intro", "Intro"), ("introduction", "Intro"), ("outro", "Ending"), ("ending", "Ending"),
        ("coda", "Ending"), ("instrumental", "Instrumental"), ("interlude", "Interlude"), ("solo", "Solo"), ("break", "Break"),
        ("riff", "Riff"), ("hook", "Hook"), ("tag", "Tag"),
    ]

    /// "[Verse 2]", "Chorus:", "Chorus x2", "Intro: G D Em C" → the part's name, how often it is played, and what is
    /// left of the line. Any other line in square brackets is a heading of a kind the app does not know: "Part".
    static func heading(_ line: String) -> (name: String, times: Int, rest: String)? {
        var s = line
        var rest = ""
        var marked = false
        if s.hasPrefix("["), let end = s.firstIndex(of: "]") {
            let inside = String(s[s.index(after: s.startIndex)..<end])
            if ChordReading.looksLikeChord(inside) { return nil }
            rest = String(s[s.index(after: end)...]).trimmingCharacters(in: .whitespaces)
            s = inside
            marked = true
        } else if let colon = s.firstIndex(of: ":"), s[..<colon].count <= 24, !s[..<colon].contains("|") {
            rest = String(s[s.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            s = String(s[..<colon])
            marked = true
        }
        let low = s.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " -=*_#.()"))
        let square = line.hasPrefix("[")
        guard let found = sections.first(where: { low.hasPrefix($0.words) }) ?? (square ? sections.first { low.contains($0.words) } : nil) else {
            guard square else { return nil }
            return ("Part", 1, rest)
        }
        var tail = low.hasPrefix(found.words) ? String(low.dropFirst(found.words.count)) : ""
        // A word that only starts like a heading ("Versed", "Breaking") is a word.
        if let c = tail.first, c.isLetter { if square { tail = "" } else { return nil } }
        var number: Int?, played = 1, strange = false
        for w in tail.split(whereSeparator: { " ,:-()".contains($0) }).map(String.init) {
            if let n = times(w) { played = n } else if let n = Int(w), (1...20).contains(n) { number = number ?? n } else { strange = true }
        }
        // Without brackets or a colon, a heading is alone on its line: "Chorus", "Verse 2", "CHORUS x2".
        if strange && !marked { return nil }
        if let t = times(rest) { played = t; rest = "" }
        return (number.map { "\(found.name) \($0)" } ?? found.name, played, rest)
    }

    /// "Capo 2", "Capo: 3rd fret", "(capo on 2)" → the fret.
    static func capo(_ line: String) -> Int? {
        let low = line.lowercased()
        guard line.count <= 60, let word = low.range(of: "capo") else { return nil }
        if word.lowerBound > low.startIndex, low[low.index(before: word.lowerBound)].isLetter { return nil }
        let digits = low[word.upperBound...].drop { !$0.isNumber }.prefix { $0.isNumber }
        guard let n = Int(digits), (1...11).contains(n) else { return nil }
        return n
    }

    /// "Tuning: E A D G B E", or six notes that are only a guitar's strings.
    static func isTuning(_ line: String) -> Bool {
        let low = line.lowercased()
        if low.contains("tuning") || low.contains("tuned") { return true }
        let notes = low.split { " -,".contains($0) }.map { $0.filter { $0 != "#" && $0 != "♯" && $0 != "♭" } }
        guard notes.count == 6, notes.allSatisfy({ $0.count == 1 }) else { return false }
        return ["eadgbe", "dadgbe", "dadgad", "dgcfad"].contains(notes.joined())
    }
}

extension ChordSheet {
    /// Puts what was read on the page. Chords with no heading go in `part` (after what is there); parts with a name
    /// become parts of their own. A first part still empty gives way to them. Returns the id of the part to look at.
    @discardableResult
    public mutating func add(_ reading: ChordText.Reading, to part: String?) -> String? {
        guard !reading.isEmpty else { return nil }
        let target = part.flatMap { id in parts.firstIndex { $0.id == id } } ?? parts.indices.last
        if let fret = reading.capo { capo = fret }
        if reading.parts.count == 1, reading.parts[0].name == nil, let t = target {
            parts[t].boxes += reading.parts[0].boxes
            return parts[t].id
        }
        // The pages's own order, unless something was here already: then it follows that.
        if isEmpty { parts = []; order = [] }
        var ids: [String?] = []
        for found in reading.parts {
            let id = addPart(named: found.name ?? "Part", boxes: found.boxes)
            if id != nil { order.removeLast() }
            ids.append(id)
        }
        order += reading.order.compactMap { ids[$0] }
        return ids.first ?? nil
    }
}
