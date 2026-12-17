import SwiftUI
import PianoCore

/// The first-run welcome (UX plan 8.5): three short pages. The first in the app's blue says what the app is for; the
/// second asks for one key and lights it (the steps for connecting are folded until needed); the third offers two
/// ways in, "I'm new to the piano" (the first song) and "I can play a little" (find a starting point), or all the songs.
/// "Connect later" and "Skip: show me all the songs" call `done`, which marks the welcome as seen.
///
/// Speed: this view does not observe `AppModel`. Only the small views at the bottom of this file do,
/// so a key press redraws the key check and a few small views, not the whole page.
struct WelcomeView: View {
    let done: () -> Void
    @State private var page: Page
    @State private var forward = true
    @State private var showPlacement = false
    @AccessibilityFocusState private var headingFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(done: @escaping () -> Void) {
        self.done = done
        _page = State(initialValue: Page.launchPage)
    }

    enum Page: Int, CaseIterable {
        case about, connect, start

        /// Used in VoiceOver hints.
        var title: String {
            switch self {
            case .about: return "What the app does"
            case .connect: return "Connect your piano"
            case .start: return "Where to start"
            }
        }

        var name: String {
            switch self {
            case .about: return "about"
            case .connect: return "connect"
            case .start: return "start"
            }
        }

        /// `-uiWelcomePage connect` (or `start`) opens that page first, so the cloud build can take a screenshot of it.
        /// It has no effect in normal use.
        static var launchPage: Page {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-uiWelcomePage"), i + 1 < args.count else { return .about }
            return allCases.first { $0.name == args[i + 1] } ?? .about
        }
    }

    /// At the largest text sizes the buttons scroll with the page instead of staying pinned, so the text keeps the room.
    private var inlineFooter: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 0) {
                        pageBody(page)
                        if inlineFooter { column { footer } }
                    }
                }
                // A new page starts at the top.
                .id(page)
                .transition(pageTransition)
            }
            .background(Color.paper)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !inlineFooter {
                    footer
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .frame(maxWidth: 720)
                        .frame(maxWidth: .infinity)
                        .background(Color.paper)
                        .overlay(alignment: .top) { Divider() }
                }
            }
            // The pages carry their own headings; the first page's blue runs to the top edge.
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPlacement) { PlacementView() }
        }
        .interactiveDismissDisabled()
    }

    // MARK: Pages

    @ViewBuilder private func pageBody(_ page: Page) -> some View {
        switch page {
        case .about: aboutPage
        case .connect: connectPage
        case .start: startPage
        }
    }

    /// A page's words in one readable column, centred on a wide screen.
    private func column<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 20) { content() }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
    }

    /// The headline and picture on the app's blue, then three promises in plain words (UX plan 8.5). What the app cannot
    /// see is said where the drawn hands are turned on (Settings, Hand guide), when it matters.
    private var aboutPage: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                heading("Sit down at your piano. The music waits for you.", large: true)
                    .foregroundStyle(Color.white)
                Text("Pieces in small steps, lessons you answer on the keys, and an app that hears every note you play.")
                    .font(.title3)
                    .foregroundStyle(Color.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                WelcomePicture(height: dynamicTypeSize.isAccessibilitySize ? 150 : 220)
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 1))
                    .padding(.top, 6)
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 28)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top))
            column {
                promise("The music waits for you", "In Wait for me, nothing moves on until you play the right key.", "hand.raised")
                promise("Small steps", "One hand, then both, slowly, then up to speed.", "list.number")
                promise("Fair, kind results", "Right notes turn green, and a slip or two still passes.", "checkmark")
            }
        }
    }

    private func promise(_ title: String, _ line: String, _ symbol: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 40, height: 40)
                .background(Color.paperDeep, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(line).font(.body).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The first success first: one key, lit and named. The Bluetooth and cable steps are folded under it.
    private var connectPage: some View {
        column {
            heading("Press any key on your piano")
            Text("Turn the piano on. When the app can hear it, the key you press lights up here.")
                .font(.title3)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            WelcomeKeyCheck()
                .pageCard()
            WelcomeConnectionSteps()
        }
    }

    /// Two ways in, each with its own button, and a way to see every song.
    private var startPage: some View {
        column {
            heading("Where would you like to start?")
            Text("You can change this any time in Settings.")
                .font(.title3)
                .foregroundStyle(Color.readableSecondary)
            BalancedCards(minWidth: 260, spacing: 16) {
                WelcomeFirstSongCard(done: done)
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "gauge.with.dots.needle.33percent")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.brand)
                        .frame(width: 52, height: 52)
                        .background(Color.paperDeep, in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
                        .accessibilityHidden(true)
                    Text("I can play a little").font(.title3.weight(.semibold))
                    Text("A few questions and a short check, about a minute, suggest where to begin.")
                        .font(.body).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button { showPlacement = true } label: {
                        Label("Find my starting point", systemImage: "scope")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
                .rowCard()
            }
            WelcomePlacementNote()
            Button { done() } label: {
                Text("Skip: show me all the songs")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderless)
        }
    }

    private func heading(_ text: String, large: Bool = false) -> some View {
        Text(text)
            .font(large ? .serifTitle(.largeTitle) : .serifTitle(.title))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($headingFocused)
    }

    // MARK: Back, Next and the way out

    private var footer: some View {
        VStack(spacing: 8) {
            // The first layout that fits the width: one row, one row with a shorter page indicator, or a column.
            ViewThatFits(in: .horizontal) {
                navigationRow(compactIndicator: false)
                navigationRow(compactIndicator: true)
                VStack(spacing: 12) {
                    WelcomePageIndicator(current: page.rawValue + 1, count: Page.allCases.count, compact: false)
                    if next != nil { nextButton }
                    if previous != nil { backButton }
                }
            }
            // "Connect later" where connecting is asked; the last page has its own Skip.
            if page == .connect { WelcomeFinishButton(done: done) }
        }
    }

    /// Back on the left, Next on the right. A button with nowhere to go is kept invisible so the indicator stays centred.
    private func navigationRow(compactIndicator: Bool) -> some View {
        HStack(spacing: 12) {
            backButton.opacity(previous == nil ? 0 : 1).accessibilityHidden(previous == nil)
            Spacer(minLength: 8)
            WelcomePageIndicator(current: page.rawValue + 1, count: Page.allCases.count, compact: compactIndicator)
            Spacer(minLength: 8)
            nextButton.opacity(next == nil ? 0 : 1).accessibilityHidden(next == nil)
        }
    }

    private var next: Page? { Page(rawValue: page.rawValue + 1) }
    private var previous: Page? { Page(rawValue: page.rawValue - 1) }

    private var backButton: some View {
        Button { if let previous { go(to: previous) } } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").accessibilityHidden(true)
                Text("Back")
            }
            .font(.headline)
            .frame(minWidth: 100, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .disabled(previous == nil)
        .accessibilityHint(Text(verbatim: previous.map { "Goes back to \($0.title)." } ?? ""))
    }

    private var nextButton: some View {
        Button { if let next { go(to: next) } } label: {
            HStack(spacing: 6) {
                Text(page == .about ? "Get started" : "Next")
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .font(.headline)
            .frame(minWidth: 100, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .disabled(next == nil)
        .accessibilityHint(Text(verbatim: next.map { "Goes to \($0.title)." } ?? ""))
    }

    private var pageTransition: AnyTransition {
        // Reduce Motion: a plain fade instead of sliding.
        if reduceMotion { return .opacity }
        return .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                           removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private func go(to newPage: Page) {
        guard newPage != page else { return }
        forward = newPage.rawValue > page.rawValue
        headingFocused = false
        // Let the direction settle first, so the old page leaves on the correct side.
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.3)) { page = newPage }
            // VoiceOver starts reading the new page at its heading.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { headingFocused = true }
        }
    }
}

/// "Page 2 of 3" in words, with dots that differ by shape (filled or outlined), not only by colour.
/// Compact shows only "2 of 3", for a narrow window. VoiceOver always hears "Page 2 of 3".
private struct WelcomePageIndicator: View {
    let current: Int
    let count: Int
    let compact: Bool

    var body: some View {
        HStack(spacing: 10) {
            if !compact {
                HStack(spacing: 6) {
                    ForEach(1...max(count, 1), id: \.self) { i in
                        Image(systemName: i == current ? "circle.fill" : "circle")
                            .imageScale(.small)
                    }
                }
            }
            Text(verbatim: compact ? "\(current) of \(count)" : "Page \(current) of \(count)")
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current) of \(count)")
    }
}

/// The way out on the connect page. It observes the app only to say "Skip to the songs" once the piano is connected.
private struct WelcomeFinishButton: View {
    @EnvironmentObject private var app: AppModel
    let done: () -> Void

    var body: some View {
        Button { done() } label: {
            Text(app.isPianoConnected ? "Skip to the songs" : "Connect later")
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityHint("Closes the welcome and shows the songs.")
    }
}

/// The connection steps, shared with the Piano connection screen, folded until needed. A thin wrapper so the welcome
/// itself need not observe the app.
private struct WelcomeConnectionSteps: View {
    @EnvironmentObject private var app: AppModel
    /// Open for the `-uiOpenConnectSteps` screenshot; folded otherwise.
    @State private var open = ProcessInfo.processInfo.arguments.contains("-uiOpenConnectSteps")

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            ConnectionSteps(midi: app.midi)
                .padding(.top, 6)
                .padding(.bottom, 10)
        } label: {
            // Left-aligned when it wraps (one-third width, large text): a label's lines are centred otherwise.
            Text("How to connect, by Bluetooth or by cable")
                .font(.headline)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

/// "I'm new to the piano": the library's first song, opened as soon as the welcome closes. The Songs page picks the
/// song up from `WelcomeStart.songKey`.
private struct WelcomeFirstSongCard: View {
    @EnvironmentObject private var app: AppModel
    @AppStorage(WelcomeStart.songKey) private var startSong = ""
    let done: () -> Void

    var body: some View {
        let first = app.songs.first { $0.origin == .bundled }
        VStack(alignment: .leading, spacing: 10) {
            if let first {
                SongCover(song: first, size: 52).accessibilityHidden(true)
            }
            Text("I'm new to the piano").font(.title3.weight(.semibold))
            Text(first.map { "Begin with \($0.title), the first and easiest song: one hand at a time, and the music waits for you." }
                 ?? "Begin with the first and easiest song: one hand at a time, and the music waits for you.")
                .font(.body).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                startSong = first?.id ?? ""
                done()
            } label: {
                Text(first.map { "Start with \($0.title)" } ?? "Start with the first song")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint("Closes the welcome and opens the song.")
        }
        .rowCard()
    }
}

/// The song "I'm new to the piano" opens once the welcome has closed: written by the welcome, read and cleared by the
/// Songs page.
enum WelcomeStart {
    static let songKey = "welcomeStartSong"
}

/// Shown after the starting-point check has been saved.
private struct WelcomePlacementNote: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        if let placement = app.progress.placement {
            Label("Saved: start songs at level \(placement.startLevel). You can change this in Settings.", systemImage: "checkmark.circle")
                .font(.subheadline)
        }
    }
}

/// "Press any key": a small keyboard that lights the keys being held, and a line that says what was heard.
/// This is the only part of the welcome that watches the keys.
private struct WelcomeKeyCheck: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var keys: HeldKeys
    /// The last keys pressed. Kept after they are let go, so the line does not disappear.
    @State private var lastHeard: [Int] = []

    var body: some View {
        let held = keys.notes
        let range = Self.range(for: Array(held) + lastHeard)
        VStack(alignment: .leading, spacing: 12) {
            KeyboardView(lowest: range.lowerBound, highest: range.upperBound,
                         marks: Dictionary(uniqueKeysWithValues: held.map { ($0, KeyMark.correct) }))
                .frame(height: 90)
                .frame(maxWidth: 640)
                .allowsHitTesting(false)
                // The line below says the same in words.
                .accessibilityHidden(true)
            status
        }
        .onChange(of: keys.notes) { old, new in
            // Only a newly pressed key changes the line, not letting go.
            guard !new.subtracting(old).isEmpty else { return }
            let first = lastHeard.isEmpty
            lastHeard = new.sorted()
            if first { UIAccessibility.post(notification: .announcement, argument: Self.heardText(lastHeard)) }
        }
        .onChange(of: app.isPianoConnected) { _, connected in
            if !connected { lastHeard = [] }
        }
    }

    private var status: some View {
        let heard = !lastHeard.isEmpty
        let symbol = heard ? "checkmark.circle.fill" : (app.isPianoConnected ? "pianokeys" : "circle.dashed")
        // Not connected is an ordinary state, said in words: a grey dashed circle, not an orange one (UX plan 8.2).
        let tint: Color = heard ? Color.correct : (app.isPianoConnected ? .primary : Color.readableSecondary)
        let text = heard ? Self.heardText(lastHeard)
            : (app.isPianoConnected ? "Your piano is connected. Press any key."
               : "Not connected yet. The steps are under How to connect, below.")
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).font(.headline).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Three octaves around middle C, widened to show any key played outside them.
    static func range(for notes: [Int]) -> ClosedRange<Int> {
        var low = 48, high = 83
        if let lowest = notes.min(), lowest < low { low = max(21, lowest - lowest % 12) }
        if let highest = notes.max(), highest > high { high = min(108, highest + 11 - highest % 12) }
        return low...high
    }

    /// "You played E4. The app can hear your piano." The first success, said as one (UX plan 8.5).
    static func heardText(_ notes: [Int]) -> String {
        guard !notes.isEmpty else { return "" }
        if notes.count > 4 { return "You played \(notes.count) keys together. The app can hear your piano." }
        let names = notes.map { $0 == 60 ? "middle C (C4)" : MIDINote.name($0) }
        let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        return "You played \(list). The app can hear your piano."
    }
}

/// The first welcome page's picture (UX plan 5.7): a staff with a rising chord, C E G C, over a keyboard with the same
/// four keys lit, in the app's blue. Drawn by the app, so there is no picture to license. Decoration only: VoiceOver
/// skips it, and it is never on screen during a run.
struct WelcomePicture: View {
    var height: CGFloat = 240

    /// Two octaves of white keys from C.
    private static let whiteKeys = 15
    /// The lit keys, as white-key indexes: C, E, G and the next C.
    private static let lit: Set<Int> = [0, 2, 4, 7]
    /// The same notes on a treble staff, in steps above its bottom line (E): C below the staff, E, G, C.
    private static let steps: [CGFloat] = [-2, 0, 2, 5]
    /// The app's accent blue (Assets AccentColor) and a darker shade of it.
    private static let top = Color(red: 0.157, green: 0.345, blue: 0.56)
    private static let bottom = Color(red: 0.11, green: 0.25, blue: 0.43)
    private static let litKey = Color(red: 0.62, green: 0.80, blue: 1.0)
    private static let blackKey = Color(red: 0.086, green: 0.106, blue: 0.176)

    var body: some View {
        Canvas { context, size in draw(&context, size) }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Self.top, Self.bottom], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        let pad: CGFloat = 24
        // The keys run off the bottom edge, as if the keyboard went on.
        let keysTop = size.height * 0.58
        let keyWidth = (size.width - 2 * pad) / CGFloat(Self.whiteKeys)
        for i in 0..<Self.whiteKeys {
            let rect = CGRect(x: pad + CGFloat(i) * keyWidth + 1.5, y: keysTop, width: keyWidth - 3, height: size.height - keysTop + 12)
            context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(Self.lit.contains(i) ? Self.litKey : .white))
        }
        // Black keys after C, D, F, G and A.
        let blackWidth = keyWidth * 0.58
        for i in 0..<(Self.whiteKeys - 1) where [0, 1, 3, 4, 5].contains(i % 7) {
            let rect = CGRect(x: pad + CGFloat(i + 1) * keyWidth - blackWidth / 2, y: keysTop,
                              width: blackWidth, height: (size.height - keysTop) * 0.6)
            context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Self.blackKey))
        }
        // Five staff lines above, with room below them for middle C's short line.
        let limit = keysTop - 22
        let space = min(16, (limit - pad) / 6)
        let bottomLine = limit - space * 1.2
        var lines = Path()
        for k in 0..<5 {
            let y = bottomLine - CGFloat(k) * space
            lines.move(to: CGPoint(x: pad, y: y))
            lines.addLine(to: CGPoint(x: size.width - pad, y: y))
        }
        context.stroke(lines, with: .color(.white.opacity(0.35)), lineWidth: 1.5)
        let headWidth = space * 1.35, headHeight = space * 0.95
        for (n, step) in Self.steps.enumerated() {
            let x = pad + (size.width - 2 * pad) * (0.3 + 0.14 * CGFloat(n))
            let y = bottomLine - step * space / 2
            if step <= -2 {
                var ledger = Path()
                ledger.move(to: CGPoint(x: x - space * 1.1, y: y))
                ledger.addLine(to: CGPoint(x: x + space * 1.1, y: y))
                context.stroke(ledger, with: .color(.white), lineWidth: 1.5)
            }
            var head = context
            head.translateBy(x: x, y: y)
            head.rotate(by: .degrees(-20))
            head.fill(Path(ellipseIn: CGRect(x: -headWidth / 2, y: -headHeight / 2, width: headWidth, height: headHeight)), with: .color(.white))
            // Stems up on the right below the middle line, down on the left from it.
            var stem = Path()
            if step < 4 {
                stem.move(to: CGPoint(x: x + headWidth / 2 - 1.2, y: y - space * 0.2))
                stem.addLine(to: CGPoint(x: x + headWidth / 2 - 1.2, y: y - space * 3.5))
            } else {
                stem.move(to: CGPoint(x: x - headWidth / 2 + 1.2, y: y + space * 0.2))
                stem.addLine(to: CGPoint(x: x - headWidth / 2 + 1.2, y: y + space * 3.5))
            }
            context.stroke(stem, with: .color(.white), lineWidth: 2)
        }
    }
}
