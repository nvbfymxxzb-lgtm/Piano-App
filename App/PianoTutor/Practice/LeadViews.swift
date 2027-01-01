import SwiftUI
import PianoCore

// The lesson's own parts of the practice screen (docs/THE-APP-LEADS.md). All of them are made from `LeadLook`, which
// changes between turns only, and compared with `==`: a key press never redraws them.

extension String {
    /// "bars 5–8" on one line: a line never breaks at the dash between two numbers.
    var barsTogether: String { replacingOccurrences(of: "–", with: "\u{2060}–\u{2060}") }
}

/// "My turn" and "Your turn", side by side, the one that is on filled in.
struct LeadHeader: View, Equatable {
    let look: LeadLook
    let short: Bool, narrow: Bool
    let hear: () -> Void
    let yours: () -> Void

    static func == (a: LeadHeader, b: LeadHeader) -> Bool { a.look == b.look && a.short == b.short && a.narrow == b.narrow }

    var body: some View {
        HStack(spacing: 10) {
            box("My turn", look.mine, isOn: look.stage == .mine, isHeard: look.isHeard && look.stage != .mine, action: hear)
                .accessibilityHint("Plays these bars.")
            box("Your turn", look.yours, isOn: [.wait, .yours, .free].contains(look.stage), isHeard: false, action: yours)
        }
        .frame(height: height)
        // The boxes have a fixed height, so that the music never moves.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ScaledMetric(relativeTo: .headline) private var line: CGFloat = 22
    @ScaledMetric(relativeTo: .subheadline) private var small: CGFloat = 20
    private var height: CGFloat { short && !narrow ? max(46, line + 20) : min(line + small * (narrow ? 2 : 1) + 18, 120) }

    private func box(_ title: String, _ words: String, isOn: Bool, isHeard: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button, style: .continuous)
        // Held sideways the two lines stand side by side.
        let layout = short && !narrow ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
        return Button(action: action) {
            layout {
                HStack(spacing: 7) {
                    if isHeard { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct).accessibilityHidden(true) }
                    Text(title).font(.headline).lineLimit(1).fixedSize()
                }
                Text(words.isEmpty ? " " : words).font(.subheadline).lineLimit(narrow ? 2 : 1).minimumScaleFactor(0.7)
                    .foregroundStyle(isOn ? Color.white.opacity(0.92) : Color.readableSecondary)
            }
            .foregroundStyle(isOn ? Color.white : Color.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(isOn ? Color.brand : Color.paperDeep, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Under the music, in the hints' place and at their height: which bars still show help. Where they are all alike, the
/// pattern's boxes; and for music the learner reads by now, nothing.
struct LeadStrip: View, Equatable {
    let cells: [LeadLook.Cell]
    let guide: TeachGuide?
    let showsBoxes: Bool
    let short: Bool

    static func == (a: LeadStrip, b: LeadStrip) -> Bool { a.cells == b.cells && a.guide === b.guide && a.showsBoxes == b.showsBoxes && a.short == b.short }

    var body: some View {
        if !cells.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ForEach(cells) { cell($0, words: true) } }
                HStack(spacing: 6) { ForEach(cells) { cell($0, words: false) } }
                Text(sentence).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.paper)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(cells.map { "\($0.bars): \($0.words)" }.joined(separator: ". "))
        } else if showsBoxes, let guide, guide.strip != nil {
            TeachStripBar(guide: guide, oneLine: short)
        } else {
            Color.paper
        }
    }

    /// "Dots on the keys: bar 4, bars 9–10. The rest: music only."
    private var sentence: String {
        let dots = cells.filter { $0.help == .all }.map { $0.bars.prefix(1).lowercased() + $0.bars.dropFirst() }
        return dots.isEmpty ? "Less help on the keys now" : "Dots on the keys: \(dots.joined(separator: ", "))".barsTogether
    }

    private func cell(_ c: LeadLook.Cell, words: Bool) -> some View {
        let color = c.help == .all ? Color.leftHand : c.help == .hands ? Color.brand : Color.correct
        return HStack(spacing: 7) {
            Image(systemName: c.help == .all ? "circle.fill" : c.help == .hands ? "hand.raised.fill" : "checkmark.circle.fill")
                .font(c.help == .all ? .caption2 : .subheadline).foregroundStyle(color).accessibilityHidden(true)
            if words && !short {
                VStack(alignment: .leading, spacing: 0) {
                    Text(c.bars.barsTogether).font(.subheadline.weight(.bold))
                    Text(c.words).font(.caption).foregroundStyle(Color.readableSecondary)
                }
                .lineLimit(1).fixedSize()
            } else {
                (Text(c.bars.barsTogether).fontWeight(.bold) + Text(words ? "  \(c.words)" : "").foregroundColor(Color.readableSecondary)).font(.subheadline).lineLimit(1).fixedSize()
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.vertical, short ? 2 : 4)
    }
}

/// The buttons under the keys: at most four, always in the same place and at the same height.
struct LeadControls: View, Equatable {
    let look: LeadLook
    let model: PracticeViewModel
    let short: Bool, narrow: Bool
    @State private var showConnection = false

    static func == (a: LeadControls, b: LeadControls) -> Bool { a.look == b.look && a.model === b.model && a.short == b.short && a.narrow == b.narrow }

    var body: some View {
        Group {
            if narrow {
                VStack(spacing: 8) {
                    // The words that fit, and never wider than the window: a wider row cuts off the whole screen.
                    ViewThatFits(in: .horizontal) {
                        firstRow(slower: "Slower", .full)
                        firstRow(slower: nil, .names)
                        firstRow(slower: nil, .namesOnly, snug: true)
                        firstRow(slower: nil, .picture, snug: true)
                    }
                    HStack(spacing: 10) { skip; if !(look.skipsThis && look.skipsLesson != nil) { hints }; Spacer(minLength: 0) }
                }
                .frame(height: 104)
            } else {
                HStack(spacing: 12) {
                    main()
                    skip
                    if look.canSlow, look.stage != .stopped { slower }
                    hints
                    Spacer(minLength: 0)
                }
                .frame(height: short ? 46 : 52)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, short ? 6 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.paper)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func firstRow(slower word: String?, _ tools: PracticeTools.Words, snug: Bool = false) -> some View {
        HStack(spacing: 10) {
            main(snug)
            if look.canSlow, look.stage != .stopped {
                if let word { small(word, nil) { model.leadSlower() } } else {
                    Button { model.leadSlower() } label: { Image(systemName: "tortoise").font(.headline).frame(maxHeight: .infinity) }
                        .secondaryButton().accessibilityLabel("Slower")
                }
            }
            Spacer(minLength: 0)
            // In a wide window they are in the top bar.
            PracticeTools(model: model, app: model.app, inTopBar: false, loops: false, words: tools).equatable()
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    /// `snug`: no wider than its words, and smaller ones rather than a row too wide.
    @ViewBuilder private func main(_ snug: Bool = false) -> some View {
        if let go = look.goesOn {
            big(go, "play.fill", snug) { model.leadGoOn() }
        } else if look.needsPiano, look.stage != .mine {
            big("Connect piano", "cable.connector", snug) { showConnection = true }
                .accessibilityHint("No piano is connected. Opens the connection steps. My turn works without one.")
                .sheet(isPresented: $showConnection) { NavigationStack { ConnectionView() } }
        } else {
            big("Stop", "stop.fill", snug) { model.leadStop() }
        }
    }
    @ViewBuilder private var skip: some View {
        if look.skipsThis { small("Skip this", nil) { model.leadSkip(lesson: false) } }
        if let title = look.skipsLesson { small(title, nil) { model.leadSkip(lesson: true) } }
    }
    private var slower: some View { small("Slower", "tortoise") { model.leadSlower() } }
    @ViewBuilder private var hints: some View {
        if look.stage != .stopped {
            if look.ownHints { small("Let the lesson choose", "lightbulb") { model.leadHintsChosen(false) }.accessibilityHint("You chose the hints yourself. The lesson takes them over again.") }
            else if look.canShowDots { small(look.dots, "eye") { model.leadShowDots() } }
        }
    }

    private func big(_ title: String, _ symbol: String, _ snug: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) { Image(systemName: symbol).accessibilityHidden(true); Text(title).lineLimit(1).minimumScaleFactor(snug ? 0.6 : 1) }
                .font(.title3.weight(.bold)).frame(minWidth: snug ? nil : 118, maxHeight: .infinity)
        }
        .primaryButton()
    }
    private func small(_ title: String, _ symbol: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title).lineLimit(1).minimumScaleFactor(0.75)
            }
            .font(.headline).frame(maxHeight: .infinity)
        }
        .secondaryButton()
    }
}

/// A card of the lesson over the whole screen: what to see in these bars, or the pattern from memory.
struct LeadCard: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    let item: LeadItem
    let why: String
    let skipsLesson: String?
    let model: PracticeViewModel
    @StateObject private var ear = TeachEar()
    @State private var isDone = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !why.isEmpty { Text(why.barsTogether).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true) }
                if let step = item.teach { VStack(alignment: .leading, spacing: 18) { if item.kind == .memory { memory(step) } else if let card = step.card { look(step, card) } }.pageCard(padding: 22) }
                CardFootnote("Worked out by the app from the notes. Not checked by a teacher.")
            }
            .padding(16)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper)
        .onDisappear { ear.stop(app) }
    }

    private func title(_ text: String) -> some View {
        Text(text.barsTogether).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func look(_ step: TeachStep, _ card: TeachCard) -> some View {
        let hand = card.hand ?? .left
        let strip = card.strip.contains { !$0.isRest } ? TeachStrip(cells: card.strip, hand: hand) : nil
        title(card.title.text)
        if !card.lines.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(card.lines, id: \.text) { Text($0.text.barsTogether).font(.title3).fixedSize(horizontal: false, vertical: true) }
            }
        }
        if let strip {
            VStack(alignment: .leading, spacing: 8) {
                // One card for both hands has one hand's boxes: say so.
                if card.hand == nil { Text(hand == .left ? "Left hand:" : "Right hand:").font(.subheadline.weight(.semibold)).foregroundStyle(hand.teachColor) }
                TeachStripOnCard(strip: strip, names: song.barNames, now: ear.current).equatable()
            }
        }
        if !card.shapes.isEmpty { TeachShapes(shapes: card.shapes, hand: hand) }
        if let trick = card.trick {
            (Text("The trick: ").fontWeight(.bold) + Text(trick.text.barsTogether)).font(.title3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.paper, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
        }
        if let move = card.move { TeachWay(line: move, route: card.route, names: song.barNames) }
        SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
            goOnButton("Go on") { ear.stop(app); model.leadWent() }
            Button { ear.isPlaying ? ear.stop(app) : ear.play(step, strip, of: song, on: app) } label: {
                Label(ear.isPlaying ? "Stop" : "Hear it", systemImage: ear.isPlaying ? "stop.fill" : "ear").font(.title3.weight(.semibold)).frame(minHeight: 50)
            }
            .secondaryButton()
            .accessibilityHint("Plays these bars.")
            if let skipsLesson { quiet(skipsLesson) { ear.stop(app); model.leadSkip(lesson: true) } }
        }
        if app.isPianoConnected { Text("Any key on the piano goes on too.").font(.subheadline).foregroundStyle(Color.readableSecondary) }
    }

    @ViewBuilder private func memory(_ step: TeachStep) -> some View {
        title("From memory")
        TeachTurnView(step: step, names: song.barNames) {
            isDone = true
            // The last answer is seen, then the lesson goes on by itself.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if isDone { isDone = false; model.leadWent() } }
        }
        .id(step.id)
        SideBySideOrUnder(spacing: 12, lineSpacing: 12) {
            if isDone { goOnButton("Go on") { isDone = false; model.leadWent() } } else { quiet("Skip this") { model.leadSkip(lesson: false) } }
        }
    }

    private func goOnButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.title3.weight(.bold)).padding(.horizontal, 12).frame(minHeight: 50) }.primaryButton()
    }
    private func quiet(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.title3.weight(.semibold)).frame(minHeight: 50) }.secondaryButton()
    }
}

/// "Find the chords", over the music alone: the lesson's own keys light up under it, and are held there.
struct LeadFind: View, Equatable {
    let item: LeadItem
    let why: String
    /// The shapes with their fingers, from the card before.
    let shapes: [TeachShape]

    static func == (a: LeadFind, b: LeadFind) -> Bool { a.item == b.item && a.why == b.why }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !why.isEmpty { Text(why.barsTogether).font(.headline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true) }
                Text(item.teach?.title ?? "Find the keys").font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if !shapes.isEmpty { TeachShapes(shapes: shapes, hand: item.hand == .left ? .left : .right) }
                if let step = item.teach { TeachWayToFind(step: step) }
            }
            .padding(20)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemBackground))
    }
}

/// The end of a lesson, over the keyboard and the controls like the result card: what went well, what waits, what comes.
struct LeadEndCard: View {
    let end: LeadEnd
    /// A part of today's lesson, which knows itself what comes after.
    var isPart = false
    let goOn: () -> Void
    let done: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            card.padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { card.padding(.horizontal, 12).padding(.vertical, 10) }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.paper)
    }

    private var card: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) { heading; lines }.frame(minWidth: 380, idealWidth: 380, maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 10) { actions }.fixedSize()
            }
            VStack(alignment: .leading, spacing: 14) { heading; lines; HStack(spacing: 10) { actions } }
            VStack(alignment: .leading, spacing: 14) { heading; lines; VStack(alignment: .leading, spacing: 10) { actions } }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }

    private var heading: some View {
        HStack(spacing: 12) {
            Image(systemName: end.isDone ? "checkmark.circle.fill" : "flag.checkered.circle.fill")
                .font(.system(size: 34)).foregroundStyle(end.isDone ? Color.correct : Color.brand).accessibilityHidden(true)
            Text(end.title).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach((end.why.isEmpty ? [] : [end.why]) + end.lines, id: \.self) {
                Text($0.barsTogether).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            }
            if let next = end.next, end.reason == .lesson {
                Text("Next, lesson \(next.number): \(next.title)\(next.title.hasSuffix(".") ? "" : ".") \(end.nextLine)".barsTogether)
                    .font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
            }
            if let rest = end.rest { Text(rest).font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true).padding(.top, 2) }
        }
    }

    @ViewBuilder private var actions: some View {
        if isPart {
            Button(action: goOn) { Text("Go on").font(.title3.weight(.bold)).lineLimit(1).frame(minWidth: 90, minHeight: 44) }.primaryButton()
            Button(action: done) { Text("Done for today").font(.headline).lineLimit(1).frame(minHeight: 44) }.secondaryButton()
        } else if let next = end.next {
            Button(action: goOn) { Text(end.reason == .long ? "Go on now" : "Go on: lesson \(next.number)").font(.title3.weight(.bold)).lineLimit(1).frame(minHeight: 44) }.primaryButton()
            Button(action: done) { Text("Done for today").font(.headline).lineLimit(1).frame(minHeight: 44) }.secondaryButton()
        } else {
            Button(action: done) { Text("Done").font(.title3.weight(.bold)).lineLimit(1).frame(minWidth: 90, minHeight: 44) }.primaryButton()
        }
    }
}
