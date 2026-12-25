import SwiftUI
import PianoCore

// The practice screen's own parts for "Learn it by heart" (docs/BY-HEART.md). Plain values, compared with `==`: a key
// press never redraws them.

/// Where the steps strip sits on a step's screen: the phrases, with a tick on those known, and hiding or showing it all.
struct ByHeartStrip: View, Equatable {
    struct Item: Equatable, Identifiable {
        /// The phrase, or -1 for the whole piece.
        let id: Int
        let title: String
        let known: Bool
        let current: Bool
    }
    let items: [Item]
    /// Listening: nothing can be chosen until it stops.
    let busy: Bool
    let musicShown: Bool
    let anyHidden: Bool
    let allHidden: Bool
    let choose: (Int) -> Void
    let hideAll: () -> Void
    let showMusic: (Bool) -> Void

    init(session: ByHeartSession, busy: Bool, choose: @escaping (Int) -> Void, hideAll: @escaping () -> Void, showMusic: @escaping (Bool) -> Void) {
        items = ByHeartStrip.items(session)
        self.busy = busy
        musicShown = session.musicShown
        anyHidden = !session.hidden.isEmpty
        allHidden = session.hidesEverything
        self.choose = choose; self.hideAll = hideAll; self.showMusic = showMusic
    }

    static func items(_ session: ByHeartSession) -> [Item] {
        let plan = session.plan, progress = session.progress
        func isCurrent(_ i: Int) -> Bool {
            switch session.goal {
            case .check(_, let n): return i >= 0 && i < n && n < plan.phrases.count
            case .learn(let part):
                switch part.kind {
                case .phrase(let p): return i == p
                case .joined(let p): return i == p || i == p - 1
                case .whole: return i < 0 || plan.phrases.count == 1
                }
            }
        }
        var out = plan.phrases.indices.map {
            Item(id: $0, title: "Phrase \($0 + 1)", known: progress.knows(phrase: $0, in: plan), current: isCurrent($0))
        }
        if plan.phrases.count > 1 {
            let all = session.goal.isCheck && !out.contains(where: \.current)
            out.append(Item(id: -1, title: "Whole piece", known: progress.knowsWhole(plan), current: all || isCurrent(-1)))
        }
        return out
    }

    static func == (a: ByHeartStrip, b: ByHeartStrip) -> Bool {
        a.items == b.items && a.busy == b.busy && a.musicShown == b.musicShown && a.anyHidden == b.anyHidden && a.allHidden == b.allHidden
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // Every phrase on the row when they fit, otherwise a row that scrolls, and in a narrow window one menu.
            HStack(spacing: 10) { chips; Spacer(minLength: 0); buttons(words: true) }
            HStack(spacing: 10) { scrollingChips.frame(minWidth: 320, idealWidth: 320, maxWidth: .infinity, alignment: .leading); buttons(words: true) }
            HStack(spacing: 10) { menu; Spacer(minLength: 0); buttons(words: true) }
            HStack(spacing: 10) { menu; Spacer(minLength: 0); buttons(words: false) }
        }
        // As tall as the step strip.
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .disabled(busy)
    }

    private var chips: some View {
        HStack(spacing: 2) { ForEach(items) { chip($0).id($0.id) } }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Phrases of this song")
    }

    private var scrollingChips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) { chips.padding(.trailing, 40) }
                .fixedSize(horizontal: false, vertical: true)
                .mask(HStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40)
                })
                .onAppear { if let id = items.first(where: \.current)?.id { proxy.scrollTo(id, anchor: .center) } }
                .onChange(of: items.first(where: \.current)?.id) { _, id in if let id { proxy.scrollTo(id, anchor: .center) } }
        }
    }

    private func chip(_ item: Item) -> some View {
        Button { choose(item.id) } label: {
            HStack(spacing: 7) {
                Image(systemName: item.known ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(item.current ? Color.white : (item.known ? Color.correct : Color.readableSecondary.opacity(0.6)))
                    .accessibilityHidden(true)
                Text(item.title)
                    .font(item.current ? .callout.weight(.bold) : .callout)
                    .lineLimit(1).fixedSize()
            }
            .padding(.leading, 8).padding(.trailing, 12)
            .frame(minHeight: 44)
            .background(item.current ? Color.brand : Color.clear, in: Capsule())
            .foregroundStyle(item.current ? Color.white : Color.ink)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.known ? "\(item.title), known by heart" : item.title)
        .accessibilityAddTraits(item.current ? .isSelected : [])
    }

    private var menu: some View {
        let here = items.filter(\.current).map(\.title), known = items.filter { $0.id >= 0 && $0.known }.count
        return Menu {
            ForEach(items) { item in
                Button { choose(item.id) } label: {
                    if item.known { Label(item.title, systemImage: "checkmark") } else { Text(item.title) }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(here.count == 1 ? here[0] : "Phrases").font(.headline).lineLimit(1).fixedSize()
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .foregroundStyle(Color.ink)
        }
        .accessibilityLabel("\(here.joined(separator: " and ")). \(known) phrases known by heart")
        .accessibilityHint("Chooses a phrase.")
    }

    @ViewBuilder private func buttons(words: Bool) -> some View {
        if musicShown {
            button("Hide it again", "eye.slash", words: words) { showMusic(false) }
        } else {
            if anyHidden { button("Show the music", "eye", words: words) { showMusic(true) } }
            if !allHidden { button("Hide all", "eye.slash", words: words, action: hideAll) }
        }
    }

    private func button(_ title: String, _ icon: String, words: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if words { Label(title, systemImage: icon).labelStyle(.titleAndIcon) } else { Image(systemName: icon) }
            }
            .font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
            .frame(minWidth: 32, minHeight: 32)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(title)
    }
}

/// While playing by heart, beside Stop: bring this bar back, or all the music.
struct ByHeartHelp: View {
    /// What the controls need to know, so that they are drawn again only when it changes: at most once a bar.
    struct Shown: Equatable { let barIsHidden: Bool; let musicShown: Bool }
    let state: Shown
    let model: PracticeViewModel

    var body: some View {
        HStack(spacing: 12) {
            Button { model.showThisBar() } label: {
                Label("Show this bar", systemImage: "eye").lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 44)
            }
            // Always there, so nothing moves from bar to bar.
            .disabled(!state.barIsHidden)
            Button { model.showAllMusic(!state.musicShown) } label: {
                Label(state.musicShown ? "Hide it again" : "Show the music", systemImage: state.musicShown ? "eye.slash" : "music.note")
                    .lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 44)
            }
        }
        .font(.headline)
        .buttonStyle(.bordered)
    }
}

/// A part is known, or a check is over: over the keyboard and the controls like the result card, and in its style.
struct ByHeartCard: View {
    let song: SongEntry
    let outcome: ByHeartSession.Outcome
    let known: Int
    let phrases: Int
    let knowsWhole: Bool
    /// "Next: phrase 2". Nil when everything is known.
    let next: String?
    let goOn: () -> Void
    let onceMore: () -> Void
    let close: () -> Void

    /// The whole piece was just played from memory.
    private var warm: Bool { knowsWhole && (outcome.change == .known || outcome.change == .checked(again: [])) }
    private var looksAgain: Bool { if case .checked(let again) = outcome.change { return !again.isEmpty }; return false }

    var body: some View {
        ViewThatFits(in: .vertical) {
            card.padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { card.padding(.horizontal, 12).padding(.vertical, 10) }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.paper)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 20) {
                    details.frame(minWidth: 300, idealWidth: 300, maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 10) { actions }.fixedSize()
                }
                VStack(alignment: .leading, spacing: 14) { details; HStack(spacing: 10) { actions } }
                VStack(alignment: .leading, spacing: 14) { details; VStack(alignment: .leading, spacing: 10) { actions } }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }

    private var title: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if warm {
                    SongCover(song: song, size: 52)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.gold, lineWidth: 3).padding(-4))
                } else {
                    Image(systemName: looksAgain ? "arrow.counterclockwise.circle.fill" : "checkmark.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(looksAgain ? Color.brand : Color.correct)
                }
            }
            .accessibilityHidden(true)
            Text(outcome.title).font(.serifTitle(.title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: close) {
                Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Close")
            .accessibilityHint("Shows the keyboard and the controls again.")
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(outcome.detail).font(.title3).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            if phrases > 1 {
                HStack(spacing: 8) {
                    if phrases <= 12 {
                        ForEach(0..<phrases, id: \.self) { i in
                            Capsule().fill(i < known ? Color.correct : Color.paperDeep).frame(width: phrases <= 6 ? 36 : 16, height: 8)
                        }
                        .accessibilityHidden(true)
                    }
                    Text("\(known) of \(phrases) phrases").font(.subheadline).foregroundStyle(Color.readableSecondary).lineLimit(1).fixedSize()
                }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if let next {
            Button(action: goOn) { Text(next).font(.title3.weight(.bold)).lineLimit(1).frame(minHeight: 44) }
                .buttonStyle(.borderedProminent)
                .tint(Color.brand)
            if outcome.change == .known {
                Button(action: onceMore) { Label("Once more", systemImage: "arrow.counterclockwise").font(.headline).lineLimit(1).frame(minHeight: 44) }
                    .buttonStyle(.bordered)
            }
        } else {
            Button(action: onceMore) { Label("Once more", systemImage: "arrow.counterclockwise").font(.title3.weight(.bold)).lineLimit(1).frame(minHeight: 44) }
                .buttonStyle(.borderedProminent)
                .tint(Color.brand)
        }
    }
}
