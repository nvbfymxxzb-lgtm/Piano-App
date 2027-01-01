import Foundation
import MusicModel
import PracticeEngine

/// One sentence or heading of a lesson, with what it is about, so that it can be checked against the notes.
public struct TeachLine: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case title, line, trick
        /// How the hand gets along the keys, and why that way.
        case move
    }
    public var kind: Kind
    public var text: String
    /// The hand it speaks of; nil for both.
    public var hand: Hand?
    /// The bars it speaks of, when it names none.
    public var bars: ClosedRange<Int>

    /// "Left hand:", to stand before a line shown away from its hand's own card. Without it "Only two chords" would be
    /// said of the whole song. Nil when it speaks of both, or names its hand itself.
    public var handName: String? {
        guard let hand, text.range(of: "(left|right) hand", options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
        return hand == .left ? "Left hand:" : "Right hand:"
    }
    /// The whole sentence, with its hand.
    public var full: String { handName.map { "\($0) \(text)" } ?? text }
}

/// What a Look step shows.
public struct TeachCard: Hashable, Sendable {
    public var hand: Hand?
    public var title: TeachLine
    public var lines: [TeachLine]
    public var trick: TeachLine?
    /// The one thing to remember about the hand's moves, and where it goes, for the picture (`TeachMoves`).
    public var move: TeachLine?
    public var route: TeachRoute?
    /// Each different shape once, in the order they come, for the pictures of the keys.
    public var shapes: [TeachShape]
    /// One box for each shape, over all the card's bars.
    public var strip: [TeachCell]
    /// No pattern was found, and the card says so.
    public var isHonest = false

    public var allLines: [TeachLine] { [title] + lines + [trick, move].compactMap { $0 } }
}

public struct TeachStep: Hashable, Sendable, Identifiable {
    public enum Kind: String, Hashable, Sendable {
        case look, find
        /// The song's own step (`songStep`).
        case play
        /// A bar or two of the song that has no step of its own.
        case piece
        case turn
    }
    /// For a step of the song its own id, else one made of its bars and hand.
    public var id: String
    public var kind: Kind
    public var title: String
    public var bars: ClosedRange<Int>
    public var hand: HandSelection
    public var mode: PracticeMode
    public var tempoPercent: Int
    /// The step of the song it is, whose tick it earns.
    public var songStep: String?
    public var card: TeachCard?
    /// One line about the hands together.
    public var line: TeachLine?
    /// Find and turn: what goes down together, one after the other, and which box of the strip each belongs to.
    public var drill: [[TeachKey]] = []
    public var drillCells: [TeachCell] = []
    public var drillBox: [Int] = []
    /// Find and turn: not shapes, but one key for each place the hand goes to, and the way from one to the next.
    public var route: TeachRoute?
}

public struct TeachLesson: Hashable, Sendable, Identifiable {
    public var number: Int
    public var bars: ClosedRange<Int>
    /// "Bars 1–4", "The whole song".
    public var title: String
    public var summary: String
    public var minutes: Int
    public var steps: [TeachStep]
    /// The hardest of the song's hard parts in these bars, for one line that opens its page. Never taught twice.
    public var hardPart: String?
    public var hardLine: TeachLine?
    /// Nothing but its own steps decides it: the first step's place in the song.
    public var id: String
    /// The hand it begins with; the left where one card speaks of both.
    public var leads: Hand { steps.lazy.compactMap { $0.card?.hand }.first ?? .left }
}

/// "Teach me this song": what it is made of, and its lessons.
public struct TeachPlan: Sendable {
    public var songId: String
    /// "It is 16 bars long, but there is less to learn than that:"
    public var intro: String
    public var map: [TeachLine]
    /// The most telling line, for the song's page.
    public var headline: TeachLine?
    public var lessons: [TeachLesson]
    /// Each hand's boxes, bar by bar.
    public var cells: [Hand: [TeachCell]]
    /// How each hand moves, through the whole song.
    public var ways: [Hand: [TeachWayPart]] = [:]
    /// Every sentence, for the checker.
    public var lines: [TeachLine] {
        var out = map
        for h in [Hand.left, .right] { out += (ways[h] ?? []).map(\.line) }
        for l in lessons { for s in l.steps { out += (s.card?.allLines ?? []) + (s.line.map { [$0] } ?? []) } }
        return out
    }

    /// "12", and "X1" or "12a" as some programs number the bars they put in between.
    static let barNumber = "[0-9X][0-9A-Za-z]*"

    /// Nil for a song with nothing to play, and for an imported one whose bars cannot be told apart by their numbers:
    /// every sentence names its bars.
    public static func make(_ song: SongEntry, handSize: HandSize = .average) -> TeachPlan? {
        guard song.score.notes.contains(where: \.isAttack), !song.phrases.isEmpty else { return nil }
        let numbers = song.score.measures.filter { !$0.isPickup }.map(\.number)
        guard Set(numbers).count == numbers.count, numbers.allSatisfy({ $0.range(of: "^\(TeachPlan.barNumber)$", options: .regularExpression) != nil }) else { return nil }
        return TeachMaker(song, handSize: handSize).plan()
    }
}

/// What is said about one hand in some bars.
struct TeachStory {
    var title: TeachLine
    var lines: [TeachLine] = []
    var trick: TeachLine?
    var shapes: [TeachShape] = []
    /// How simple it is to say, 0 the simplest: the hand to start with.
    var weight: Int
    var drill: (keys: [[TeachKey]], cells: [TeachCell], box: [Int])?
    var isHonest = false
    /// Nothing holds the whole stretch together: it is played two bars at a time first.
    var inPieces = false
    /// The shapes were found on the keys in an earlier lesson.
    var knowsShapes = false
}

struct TeachMaker {
    let song: SongEntry
    let score: Score
    let finder: TeachFinder
    let words: TeachWords
    let outline: PieceOutline
    let handSize: HandSize
    let moves: TeachMovesFinder

    init(_ song: SongEntry, handSize: HandSize) {
        self.song = song; self.handSize = handSize
        // The fingers the music, the keys and the captions show.
        score = song.numberedScore(handSize: handSize)
        let names = song.printedNames.mapValues { TeachMaker.name($0) }
        finder = TeachFinder(score: score, right: TeachHand(.right, score: score, names: names), left: TeachHand(.left, score: score, names: names))
        words = TeachWords(score: score)
        outline = PieceOutline.make(song)
        // From the score as it is: the app's numbers for chords are told apart from the music's there.
        moves = TeachMovesFinder(score: song.score, moments: TeachHand.moments(song, score: song.score, handSize: handSize), finder: finder)
    }

    static func name(_ h: HarmonyLabel) -> String {
        h.rootStep.letter + SpelledPitch.accidentalText(h.rootAlter) + h.text + (h.bassStep.map { "/" + $0.letter + SpelledPitch.accidentalText(h.bassAlter) } ?? "")
    }

    /// The music writes G/B where the boxes say G. Said once, on the first card that has one and room for a line.
    private func explainFirstSlash(_ lessons: inout [TeachLesson]) {
        for l in lessons.indices {
            for s in lessons[l].steps.indices {
                guard let card = lessons[l].steps[s].card, let hand = card.hand, card.lines.count < 3 else { continue }
                for cell in card.strip {
                    guard let shape = cell.shape, shape.kind == .chord, let bass = shape.keys.first?.name else { continue }
                    let bars = lessons[l].steps[s].bars, written = "\(cell.label)/\(bass)"
                    guard song.chordNames.contains(where: { $0.position.measureIndex == cell.bar && $0.position.onset == cell.onset && $0.chord.symbol == written }) else { continue }
                    lessons[l].steps[s].card?.lines.append(line(.line, "Where the music says \(written), it is this \(cell.label), with \(bass) at the bottom.", hand, bars))
                    return
                }
            }
        }
    }

    // MARK: One hand

    func line(_ kind: TeachLine.Kind, _ text: String, _ hand: Hand?, _ r: ClosedRange<Int>) -> TeachLine { TeachLine(kind: kind, text: text, hand: hand, bars: r) }

    func story(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachStory? {
        let h = finder.part(hand), bars = finder.playing(hand, r), strikes = h.strikes(bars)
        guard !bars.isEmpty else { return nil }
        // A note or a chord, and rests.
        if strikes.count == 1 {
            let k = strikes[0].keys
            // The same key, held through every bar on the way.
            let held = r.filter { $0 > bars[0] }.prefix { b in h.music[b].contains { !$0.attack && $0.midi == k[0].midi } }.last
            var s = TeachStory(title: line(.title, k.count == 1 ? "Only one note" : "Only one chord", hand, r), weight: 0)
            if k.count == 1 { s.lines = [line(.line, "It is \(k[0].name) in \(words.bars(bars))\(held.map { ", held into \(words.bars([$0]))" } ?? "").", hand, r)] }
            return s
        }
        let shapes = shapeStory(hand, r), links = finder.links(hand, r)
        // Half of it or more was learned before: that is the thing to say.
        let known = linkLines(links, shapes == nil ? 3 : 2, hand, r), here = finder.known(hand, r).flatMap { Array($0.here) }
        if !known.isEmpty, here.count * 2 >= bars.count {
            let rest = bars.filter { !here.contains($0) }
            var s = TeachStory(title: rest.isEmpty ? line(.title, "You know all of this", hand, r) : newTitle(links, hand, r), lines: known, weight: 2)
            if let shapes {
                s.shapes = shapes.shapes; s.drill = shapes.drill; s.knowsShapes = true
                if var l = shapes.lines.last(where: { $0.text.contains(":") }), !rest.isEmpty {
                    let noun = finder.shapes(hand, bars).map { TeachWords.noun($0.noun, 2) } ?? "places"
                    if l.text.hasPrefix("In order:") { l.text = "The \(noun) in order:" + l.text.dropFirst(9) }
                    // "The places in order: B, C, G, C, Cm." has notes and a chord in one row: nobody can use that.
                    if noun != "places" || shapes.shapes.allSatisfy({ $0.label.dropFirst().allSatisfy { "♯♭𝄪".contains($0) } }) { s.lines.append(l) }
                }
            }
            return s
        }
        if var s = shapes {
            if s.lines.count < 2, shapes?.shapes.count != 1 { s.lines += known.prefix(2 - s.lines.count) }
            return s
        }
        return tuneStory(hand, r, links)
    }

    /// "Only bars 17 and 18 are new": the bars like no earlier one, in this lesson or before it.
    func newTitle(_ links: [TeachLink], _ hand: Hand, _ r: ClosedRange<Int>) -> TeachLine {
        let new = finder.new(hand, r, links)
        return line(.title, new.isEmpty ? "Every bar here is like an earlier one" : "Only \(words.bars(new)) \(new.count == 1 ? "is" : "are") new", hand, r)
    }

    /// The earlier bars these are, the simplest first and in the order they come; two bars that only come back share a line.
    func linkLines(_ links: [TeachLink], _ most: Int, _ hand: Hand, _ r: ClosedRange<Int>) -> [TeachLine] {
        var out: [String] = [], same: [TeachLink] = [], left = links
        // Rests and one held note are no news.
        left.removeAll { l in l.kind == .same && !l.here.contains { finder.part(hand).bars[$0].count > 1 } }
        for l in left where l.kind == .same { if same.count < 2, !same.contains(where: { $0.there == l.there }) { same.append(l) } }
        // Three in a row that go on alike are one thing to know.
        if let c = finder.chain(hand, r), let said = words.line(c) {
            out.append(said)
            left.removeAll { l in l.here.allSatisfy { $0 > c.bars[0] && $0 <= c.bars.last! } && l.there.upperBound == l.here.lowerBound - 1 }
            same.removeAll { !left.contains($0) }
        }
        if !same.isEmpty {
            let parts = same.map(words.link)
            // "Bar 9 is bar 5 again, and bar 12 is bar 4."
            out.append(parts.count == 1 ? parts[0] + "." : "\(parts[0]), and \(parts[1].prefix(1).lowercased() + parts[1].dropFirst().dropLast(" again".count)).")
        }
        out += left.filter { $0.kind != .same }.sorted { ($0.isOpening ? 1 : 0, $0.here.lowerBound) < ($1.isOpening ? 1 : 0, $1.here.lowerBound) }.map { words.link($0) + "." }
        return out.prefix(most).map { line(.line, $0, hand, r) }
    }

    /// The shapes a hand goes through, and how it moves in them.
    func shapeStory(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachStory? {
        let bars = finder.playing(hand, r)
        guard let order = finder.cycle(hand, r) ?? finder.order(hand, r), let shapes = finder.shapes(hand, bars) else { return nil }
        // Long notes side by side are a line, not places to go to; so are notes that go by two moves in turn.
        if shapes.noun == .key, finder.byStep(hand, r) != nil || finder.zigzag(hand, r) != nil { return nil }
        let move = finder.movement(hand, r)
        var named: TeachMove?, n = 0
        if let move, case .movement(let m, let i, _) = move.what { named = m; n = i }
        var s: TeachStory
        switch named {
        case .together(let t)?, .sameKey(let t)?:
            guard let title = headed(order, hand, r) else { return nil }
            s = TeachStory(title: title, lines: [said(order, hand, r)].compactMap { $0 }, weight: shapes.distinct.count <= 2 ? 0 : 1)
            if n == bars.count, shapes.cells.count == bars.count {
                let text = shapes.distinct.count > 1 ? "Each one is played \(TeachWords.times(t))."
                    : shapes.noun == .place ? "\(TeachWords.capital(TeachWords.times(t))) in every bar." : "It is \(shapes.distinct[0]), \(TeachWords.times(t)) in every bar."
                if shapes.distinct.count == 1 { s.lines = [] }
                s.lines.append(line(.line, text, hand, r))
            }
        case .some:
            guard let title = headed(move, hand, r) else { return nil }
            s = TeachStory(title: title, weight: shapes.distinct.count <= 2 ? 1 : 2)
            if case .rocking? = named, let l = said(move, hand, r) { s.lines.append(l) }
            if let l = orderInMovement(order, shapes, hand, r) { s.lines.append(l) }
        case nil:
            // A long note at a time is a line to follow only while there are not too many.
            guard let title = headed(order, hand, r), !(shapes.noun == .key && shapes.labels.count > 8) else { return nil }
            s = TeachStory(title: title, lines: [said(order, hand, r)].compactMap { $0 }, weight: shapes.distinct.count <= 2 ? 0 : 1)
            // The strip has the names; how they lie says more.
            if shapes.noun == .key, shapes.distinct.count > 2, let l = said(finder.pairs(hand, r), hand, r) { s.lines = [l] }
            if let walk = headed(finder.bassWalks(hand, r), hand, r), shapes.distinct.count >= 4 { s.lines.append(line(.line, walk.text + ".", hand, r)) }
        }
        let tricks = finder.trick(hand, r)
        let two = tricks.count >= 2 ? tricks.dropFirst().lazy.compactMap { words.twoTricks(tricks[0], $0) }.first : nil
        s.trick = (two ?? tricks.first.flatMap { words.line($0) }).map { line(.trick, $0, hand, r) }
        var seen: Set<String> = []
        s.shapes = shapes.cells.compactMap(\.shape).filter { seen.insert($0.label).inserted }
        s.drill = drill(shapes)
        return s
    }

    func said(_ f: TeachFinding?, _ hand: Hand, _ r: ClosedRange<Int>) -> TeachLine? { f.flatMap { words.line($0) }.map { line(.line, $0, hand, r) } }
    func headed(_ f: TeachFinding?, _ hand: Hand, _ r: ClosedRange<Int>) -> TeachLine? { f.flatMap { words.title($0) }.map { line(.title, $0, hand, r) } }

    /// No set of shapes: a tune, or a hand on the move. The most helpful finding heads it and one more may follow.
    func tuneStory(_ hand: Hand, _ r: ClosedRange<Int>, _ links: [TeachLink]) -> TeachStory {
        let h = finder.part(hand), bars = finder.playing(hand, r), n = h.strikes(bars).count
        let runs = finder.runs(hand, r), rocks = finder.rocks(hand, r)
        var long = false
        if let rocks, case .rocks(_, _, let n) = rocks.what { long = n >= 5 }
        let strict = finder.movement(hand, r).flatMap { f -> TeachFinding? in
            if case .movement(let m, _, _) = f.what { switch m { case .together, .sameKey: return nil; default: return f } }
            return nil
        }
        let contour = finder.contour(hand, r)
        var contourOfSteps: TeachFinding?
        if let contour, case .contour(_, true) = contour.what { contourOfSteps = contour }
        let chain = finder.chain(hand, r), rhythm = finder.rhythm(hand, r), some = finder.someMove(hand, r)
        var even = false, isHalf = false, isWhole = false
        if case .sameRhythm(_, _, true)? = rhythm?.what { even = true }
        if case .movement(_, let n, let of)? = some?.what { isHalf = n * 2 >= of }
        if case .chain(_, true)? = chain?.what { isWhole = chain!.bars.count * 2 >= bars.count }
        let new = finder.new(hand, r, links), told = links.filter { !$0.isOpening }
        // What an earlier bar was is not told of its copy.
        let unlike = r.filter { b in !told.contains { $0.kind == .same && $0.here.contains(b) } }
        // What the hand has to hold on to for the whole stretch, the most helpful first; then what is true of a part of it.
        let strong: [TeachFinding?] = [
            finder.byStep(hand, r), finder.zigzag(hand, r), finder.neighbours(hand, r), contourOfSteps, finder.again(hand, r), strict, finder.oneKeyChanges(hand, r),
            finder.bassWalks(hand, r), isWhole ? chain : nil, isHalf ? some : nil, finder.chordTones(hand, r), finder.octaves(hand, r)
        ]
        let weak: [TeachFinding?] = [
            finder.moved(hand, r), long ? rocks : nil, runs, finder.stepsBut(hand, r), even ? nil : rhythm, finder.threeAtEnd(hand, r), some, finder.pairs(hand, r),
            finder.peaks(hand, r), long ? nil : rocks, contourOfSteps == nil ? contour : nil, chain, finder.rockingBars(hand, unlike), finder.octavePairs(hand, r)
        ]
        var found: [TeachFinding] = []
        for f in (strong + weak).compactMap({ $0 }) where !found.contains(f) { found.append(f) }
        let first = found.first { words.title($0) != nil }
        // Half of the bars or more are like earlier ones: that comes before anything true of only a few of them.
        if new.count * 2 <= bars.count, !told.isEmpty, !strong.contains(where: { $0 != nil && $0 == first }) {
            var s = TeachStory(title: newTitle(links, hand, r), lines: linkLines(links, 3, hand, r), weight: 2)
            addMore(&s, found, after: nil, hand, r)
            return s
        }
        // Something, if not much: it heads the card, and the bars are still taken two at a time.
        var linked: TeachStory?
        let said = linkLines(links, 3, hand, r)
        if let one = said.first {
            var s = TeachStory(title: line(.title, String(one.text.dropLast()), hand, r), lines: Array(said.dropFirst().prefix(1)), weight: 8, inPieces: true)
            addMore(&s, found, after: nil, hand, r)
            s.lines = Array(s.lines.prefix(2)) + byTwos(hand, r)
            linked = s
        }
        if !told.isEmpty, let s = linked, case .octavePairs? = first?.what { return s }
        guard let first, let title = headed(first, hand, r) else {
            if n <= 4 {
                // A few notes need no pattern.
                let one = h.strikes(bars).allSatisfy(\.isSingle)
                return TeachStory(title: line(.title, "Only \(TeachWords.number(n)) \(one ? "notes" : "chords")", hand, r),
                                  lines: one ? [line(.line, "In order: \(h.strikes(bars).map { $0.keys[0].name }.joined(separator: ", ")).", hand, r)] : [], weight: 1)
            }
            if let s = linked { return s }
            if even, let rhythm, let title = headed(rhythm, hand, r) { return TeachStory(title: title, lines: [self.said(rhythm, hand, r)].compactMap { $0 } + byTwos(hand, r), weight: 8, inPieces: true) }
            return TeachStory(title: small(hand, r), lines: [], weight: 9, isHonest: true, inPieces: true)
        }
        var s = TeachStory(title: title, weight: 3 + found.firstIndex(of: first)!)
        s.lines = [self.said(first, hand, r)].compactMap { $0 }.filter { $0.text != title.text + "." }
        // True of half the bars or fewer: the heading says of which.
        if case .movement(_, let n, let of) = first.what, n * 2 <= of, let t = words.second(first), s.lines.first?.text.hasSuffix(" go like that.") == true {
            s.title = line(.title, String(t.dropLast()), hand, r)
            s.lines = []
        }
        // Where the tune turns says more than its highest notes.
        if case .peaks = first.what, let l = self.said(contour, hand, r) { s.lines = [l] }
        // True of a bar or two only: the rest is taken in small pieces.
        s.inPieces = weak.contains(first) && first.bars.count * 2 < bars.count
        // An earlier bar is the best help there is; what the heading itself says is not said again.
        let more = linkLines(links.filter { l in
            switch first.what {
            case .again, .everyBarSame, .moved: return !l.here.allSatisfy(first.bars.contains) || !l.there.allSatisfy(first.bars.contains)
            case .chain: return !l.here.allSatisfy(first.bars.contains)
            default: return true
            }
        }, 2, hand, r).filter { l in l.text != title.text + "." && !s.lines.contains { $0.text == l.text } }
        if case .chain = first.what { s.lines += more.dropFirst(more.first.map { $0.text.contains(" are one shape") } ?? false ? 1 : 0).prefix(1) } else { s.lines += more.prefix(2 - s.lines.count) }
        addMore(&s, found, after: first, hand, r)
        if s.inPieces { s.lines = Array(s.lines.prefix(2)) + byTwos(hand, r) }
        return s
    }

    /// How to go about bars nothing holds together.
    func byTwos(_ hand: Hand?, _ r: ClosedRange<Int>) -> [TeachLine] {
        r.count > 2 ? [line(.line, "Take these bars two at a time\(hand == nil ? ", one hand and then the other" : "").", hand, r)]
            : r.count == 2 ? [line(.line, "Take these bars one at a time\(hand == nil ? ", one hand and then the other" : "").", hand, r)] : []
    }

    /// Where nothing helps, what to do instead. "No simple pattern here" helped nobody (27 December 2026).
    func small(_ hand: Hand?, _ r: ClosedRange<Int>) -> TeachLine {
        line(.title, r.count > 2 ? "Two bars at a time" : r.count == 2 ? "One bar at a time" : "No simple pattern here", hand, r)
    }

    /// One more finding while there is room.
    func addMore(_ s: inout TeachStory, _ found: [TeachFinding], after first: TeachFinding?, _ hand: Hand, _ r: ClosedRange<Int>) {
        for f in found where s.lines.count < 2 && f != first {
            if let first {
                // After a movement, that its notes are even is no news.
                if case .movement = first.what { switch f.what { case .sameRhythm, .threeAtEnd: continue; default: break } }
                if case .runs = first.what, case .movement(let m, _, _) = f.what { switch m { case .upwards, .downwards: continue; default: break } }
                if case .byStep = first.what { switch f.what { case .contour, .runs: continue; default: break } }
                if case .rocks = first.what, case .barsRock = f.what { continue }
            }
            // Said by the lines about earlier bars.
            switch f.what { case .moved, .chain, .again, .everyBarSame: continue; default: break }
            // "Bars 1 and 3: two keys, back and forth." is not so when bar 2 goes back and forth too, from the higher key or
            // on other beats: all the bars the words fit, or none.
            if case .movement(let m, _, _) = f.what, finder.movesLike(m, hand, r) != f.bars { continue }
            if let l = words.second(f), !s.lines.contains(where: { $0.text == l }), s.title.text + "." != l { s.lines.append(line(.line, l, hand, r)) }
        }
    }

    /// Which shapes the movement goes through.
    func orderInMovement(_ f: TeachFinding, _ o: TeachFinder.Order, _ hand: Hand, _ r: ClosedRange<Int>) -> TeachLine? {
        let labels = o.labels, n = o.distinct.count
        let bars = f.bars, one = o.cells.count == bars.count
        let what = o.noun == .chord ? "chord" : "place"
        // More than a few that are not all chords is a list; the strip shows them.
        guard o.noun == .chord || labels.count <= 4 else { return nil }
        if n == 1 { return line(.line, "It is \(labels[0]) all the way.", hand, r) }
        guard labels.count <= 8 else { return nil }
        if n == 2, labels.count >= 4 { return line(.line, "Two \(what)s, back and forth: \(labels[0]) and \(labels[1]).", hand, r) }
        if one, labels.count == bars.count { return line(.line, "One \(what) in each bar: \(TeachWords.path(labels)).", hand, r) }
        return line(.line, labels.count == 2 ? "First \(labels[0]), then \(labels[1])." : "In order: \(TeachWords.path(labels)).", hand, r)
    }

    /// Each shape as one chord (a low note and its chord as two), in the pattern's order.
    func drill(_ o: TeachFinder.Order) -> (keys: [[TeachKey]], cells: [TeachCell], box: [Int])? {
        guard o.distinct.count >= 2, o.noun != .key else { return nil }
        let cells = Array(o.merged.prefix(8))
        var keys: [[TeachKey]] = [], box: [Int] = []
        for (i, c) in cells.enumerated() {
            let s = c.shape!
            if s.keys.last!.midi - s.keys[0].midi <= 12 { keys.append(s.keys); box.append(i) }
            else if finder.isLowThenChord(s) { for g in s.strikes { keys.append(s.keys.filter { g.contains($0.midi) }); box.append(i) } }
            else { return nil }
        }
        return (keys, cells, box)
    }

    // MARK: The lessons

    func strip(_ hand: Hand, _ r: ClosedRange<Int>) -> [TeachCell] { r.flatMap { finder.part(hand).cells[$0] } }

    func card(_ s: TeachStory, _ hand: Hand, _ r: ClosedRange<Int>) -> TeachCard {
        var card = TeachCard(hand: hand, title: s.title, lines: s.lines, trick: s.trick, shapes: s.shapes, strip: strip(hand, r), isHonest: s.isHonest)
        addMove(&card, hand, r)
        return card
    }

    /// How the hand gets along here, where there is something to remember about it and the trick does not say it already.
    func addMove(_ card: inout TeachCard, _ hand: Hand, _ r: ClosedRange<Int>) {
        guard let route = moves.route(hand, r), let text = words.line(route) else { return }
        // "One chord all the way", "Five keys, one finger each": that the hand stays is said already.
        let title = card.title.text
        if title.hasSuffix("all the way") || title.hasSuffix(", one finger each") || title.hasSuffix(" side by side") {
            switch route.pattern {
            case .still, .onePlace: if route.stops.allSatisfy(\.dips.isEmpty) { return }
            default: break
            }
        }
        if let trick = card.trick {
            let isList: Bool, isJump: Bool
            if case .leads = route.pattern { isList = true } else if case .rocks = route.pattern { isList = true } else { isList = false }
            if case .jumps = route.pattern { isJump = true } else { isJump = false }
            // Fingers that stay on their keys are the better help. A list of where the hand goes takes in one change of it.
            let gap = trick.text.contains("between your two fingers"), one = trick.text.contains("the whole hand moves") || trick.text.contains("note stays,")
            guard isList && (gap || one) || isJump else { return }
            if !gap { card.trick = nil }
        }
        // Two lists of keys on one card are one too many; the boxes have the chords' names.
        let isList: Bool
        switch route.pattern { case .leads, .rocks: isList = true; default: isList = false }
        if isList { card.lines.removeAll { l in ["In order: ", "The chords in order: ", "The places in order: "].contains { l.text.hasPrefix($0) } || l.text.contains(": two notes in each bar, ") } }
        card.move = line(.move, text, hand, r)
        card.route = route
    }

    func songStep(_ r: ClosedRange<Int>, _ hand: HandSelection, _ mode: PracticeMode, _ percent: Int) -> LearningStep? {
        song.steps.first { $0.kind == .phrase && $0.firstMeasure == r.lowerBound && $0.lastMeasure == r.upperBound && $0.hand == hand && $0.mode == mode && $0.tempoPercent == percent }
    }

    func play(_ step: LearningStep, _ title: String, line: TeachLine? = nil) -> TeachStep {
        TeachStep(id: step.id, kind: .play, title: title, bars: step.firstMeasure...step.lastMeasure, hand: step.hand, mode: step.mode, tempoPercent: step.tempoPercent, songStep: step.id, line: line)
    }

    static func select(_ h: Hand) -> HandSelection { h == .right ? .right : .left }
    static func mark(_ h: Hand?) -> String { h == .right ? "rh" : h == .left ? "lh" : "both" }
    func id(_ kind: TeachStep.Kind, _ r: ClosedRange<Int>, _ h: Hand?) -> String { "\(kind.rawValue).\(r.lowerBound)-\(r.upperBound).\(TeachMaker.mark(h))" }

    /// A hand's steps in these bars: look, find, play.
    func steps(_ hand: Hand, _ r: ClosedRange<Int>, _ s: TeachStory, alone: Bool, card shown: Bool = true) -> [TeachStep] {
        let sel = TeachMaker.select(hand)
        var out = !shown ? [] : [TeachStep(id: id(.look, r, hand), kind: .look, title: "Look", bars: r, hand: sel, mode: .wait, tempoPercent: 100, card: card(s, hand, r))]
        if let d = s.drill, !s.knowsShapes {
            out.append(TeachStep(id: id(.find, r, hand), kind: .find, title: "Find the \(s.shapes.allSatisfy { $0.kind == .chord } ? "chords" : "places")", bars: r, hand: sel, mode: .wait, tempoPercent: 100, drill: d.keys, drillCells: d.cells, drillBox: d.box))
        }
        if s.inPieces, r.count > 2 {
            var b = r.lowerBound
            while b <= r.upperBound {
                // Two at a time; an opening pickup goes along with the first two, and a bar left over with the last two.
                var end = min(b + (score.measures[b].isPickup ? 2 : 1), r.upperBound)
                if r.upperBound - end == 1 { end = r.upperBound }
                let p = b...end
                if !finder.playing(hand, p).isEmpty {
                    out.append(TeachStep(id: id(.piece, p, hand), kind: .piece, title: "\(TeachWords.capital(words.bars(p))), \(TeachWords.handName(hand))", bars: p, hand: sel, mode: .wait, tempoPercent: 100))
                }
                b = end + 1
            }
        }
        // Where only one hand plays, the step with both hands is this hand's own.
        if let step = alone ? songStep(r, .both, .wait, 100) : songStep(r, sel, .wait, 100) ?? songStep(r, .both, .wait, 100) {
            out.append(play(step, "\(TeachWords.capital(TeachWords.handName(hand))), as written"))
        }
        return out
    }

    /// "Left hand first: two chords, back and forth. Then the right: five keys, one finger each."
    func summary(_ stories: [(hand: Hand, story: TeachStory)], _ again: [(Hand, ClosedRange<Int>)], alone: Bool) -> String {
        var out: [String] = []
        if stories.count == 2, stories[0].story.title.text == stories[1].story.title.text {
            return stories[0].story.isHonest ? "In small pieces, the \(stories[0].hand.rawValue) hand first." : "Both hands: \(TeachWords.small(stories[0].story.title.text)). The \(stories[0].hand.rawValue) first."
        }
        for (i, s) in stories.enumerated() {
            let who = i > 0 ? "Then the \(s.hand.rawValue)" : "\(TeachWords.capital(TeachWords.handName(s.hand))) \(alone ? "only" : "first")"
            out.append(s.story.isHonest ? "\(who), in small pieces." : "\(who): \(TeachWords.small(s.story.title.text)).")
        }
        for (h, there) in again { out.append("The \(out.isEmpty ? TeachWords.handName(h) : h.rawValue) plays \(words.bars(there)) again.") }
        return out.joined(separator: " ")
    }

    /// "Bars 1–4"; for a song from chords with the learner's own name: "Verse, phrase 1 · Bars 1–4".
    func lessonTitle(_ r: ClosedRange<Int>) -> String {
        let bars = TeachWords.capital(words.bars(r))
        guard song.origin == .chords, let step = song.steps.first(where: { $0.kind == .phrase && $0.firstMeasure == r.lowerBound && $0.lastMeasure == r.upperBound }),
              let colon = step.title.range(of: ": ", options: .backwards) else { return bars }
        return "\(step.title[..<colon.lowerBound]) · \(bars)"
    }
    func joinTitle(_ j: LearningStep) -> String { song.origin == .chords ? j.title : "Join \(words.bars(j.firstMeasure...j.lastMeasure))" }

    func minutes(_ steps: [TeachStep]) -> Int {
        let each = steps.reduce(0.0) { t, s in
            switch s.kind { case .look: return t + 0.5; case .find, .turn, .piece: return t + 0.75; case .play: return t + (s.hand == .both ? 0.35 : 0.25) * Double(s.bars.count) }
        }
        return max(1, Int((each * (0.9 + 0.12 * Double(song.level))).rounded()))
    }

    func plan() -> TeachPlan {
        var tricks: [Hand: [ClosedRange<Int>: TeachLine]] = [:]
        var lessons: [TeachLesson] = [], joins = song.steps.filter { $0.kind == .join }
        var saidOfHands: Set<String> = []
        func add(_ r: ClosedRange<Int>, _ title: String, _ summary: String, _ steps: [TeachStep]) {
            guard let first = steps.first else { return }
            lessons.append(TeachLesson(number: lessons.count + 1, bars: r, title: title, summary: summary, minutes: minutes(steps), steps: steps, id: first.id))
        }
        for part in outline.parts {
            let r = part.measures
            if case .same = part.kind { continue }
            let title = lessonTitle(r)
            let playing = [Hand.left, .right].filter { !finder.playing($0, r).isEmpty }
            guard !playing.isEmpty else { continue }
            var steps: [TeachStep] = [], summary = ""
            var turn: TeachStory?, turnHand = Hand.left, together: TeachLine?

            if case .nearly(let i, _) = part.kind, isSmallChange(r, outline.parts[i].measures), let change = changeCard(r, outline.parts[i].measures) {
                steps.append(TeachStep(id: id(.look, r, nil), kind: .look, title: "Look", bars: r, hand: .both, mode: .wait, tempoPercent: 100, card: change.card))
                for p in change.pieces { steps.append(TeachStep(id: id(.piece, p, nil), kind: .piece, title: TeachWords.capital(words.bars(p)), bars: p, hand: .both, mode: .wait, tempoPercent: 100)) }
                summary = change.card.title.text + "."
            } else {
                // A hand that plays earlier bars again, in the same order, has nothing to learn.
                var stories: [(hand: Hand, story: TeachStory)] = [], again: [(Hand, ClosedRange<Int>)] = []
                for h in playing {
                    let k = finder.known(h, r)
                    if k.count == 1, k[0].here == r, playing.count == 2 { again.append((h, k[0].there)) } else if let s = story(h, r) { stories.append((h, s)) }
                }
                stories.sort { ($0.story.weight, $0.hand == .left ? 0 : 1) < ($1.story.weight, $1.hand == .left ? 0 : 1) }
                // Where neither hand has a pattern one card says so for both.
                let neither = stories.count == 2 && stories.allSatisfy(\.story.isHonest)
                if neither {
                    let card = TeachCard(hand: nil, title: small(nil, r), lines: r.count > 1 ? [line(.line, "One hand, and then the other.", nil, r)] : [],
                                         trick: nil, shapes: [], strip: strip(.left, r), isHonest: true)
                    steps.append(TeachStep(id: id(.look, r, nil), kind: .look, title: "Look", bars: r, hand: .both, mode: .wait, tempoPercent: 100, card: card))
                }
                for (h, s) in stories { steps += self.steps(h, r, s, alone: playing.count == 1, card: !neither) }
                for (h, there) in again {
                    let l = line(.line, "The \(TeachWords.handName(h)) plays \(words.bars(there)) again: nothing new.", h, r)
                    together = together ?? l
                }
                summary = self.summary(stories.map { ($0.hand, $0.story) }, again, alone: playing.count == 1)
                if let t = stories.first(where: { $0.story.drill != nil }) { turn = t.story; turnHand = t.hand }
            }
            if playing.count == 2 || steps.last?.songStep == nil, let both = songStep(r, .both, .wait, 100), !steps.contains(where: { $0.songStep == both.id }) {
                // How the hands go together, once in a song: the second time it is no news.
                if together == nil, let l = finder.hands(r).flatMap({ words.line($0) }), saidOfHands.insert(l).inserted { together = line(.line, l, nil, r) }
                steps.append(play(both, playing.count == 2 ? "Both hands" : "As written", line: together))
            }
            if let t = turn, let d = t.drill, d.cells.count >= 3 {
                steps.append(TeachStep(id: id(.turn, r, turnHand), kind: .turn, title: "From memory", bars: r, hand: TeachMaker.select(turnHand), mode: .wait, tempoPercent: 100, drill: d.keys, drillCells: d.cells, drillBox: d.box))
            }
            for c in steps.compactMap(\.card) { if let h = c.hand, let t = c.trick, c.move == nil { tricks[h, default: [:]][r] = t } }
            // Where no shapes are found on the keys, the places the hand goes to are.
            var way: (at: Int, find: TeachStep, turn: TeachStep)?
            if turn == nil, !steps.contains(where: { $0.kind == .find }) {
                for (i, s) in steps.enumerated() where s.kind == .look && way == nil {
                    guard let route = s.card?.route, let h = s.card?.hand, let d = moves.drill(route) else { continue }
                    func step(_ kind: TeachStep.Kind, _ title: String) -> TeachStep {
                        TeachStep(id: id(kind, r, h), kind: kind, title: title, bars: r, hand: TeachMaker.select(h), mode: .wait, tempoPercent: 100, drill: d.keys, drillCells: d.cells, drillBox: d.box, route: route)
                    }
                    way = (i + 1, step(.find, "Find the places"), step(.turn, "From memory"))
                }
            }
            let beforeSlow = steps.count
            if let slow = songStep(r, .both, .rhythm, 60) { steps.append(play(slow, "In time, slowly")) }
            let next = outline.parts.first { $0.measures.lowerBound > r.upperBound && { if case .same = $0.kind { return false }; return true }($0) }
            let upTo = next.map { $0.measures.lowerBound - 1 } ?? score.measures.count - 1
            // Two at most; what is left waits for the next lesson.
            for _ in 0..<2 { if let j = joins.first, j.lastMeasure <= upTo { steps.append(play(j, joinTitle(j))); joins.removeFirst() } }

            // A lesson that two more steps would cut in two is long enough.
            if let way, steps.count <= 7 { steps.insert(way.turn, at: beforeSlow); steps.insert(way.find, at: way.at) }

            if steps.count > 9, let cut = steps.firstIndex(where: { $0.kind == .play && $0.hand == .both }), cut > 2 {
                add(r, title + ", one hand at a time", summary, Array(steps[..<cut]))
                add(r, title + ", both hands", "What you know, put together.", Array(steps[cut...]))
            } else { add(r, title, summary, steps) }
        }
        // The song as one.
        var whole: String?
        if outline.parts.count > 1 || song.steps.contains(where: { $0.kind == .wholeSlow }), let all = song.steps.first(where: { $0.kind == .wholeSlow }) {
            let same = sameLines()
            var steps: [TeachStep] = []
            if outline.parts.count > 1 { steps = joins.map { play($0, joinTitle($0)) } }
            steps.append(play(all, "The whole song, slowly", line: same.last))
            whole = steps[0].id
            add(0...(score.measures.count - 1), "The whole song", (same.last?.text ?? "Everything joined up."), steps)
        }
        for part in HardParts.plan(for: song, handSize: handSize).parts.sorted(by: { $0.weight > $1.weight }) where part.kind != .join {
            guard let i = lessons.firstIndex(where: { $0.bars.contains(part.first) && $0.bars.contains(part.last) && $0.id != whole }), lessons[i].hardPart == nil else { continue }
            lessons[i].hardPart = part.id
            lessons[i].hardLine = line(.line, "Hard spot: \(words.bars(part.first...part.last)). The hard parts page takes it in small steps.", nil, part.first...part.last)
        }
        explainFirstSlash(&lessons)
        let map = self.map()
        let repeats = outline.parts.contains { $0.kind != .new } || !map.isEmpty
        let n = score.measures.filter { !$0.isPickup }.count
        var isSaid = false
        for l in lessons.indices { for s in lessons[l].steps.indices { if let move = lessons[l].steps[s].card?.move { lessons[l].steps[s].card?.move?.text = TeachWords.sayOnce(move.text, &isSaid) } } }
        let parts = outline.parts.map(\.measures)
        var ways: [Hand: [TeachWayPart]] = [:]
        for h in [Hand.left, .right] { ways[h] = moves.whole(h, parts, words: words) { tricks[h]?[$0] } }
        isSaid = false
        for h in [Hand.left, .right] { for i in ways[h]!.indices { ways[h]![i].line.text = TeachWords.sayOnce(ways[h]![i].line.text, &isSaid) } }
        return TeachPlan(songId: song.id, intro: repeats ? "It is \(n) bars long, but there is less to learn than that:" : "It is \(n) bars long.", map: map, headline: map.first, lessons: lessons,
                        cells: [.left: finder.left.cells.flatMap { $0 }, .right: finder.right.cells.flatMap { $0 }], ways: ways)
    }

    /// "Bars 13–16 are bars 5–8 again."
    func sameLines() -> [TeachLine] {
        outline.parts.compactMap { p in
            guard case .same(let i) = p.kind else { return nil }
            return line(.line, "\(TeachWords.capital(words.bars(p.measures))) are \(words.bars(outline.parts[i].measures)) again.", nil, p.measures)
        }
    }

    // MARK: What changed

    func changeCard(_ r: ClosedRange<Int>, _ there: ClosedRange<Int>) -> (card: TeachCard, pieces: [ClosedRange<Int>])? {
        let by = r.lowerBound - there.lowerBound
        func changed(_ h: Hand) -> [Int] { r.filter { !finder.part(h).same($0, $0 - by) } }
        let right = changed(.right), left = changed(.left), all = Set(right + left).sorted()
        guard !all.isEmpty else { return nil }
        let title = "\(TeachWords.capital(words.bars(there))) again, " + (all.count == r.count ? "with a change in every bar" : "but \(words.bars(all)) \(all.count == 1 ? "is" : "are") new")
        var lines: [TeachLine] = []
        for (h, bars) in [(Hand.right, right), (.left, left)] { if let b = bars.last, let l = difference(h, b, b - by, r) { lines.append(l) } }
        let hand: Hand? = left.isEmpty ? .right : right.isEmpty ? .left : nil
        let shown = hand ?? .left
        let card = TeachCard(hand: hand, title: line(.title, title, hand, r), lines: lines, trick: nil, shapes: [], strip: strip(shown, r))
        var pieces: [ClosedRange<Int>] = []
        if all.count * 2 <= r.count, r.count > 1 {
            for b in all { if let l = pieces.last, l.upperBound == b - 1 { pieces[pieces.count - 1] = l.lowerBound...b } else { pieces.append(b...b) } }
        }
        return (card, pieces)
    }

    /// Half of each hand's bars or more are as they were. With a new tune over an old left hand the tune has to be taught.
    func isSmallChange(_ r: ClosedRange<Int>, _ there: ClosedRange<Int>) -> Bool {
        let by = r.lowerBound - there.lowerBound
        return [finder.right, finder.left].allSatisfy { h in
            let bars = r.filter { h.plays($0) || h.plays($0 - by) }
            return bars.filter { !h.same($0, $0 - by) }.count * 2 <= bars.count
        }
    }

    func difference(_ hand: Hand, _ bar: Int, _ old: Int, _ r: ClosedRange<Int>) -> TeachLine? {
        let h = finder.part(hand), who = TeachWords.handName(hand)
        guard h.plays(bar) else { return line(.line, "In \(words.bars([bar])) the \(who) rests.", hand, bar...bar) }
        let new = h.cells[bar], before = h.cells[old]
        if new.allSatisfy({ $0.shape != nil }), before.allSatisfy({ $0.shape != nil }), new.map(\.label) != before.map(\.label), new.count <= 2, before.count <= 2,
           // "C, then C" says nothing.
           [new, before].allSatisfy({ $0.count == 1 || $0[0].label != $0[1].label }), Set(new.map(\.label)) != Set(before.map(\.label)) || new.count == before.count {
            let turned = new.count == 2 && new.map(\.label) == before.map(\.label).reversed()
            return line(.line, "In \(words.bars([bar])) the \(who) plays \(TeachWords.path(new.map(\.label)))\(turned ? ": the other way round from \(words.bars([old]))" : ", where \(words.bars([old])) has \(TeachWords.path(before.map(\.label)))").", hand, bar...bar)
        }
        let a = h.bars[bar].last!.keys.last!, b = h.bars[old].last?.keys.last
        if bar == r.upperBound, let b, (a.midi - b.midi) % 12 != 0, a.name != b.name {
            return line(.line, "The \(who) ends on \(a.name) this time, not \(b.name).", hand, r)
        }
        return nil
    }

    // MARK: The map

    func map() -> [TeachLine] {
        let whole = 0...(score.measures.count - 1)
        var out: [TeachLine] = []
        // In a song made from chords, the chords are what there is to learn.
        var chords: [String] = []
        for p in song.printedNames.sorted(by: { ($0.key.measureIndex, $0.key.onset) < ($1.key.measureIndex, $1.key.onset) }) {
            let n = TeachMaker.name(p.value)
            if !chords.contains(n) { chords.append(n) }
        }
        if (2...12).contains(chords.count) { out.append(line(.line, "\(TeachWords.capital(TeachWords.number(chords.count))) chords in all: \(chords.joined(separator: ", ")).", nil, whole)) }
        for h in [Hand.left, .right] {
            let bars = finder.playing(h, whole)
            if !chords.isEmpty {
                guard let m = finder.movement(h, whole), case .movement(let move, _, let of) = m.what else { continue }
                let n = finder.movesLike(move, h, whole).count
                if case .sameKey = move { continue }
                out.append(line(.line, "\(TeachWords.capital(TeachWords.move(move))) \(n == of ? "in every bar" : "in \(n) of its \(of) bars").", h, whole))
                continue
            }
            guard !bars.isEmpty else { continue }
            let resting = (0..<score.measures.count).filter { !score.measures[$0].isPickup && !bars.contains($0) }.count
            if resting * 2 >= score.measures.count, bars.count > 1, bars.last! - bars.first! == bars.count - 1 {
                out.append(line(.line, "It plays only in \(words.bars(bars)).", h, whole)); continue
            }
            if let text = mapLine(h, whole) { out.append(line(.line, text, h, whole)) }
        }
        let back = outline.parts.enumerated().filter { $0.element.kind != .new }
        if back.count > 2, let long = finder.comesBack() {
            let n = long.again.count
            out.append(line(.line, "\(TeachWords.capital(words.bars(long.bars))) come back\(n == 1 ? ", as \(words.bars(long.again[0]))" : " \(TeachWords.times(n))"). Learn them once.", nil, long.bars))
        } else if back.count > 2 {
            out.append(line(.line, "\(TeachWords.capital(TeachWords.number(back.count))) of its \(outline.parts.count) parts come back or nearly come back.", nil, whole))
        } else {
            for (_, p) in back {
                switch p.kind {
                case .same(let i): out.append(line(.line, "\(TeachWords.capital(words.bars(p.measures))) are \(words.bars(outline.parts[i].measures)) again.", nil, p.measures))
                case .sameTune(let i): out.append(line(.line, "\(TeachWords.capital(words.bars(p.measures))) have the tune of \(words.bars(outline.parts[i].measures)).", nil, p.measures))
                case .nearly(let i, _):
                    let there = outline.parts[i].measures, by = p.measures.lowerBound - there.lowerBound
                    let new = p.measures.filter { !finder.right.same($0, $0 - by) || !finder.left.same($0, $0 - by) }
                    if new.isEmpty { out.append(line(.line, "\(TeachWords.capital(words.bars(p.measures))) are \(words.bars(there)) again.", nil, p.measures)) }
                    else if new.count * 2 <= p.measures.count { out.append(line(.line, "\(TeachWords.capital(words.bars(p.measures))) are \(words.bars(there)) again, but \(words.bars(new)) \(new.count == 1 ? "is" : "are") new.", nil, p.measures)) }
                case .new: break
                }
            }
        }
        return out
    }

    func mapLine(_ h: Hand, _ whole: ClosedRange<Int>) -> String? {
        let bars = finder.playing(h, whole)
        if let c = finder.cycle(h, whole), case .cycle(let unit, let noun, let rounds, let rest) = c.what {
            let n = Set(unit).count
            var s = "\(TeachWords.capital(TeachWords.number(n))) \(TeachWords.noun(noun, n)): \(unit.joined(separator: ", ")), \(TeachWords.times(rounds)) round"
            if let m = finder.movement(h, whole), case .movement(let move, _, _) = m.what, case .rocking = move { s = "Two keys, back and forth, in " + s.prefix(1).lowercased() + s.dropFirst() }
            if !rest.isEmpty { s += "; then \(TeachWords.path(rest))" }
            return s + "."
        }
        if finder.order(h, whole) != nil, let o = finder.shapes(h, bars), o.distinct.count <= 4 {
            let n = o.distinct.count
            if n == 1 { return "Only one \(TeachWords.noun(o.noun, 1)), \(o.distinct[0]), all the way." }
            return "Only \(TeachWords.number(n)) \(TeachWords.noun(o.noun, n)), \(TeachWords.list(o.distinct))\(n == 2 ? ", back and forth" : "")."
        }
        if let m = finder.movement(h, whole), case .movement(let move, _, let of) = m.what {
            let n = finder.movesLike(move, h, whole).count
            return "\(TeachWords.capital(TeachWords.move(move))) \(n == of ? "in every bar" : "in \(n) of its \(of) bars")."
        }
        if let f = finder.neighbours(h, whole, exceptions: 3), case .neighbours(let low, let high, let count, let fingers, let except) = f.what {
            var s = "\(TeachWords.capital(TeachWords.keys(count))) side by side, \(low.name) to \(high.name)\(fingers ? ", one finger each" : "")"
            if let except { s += "; only \(words.bars([except.bar])) leaves them" }
            return s + "."
        }
        if finder.chordTones(h, whole) != nil { return "Only notes of each bar's chord." }
        if let d = finder.differentBars(h, whole) { return words.line(d) }
        return nil
    }
}
