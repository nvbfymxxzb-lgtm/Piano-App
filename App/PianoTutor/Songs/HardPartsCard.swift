import SwiftUI
import PianoCore

/// "Learn the hard parts first" on the song page (docs/UX-PLAN.md, "Learn the hard parts first"; the owner's request of
/// 14 December 2026). It takes the place of "New in this piece": the parts that make this piece hard, worked out from its
/// notes in PianoCore (`HardParts.plan`, once when the page opens, off the main thread), each with one sentence on why,
/// in practice order, with a tick when done. The skills "New in this piece" named stay as one line of lesson links.
/// Not on the practice screen: nothing here is redrawn by key presses.
struct HardPartsSection: View {
    let song: SongEntry
    let plan: HardPartsPlan
    /// The stages done for this song (`AppProgress.hardPartsDone`).
    let done: Set<String>
    let skills: [SkillToLearn]
    let color: Color
    let openPart: (HardPart) -> Void
    let openLesson: (Lesson) -> Void

    private var partsDone: Int { plan.parts.filter { HardParts.isDone($0, done: done) }.count }
    private var nextPart: HardPart? { plan.parts.first { !HardParts.isDone($0, done: done) } }

    var body: some View {
        Section {
            HardPartsHeading(color: color,
                             line: "\(HardPartsWords.count(plan.parts.count, "short part")) from this piece, about \(plan.minutes) minutes in all")
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: Double(partsDone), total: Double(max(plan.parts.count, 1)))
                    .tint(Color.correct)
                Text("\(partsDone) of \(plan.parts.count) parts done")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .listRowSeparator(.hidden)
            ForEach(plan.parts) { part in
                Button { openPart(part) } label: {
                    HardPartRow(song: song, part: part, done: done, isNext: part.id == nextPart?.id)
                }
                .buttonStyle(.plain)
            }
            if let nextPart {
                Button { openPart(nextPart) } label: {
                    Text("\(partsDone == 0 ? "Start" : "Continue"): \(nextPart.title)")
                        .font(.headline).frame(minHeight: 44)
                }
                .secondaryButton()
                .accessibilityHint(nextPart.why)
            } else {
                Label("Every part done. Start the song whenever you like.", systemImage: "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(Color.correct)
            }
            if !skills.isEmpty { skillsLine }
        }
        .id("new")
    }

    /// The skills "New in this piece" used to list, each a link to its lesson.
    private var skillsLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { skillsWords }
            VStack(alignment: .leading, spacing: 6) { skillsWords }
        }
        .font(.subheadline)
    }

    @ViewBuilder private var skillsWords: some View {
        Text("New skills here:").foregroundStyle(Color.readableSecondary)
        ForEach(skills) { item in
            Button { openLesson(item.lesson) } label: {
                Text("\(item.skill.title) ›").frame(minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityHint("Opens the lesson: \(item.lesson.title).")
        }
    }
}

/// The card's title row, in the look of the song page's other cards (`SongCardHeading`), with the one "Draft" tag and
/// its ⓘ for the drafts on this card (UX plan 8.7: a caution said once, where it matters; AGENTS.md rule 5 kept).
struct HardPartsHeading: View {
    let color: Color
    let line: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CardSymbol(systemName: "flag.checkered", color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("Learn the hard parts first").font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            DraftTag()
            InfoButton(info: HardPartsWords.draftInfo)
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden, edges: .bottom)
    }
}

/// "Draft": the parts, their sentences and fingers are the app's, worked out from the notes. Its ⓘ says so.
struct DraftTag: View {
    var body: some View {
        Text("Draft").font(.caption.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Color.paperDeep, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
            .accessibilityLabel("Draft")
    }
}

/// One part on the song page: its state, a picture (a chord's keys), its title, why, and how far along it is.
struct HardPartRow: View {
    let song: SongEntry
    let part: HardPart
    let done: Set<String>
    let isNext: Bool

    var body: some View {
        let credit = HardParts.partCredit(part, done: done)
        let stepsDone = part.stages.filter { HardParts.stageCredit($0, done: done) != nil }.count
        HStack(alignment: .top, spacing: 14) {
            HardPartState(credit: credit, started: stepsDone > 0)
                .padding(.top, 2)
            HardPartGlyph(part: part)
            VStack(alignment: .leading, spacing: 3) {
                if isNext && credit == nil {
                    Text("Next").font(.caption.weight(.bold)).foregroundStyle(Color.brand).textCase(.uppercase)
                }
                Text(part.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(part.why).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                Text(HardPartsWords.progressLine(part, credit: credit, stepsDone: stepsDone))
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                .padding(.top, 4)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this part and its steps.")
    }
}

/// Not started (an empty ring), under way (a half ring), done (a tick), or done slower (a tick in a ring).
struct HardPartState: View {
    let credit: HardPartCredit?
    let started: Bool

    var body: some View {
        Group {
            switch credit {
            case .full?: Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct)
            case .slower?: Image(systemName: "checkmark.circle").foregroundStyle(Color.correct)
            case nil: Image(systemName: started ? "circle.lefthalf.filled" : "circle")
                .foregroundStyle(started ? Color.brand : Color.readableSecondary)
            }
        }
        .font(.title2)
        .frame(width: 30)
        .accessibilityLabel(credit == nil ? (started ? "Under way" : "Not started") : "Done")
    }
}

/// A part's picture: a chord's keys with their fingers, or a symbol for the other kinds.
struct HardPartGlyph: View {
    let part: HardPart

    var body: some View {
        Group {
            if part.kind == .chord, let keys = part.keys.first {
                KeysPicture(keys: keys, hand: part.hand == .left ? .left : .right, whiteWidth: 10, height: 40, fingerSize: 11)
            } else {
                Image(systemName: HardPartsWords.symbol(part.kind))
                    .font(.title3)
                    .foregroundStyle(Color.hand(part.hand))
            }
        }
        .frame(width: 92, height: 54)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A few keys of the keyboard with the part's keys coloured in the hand's colour and their finger numbers under them:
/// the same fingers the music and the drawn hands show. A picture only; it plays nothing.
struct KeysPicture: View {
    let keys: [DrillKey]
    let hand: Hand
    var whiteWidth: CGFloat = 36
    var height: CGFloat = 130
    var fingerSize: CGFloat = 22

    private static func isBlack(_ m: Int) -> Bool { [1, 3, 6, 8, 10].contains(((m % 12) + 12) % 12) }

    /// The keys drawn: from a few keys below the lowest to a few above the highest, white keys at both ends, at least
    /// eight white keys.
    private var range: ClosedRange<Int> {
        let midis = keys.map(\.pitch.midi)
        var low = (midis.min() ?? 60) - 2, high = (midis.max() ?? 64) + 2
        while Self.isBlack(low) { low -= 1 }
        while Self.isBlack(high) { high += 1 }
        while (low...high).filter({ !Self.isBlack($0) }).count < 8 { low -= 1; while Self.isBlack(low) { low -= 1 } }
        return low...high
    }

    var body: some View {
        let r = range
        let whites = r.filter { !Self.isBlack($0) }
        let color = hand == .left ? Color.leftHand : Color.rightHand
        let marked = Dictionary(keys.map { ($0.pitch.midi, $0.finger) }, uniquingKeysWith: { a, _ in a })
        Canvas { context, size in
            let keyHeight = size.height - fingerSize - 6
            var x: [Int: CGFloat] = [:]
            for (i, m) in whites.enumerated() { x[m] = CGFloat(i) * whiteWidth }
            for m in whites {
                let rect = CGRect(x: x[m]!, y: 0, width: whiteWidth, height: keyHeight)
                let path = Path(roundedRect: rect, cornerRadius: 3)
                context.fill(path, with: .color(marked[m] != nil ? color : .white))
                context.stroke(path, with: .color(Color.readableSecondary.opacity(0.6)), lineWidth: 1)
            }
            for m in r where Self.isBlack(m) {
                guard let left = x[m - 1] else { continue }
                let rect = CGRect(x: left + whiteWidth * 0.7, y: 0, width: whiteWidth * 0.6, height: keyHeight * 0.6)
                let path = Path(roundedRect: rect, cornerRadius: 2)
                context.fill(path, with: .color(marked[m] != nil ? color : Color.ink))
                // A white edge, as on the practice keyboard's markers: the hands' dark colours would otherwise run
                // into a black key beside it, or into the coloured white key under it.
                if marked[m] != nil { context.stroke(path, with: .color(.white), lineWidth: max(1, whiteWidth * 0.05)) }
            }
            for (m, finger) in marked {
                guard let finger else { continue }
                let centre = Self.isBlack(m) ? (x[m - 1] ?? 0) + whiteWidth : (x[m] ?? 0) + whiteWidth / 2
                context.draw(Text("\(finger)").font(.system(size: fingerSize, weight: .bold)).foregroundColor(color),
                             at: CGPoint(x: centre, y: size.height - fingerSize / 2 - 1))
            }
        }
        .frame(width: CGFloat(whites.count) * whiteWidth + 1, height: height + fingerSize + 6)
        .accessibilityElement()
        .accessibilityLabel(HardPartsWords.keysSentence(keys))
    }
}

/// The words the hard-parts screens share.
enum HardPartsWords {
    /// Behind the "Draft" tag's ⓘ: what the parts are, and that they are drafts (said once per screen).
    static let draftInfo = SettingInfo(title: "Learn the hard parts first", lines: [
        "Optional: Start plays the song as usual.",
        "Each part takes one thing that makes this piece hard: a chord, a jump, a rhythm or its hardest bars. Last, the parts go back into their phrases.",
        "A draft: the app picks the parts, writes why, and suggests the fingers from the notes. No teacher has checked them.",
        "Every part ends at full speed. You can choose a slower speed: the step is then ticked as \"done at 80%\", and full speed later makes it a full tick.",
        "Ticks are kept for this song. They never change the song's own steps, grades or reviews."])

    static func count(_ n: Int, _ thing: String) -> String {
        let words = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
        let number = n < words.count ? words[n] : "\(n)"
        return "\(number) \(thing)\(n == 1 ? "" : "s")"
    }

    static func symbol(_ kind: HardPart.Kind) -> String {
        switch kind {
        case .chord: return "pianokeys"
        case .jump: return "arrow.left.arrow.right"
        case .rhythm: return "metronome"
        case .passage: return "music.note.list"
        case .join: return "link"
        }
    }

    /// "3 steps · about 3 min", "1 of 3 steps · about 3 min", "Done", "Done at 80%".
    static func progressLine(_ part: HardPart, credit: HardPartCredit?, stepsDone: Int) -> String {
        switch credit {
        case .full?: return "Done"
        case .slower(let p)?: return "Done at \(p)%"
        case nil:
            let steps = stepsDone == 0 ? "\(part.stages.count) steps" : "\(stepsDone) of \(part.stages.count) steps"
            return "\(steps) · about \(part.minutes) min"
        }
    }

    /// "F♯ A C D♯, fingers 5 3 2 1".
    static func keysSentence(_ keys: [DrillKey]) -> String {
        let names = keys.map(\.pitch.name).joined(separator: " ")
        let fingers = keys.compactMap(\.finger)
        return fingers.count == keys.count ? "\(names), fingers \(fingers.map(String.init).joined(separator: " "))" : names
    }
}
