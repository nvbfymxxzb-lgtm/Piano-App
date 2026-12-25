import SwiftUI
import UIKit
import PianoCore

/// "A song from its chords" (docs/design/play-from-chords/): one page that looks like a page of chords. The name and the
/// parts, a box for each chord; then, once there are chords, the parts' order, how it goes, the ways to play it and the
/// first bars of the music. The key's usual chords stay along the bottom, above the keyboard when it is up.
///
/// Opened over the Songs page or a song's page. `closed` gets the saved song's id, or nil when it was only left.
struct ChordMakerView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @StateObject private var maker: ChordMaker
    @State private var width: CGFloat = 820
    @State private var naming: String?
    @State private var newName = ""
    @State private var askThrowAway = false
    /// "Tap the changes", while it is open.
    @State private var tapper: ChangeTapper?
    /// How many ticks a save would leave behind, while it is asked.
    @State private var ticksToLeave: Int?
    @FocusState private var nameFocused: Bool
    private let back: String
    private let closed: (String?) -> Void

    init(app: AppModel, id: String, back: String, closed: @escaping (String?) -> Void) {
        _maker = StateObject(wrappedValue: ChordMaker(app: app, id: id))
        self.back = back
        self.closed = closed
    }

    /// For the cloud build's pictures: a page already filled, opened at one of its cards.
    init(maker: @autoclosure @escaping () -> ChordMaker, openAt: String?) {
        _maker = StateObject(wrappedValue: maker())
        back = "Songs"
        closed = { _ in }
        self.openAt = openAt
    }

    /// The card to open at (`-uiScreen own:…`). Nil normally.
    private var openAt: String?

    private var sheet: ChordSheet { maker.sheet }
    private var large: Bool { typeSize.isAccessibilitySize }
    private var narrow: Bool { width < 600 }
    private var sideways: Bool { width >= 1000 && !large }
    private var margin: CGFloat { narrow ? Space.l : Space.xl }
    /// Four bars to a line, as on a page of chords; two where a box would be too small to read or touch.
    private var barsToALine: Int { narrow || large ? 2 : 4 }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    page
                        .padding(.horizontal, margin)
                        .padding(.vertical, Space.m)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: maker.shown) { _, _ in show(reader) }
                .onChange(of: maker.selected) { _, now in
                    if let now, let bar = maker.selectedBar { reader.scrollTo("line \(now.part) \((bar - 1) / barsToALine)") }
                }
                .onChange(of: maker.ghosts.count) { old, now in if now > old { reader.scrollTo("end \(maker.part)") } }
                .onAppear {
                    guard let openAt else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { reader.scrollTo(openAt, anchor: .top) }
                }
            }
            .background(Color.paper)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { width = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, now in width = now }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChordDock(maker: maker, narrow: narrow, large: large)
            }
            .navigationTitle("A song from its chords")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { close(nil) } label: {
                        HStack(spacing: 4) { Image(systemName: "chevron.left").fontWeight(.semibold); Text(back) }
                    }
                    .accessibilityLabel(back == "Back" ? "Back to the song" : "Back to \(back)")
                    .accessibilityHint("What you typed is kept.")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if maker.canUndo { Button("Undo", systemImage: "arrow.uturn.backward") { maker.undo() }.labelStyle(.titleAndIcon) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }.buttonStyle(.borderedProminent).font(.headline).disabled(!maker.canSave)
                }
            }
        }
        .appLook()
        .onChange(of: scenePhase) { _, phase in if phase != .active { maker.keep(); app.saveNow() } }
        .onDisappear { maker.leave() }
        .fullScreenCover(item: $tapper) { open in TapChangesView(tapper: open) { tapper = nil } }
        .alert("Name of this part", isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } }), presenting: naming) { id in
            TextField("Name", text: $newName)
            Button("OK") { maker.rename(id, to: newName) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Throw this song away?", isPresented: $askThrowAway, titleVisibility: .visible) {
            Button("Throw it away", role: .destructive) { maker.throwAway(); close(nil) }
        } message: { Text("The chords you put in are removed from this iPad.") }
        .confirmationDialog("Save these changes?", isPresented: Binding(get: { ticksToLeave != nil }, set: { if !$0 { ticksToLeave = nil } }),
                            titleVisibility: .visible, presenting: ticksToLeave) { _ in
            Button("Save the changes") { finish() }
            Button("Not now", role: .cancel) {}
        } message: { count in
            Text("The notes change, so \(count == 1 ? "one step you finished does" : "\(count) steps you finished do") not count for them. What stays the same stays done, and the rest comes back if you change the song back.")
        }
    }

    // MARK: Leaving

    private func close(_ saved: String?) {
        maker.leave()
        closed(saved)
        dismiss()
    }

    private func save() {
        let left = maker.ticksLeftBehind
        if left > 0 { ticksToLeave = left } else { finish() }
    }

    private func finish() {
        if let entry = maker.save() { close(entry) }
    }

    /// Brings what just changed into sight: a message at the top, or the end of the part being filled.
    private func show(_ reader: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            if maker.showsNotices { reader.scrollTo("notices", anchor: .top) } else { reader.scrollTo("end \(maker.part)") }
        }
    }

    // MARK: The page

    @ViewBuilder private var page: some View {
        if sideways && !sheet.isEmpty {
            HStack(alignment: .top, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.l) { nameField; notices; parts; order; howItGoes; throwAwayButton }
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: Space.l) { firstBars; ways; saveButton }
                    .frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: Space.l) {
                nameField
                notices
                parts
                if sheet.isEmpty {
                    Text("Next: the order of the parts, how fast it goes, and how you would like to play it. They appear here once there are a few chords.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                } else {
                    order
                    howItGoes
                    ways
                    firstBars
                    saveButton
                }
                throwAwayButton
            }
        }
    }

    private var nameField: some View {
        VStack(spacing: Space.s) {
            TextField("Name of the song", text: Binding(get: { sheet.name }, set: { name in maker.change("name") { $0.name = String(name.prefix(60)) } }))
                .font(.serifTitle(.largeTitle))
                .foregroundStyle(Color.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
            Rectangle().fill(Color.primary.opacity(0.14)).frame(height: 1.5)
        }
    }

    @ViewBuilder private var notices: some View {
        if !maker.notices.isEmpty {
            VStack(spacing: Space.s) { ForEach(maker.notices) { notice($0) } }.id("notices")
        }
    }

    private func notice(_ notice: ChordMaker.Notice) -> some View {
        let layout = narrow || large ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                Image(systemName: notice.isWarning ? "exclamationmark.triangle" : "info.circle").accessibilityHidden(true)
                (Text(notice.title).fontWeight(.semibold) + Text(" " + notice.text))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            HStack(spacing: Space.m) {
                switch notice.kind {
                case .capo:
                    Button("Move them to match") { maker.moveToCapo() }.buttonStyle(.bordered)
                    Button("Leave them") { maker.dismiss(notice) }.frame(minHeight: 44)
                case .unsaved:
                    Button("Go back to the saved song") { maker.dropUnsaved() }.buttonStyle(.bordered)
                    Button("OK") { maker.dismiss(notice) }.frame(minWidth: 44, minHeight: 44)
                case .read, .nothingRead:
                    Button("OK") { maker.dismiss(notice) }.frame(minWidth: 44, minHeight: 44)
                }
            }
            .font(.headline)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, Space.l).padding(.vertical, Space.s)
        .background(notice.isWarning ? Color(red: 0.995, green: 0.953, blue: 0.898) : Color.brand.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: Corner.button, style: .continuous))
    }

    // MARK: Parts

    @ViewBuilder private var parts: some View {
        ForEach(sheet.parts) { part in
            ChordPartCard(maker: maker, part: part, barsToALine: barsToALine,
                          rename: { newName = part.name; naming = part.id })
                .id(part.id)
        }
        HStack(spacing: Space.l) {
            Button { maker.addPart() } label: { Label("Add a part", systemImage: "plus").font(.headline).frame(minHeight: 30) }
                .buttonStyle(.bordered)
                .disabled(sheet.parts.count >= ChordSheet.mostParts)
            if sheet.isEmpty {
                Button("Fill in an example") { maker.fillExample() }.font(.headline).frame(minHeight: 44)
            }
        }
        if canTap { tapTheChanges }
    }

    /// Whether a part that is played has a chord.
    private var canTap: Bool { sheet.order.contains { !(sheet.part($0)?.boxes.isEmpty ?? true) } }

    private var tapTheChanges: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Button { tapper = ChangeTapper(app: app, maker: maker) } label: { Label("Tap the changes", systemImage: "hand.tap").font(.headline).frame(minHeight: 30) }
                .buttonStyle(.bordered)
            note("Play the recording and tap at each chord change. The app works out how long each chord lasts.")
        }
        .pageCard()
        .id("tap")
    }

    private var order: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            heading("Order", "\(sheet.barCount) bar\(sheet.barCount == 1 ? "" : "s"), \(ChordMakerView.time(sheet.seconds))")
            SideBySideOrUnder(spacing: Space.s, lineSpacing: Space.s) {
                ForEach(Array(sheet.order.enumerated()), id: \.offset) { index, id in orderChip(index, id) }
                Menu {
                    ForEach(sheet.parts) { part in Button(part.name) { maker.change { $0.order.append(part.id) } } }
                } label: {
                    Label("Add", systemImage: "plus").font(.headline).foregroundStyle(Color.brand)
                        .padding(.horizontal, 14).frame(minHeight: 44).background(Color.paperDeep, in: Capsule())
                }
                .accessibilityLabel("Add a part to the order")
            }
        }
        .pageCard()
    }

    private func orderChip(_ index: Int, _ id: String) -> some View {
        let name = sheet.part(id)?.name ?? ""
        return Menu {
            Button("Play it earlier", systemImage: "arrow.left") { maker.movePlace(index, by: -1) }.disabled(index == 0)
            Button("Play it later", systemImage: "arrow.right") { maker.movePlace(index, by: 1) }.disabled(index == sheet.order.count - 1)
            Button("Play it once more here", systemImage: "plus") { maker.change { $0.order.insert(id, at: index) } }
            Button("Take it out of the order", systemImage: "minus.circle", role: .destructive) { maker.change { $0.order.remove(at: index) } }
        } label: {
            HStack(spacing: 7) {
                Text("\(index + 1)").font(.footnote).foregroundStyle(Color.readableSecondary)
                Text(name).font(.headline).foregroundStyle(Color.ink)
            }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(Capsule().stroke(Color.primary.opacity(0.15), lineWidth: 1))
            .contentShape(Capsule())
        }
        .accessibilityLabel("\(index + 1), \(name)")
        .accessibilityHint("Moves it or takes it out.")
    }

    static func time(_ seconds: Double) -> String {
        let s = Int((seconds / 5).rounded()) * 5
        if s < 60 { return "about \(max(s, 5)) seconds" }
        return "about \(s / 60) minute\(s / 60 == 1 ? "" : "s")" + (s % 60 == 0 ? "" : " \(s % 60)")
    }

    // MARK: How it goes

    private var howItGoes: some View {
        let two = !narrow && !large && !sideways
        let layout = two ? AnyLayout(HStackLayout(alignment: .top, spacing: Space.xl)) : AnyLayout(VStackLayout(alignment: .leading, spacing: Space.l))
        return VStack(alignment: .leading, spacing: Space.l) {
            heading("How it goes")
            layout { beats; speed }
            layout { key; move }
            if let text = sheet.respelling { note(text) }
            if let text = sheet.recordingText { note(text) }
        }
        .pageCard()
        .id("how")
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
    }

    private func labelled<V: View>(_ title: String, @ViewBuilder _ control: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline).foregroundStyle(Color.readableSecondary)
            control()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var beats: some View {
        labelled("Beats") {
            Picker("Beats", selection: Binding(get: { sheet.beats }, set: { beats in maker.change { $0.beats = beats } })) {
                ForEach(ChordSheet.Beats.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
        }
    }

    private var speed: some View {
        labelled("Speed") {
            SideBySideOrUnder(spacing: Space.m, lineSpacing: Space.s) {
                HStack(spacing: Space.s) {
                    stepButton("minus", "Slower") { maker.setSpeed(sheet.speed - 1) }
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(sheet.speed)").font(.title3.weight(.bold)).monospacedDigit()
                        Text("beats a minute").font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                    .fixedSize()
                    .frame(minWidth: 138)
                    .accessibilityElement(children: .combine)
                    stepButton("plus", "Faster") { maker.setSpeed(sheet.speed + 1) }
                }
                Button { maker.tapAlong() } label: { Label("Tap along", systemImage: "hand.tap").font(.headline).frame(minHeight: 30) }
                    .buttonStyle(.bordered)
                    .accessibilityHint("Tap this button on each beat of the recording, and the speed follows.")
            }
        }
    }

    private var key: some View {
        labelled(sheet.chosenKey == nil ? "Key, worked out from the chords" : "Key, chosen by you") {
            ChordKeyMenu(maker: maker).fixedSize()
        }
    }

    private var move: some View {
        labelled("Move all the chords") {
            HStack(spacing: Space.s) {
                stepButton("minus", "Down a semitone") { maker.change { $0.move(by: -1) } }
                    .disabled(sheet.moved <= ChordSheet.moves.lowerBound)
                Text(sheet.movedText).font(.headline).foregroundStyle(Color.ink).frame(minWidth: 160)
                stepButton("plus", "Up a semitone") { maker.change { $0.move(by: 1) } }
                    .disabled(sheet.moved >= ChordSheet.moves.upperBound)
            }
        }
    }

    private func stepButton(_ symbol: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.headline).frame(width: 24, height: 30) }
            .buttonStyle(.bordered)
            .buttonRepeatBehavior(.enabled)
            .accessibilityLabel(name)
    }

    // MARK: Ways, first bars, save

    private var ways: some View {
        let list = ChordWay.inOrder(sheet.beats), columns = narrow || large || sideways ? 1 : 2
        return VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                heading("How to play it")
                note("Easiest first. Levels are the app\u{2019}s own estimate. You can change this later.")
            }
            Grid(horizontalSpacing: Space.m, verticalSpacing: Space.m) {
                ForEach(Array(stride(from: 0, to: list.count, by: columns)), id: \.self) { row in
                    GridRow {
                        ForEach(list[row..<min(row + columns, list.count)]) { way in wayCard(way) }
                        if row + columns > list.count { Color.clear.gridCellUnsizedAxes(.vertical) }
                    }
                }
            }
            // Its own height: beside a longer column of parts, the cards took all the height there was and stood half empty.
            .fixedSize(horizontal: false, vertical: true)
            if let easier = maker.easier {
                HStack(spacing: Space.m) {
                    note("With the chords moved \(easier.by > 0 ? "up" : "down") \(abs(easier.by)) semitone\(abs(easier.by) == 1 ? "" : "s"), this way is Level \(easier.level). The recording would then sound different from your part.")
                    Button("Move them") { maker.change { $0.move(by: easier.by) } }.buttonStyle(.bordered).font(.headline).fixedSize()
                }
            }
            WayLegend()
        }
        .pageCard()
        .id("ways")
    }

    private func wayCard(_ way: ChordWay) -> some View {
        let level = maker.levels[way], fits = way == maker.fitting && (level ?? 9) <= app.learnerLevel
        return WayCard(way: way, beats: sheet.beats, line: way.line, badge: level.map { "Level \($0)" + (fits ? " \u{00B7} fits you" : "") }, goodBadge: fits,
                       chosen: way == maker.way, playing: maker.playing == .way(way),
                       choose: { maker.stopPlaying(); maker.change { $0.way = way } }, play: { maker.play(.way(way)) })
    }

    private var firstBars: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                heading("The first bars")
                Spacer(minLength: Space.s)
                if maker.firstBars != nil {
                    Button { maker.play(.firstBars) } label: {
                        Label(maker.playing == .firstBars ? "Stop" : "Listen", systemImage: maker.playing == .firstBars ? "stop.fill" : "play.fill")
                            .font(.headline).frame(minHeight: 30)
                    }
                    .buttonStyle(.bordered)
                }
            }
            if let problem = sheet.problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(Color.ink)
            } else if let first = maker.firstBars {
                FirstBarsNotation(xml: first.xml)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
            Text("Made by the app from your chords. No teacher has checked it.").font(.footnote).foregroundStyle(Color.readableSecondary)
        }
        .pageCard()
    }

    private var saveButton: some View {
        Button { save() } label: {
            Text(maker.wasFinished ? "Save the changes" : "Save and open the song").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!maker.canSave)
    }

    @ViewBuilder private var throwAwayButton: some View {
        if !maker.wasFinished && !sheet.isEmpty {
            Button("Throw this song away", role: .destructive) { askThrowAway = true }.frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private func heading(_ title: String, _ line: String? = nil) -> some View {
        SideBySideOrUnder(spacing: Space.m, lineSpacing: 2) {
            Text(title).font(.serifTitle(.title2)).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
            if let line { Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary) }
        }
    }
}

// MARK: - A part and its boxes

/// A part: its name, how long it is, and a box for each chord, four bars to a line.
private struct ChordPartCard: View {
    @ObservedObject var maker: ChordMaker
    let part: ChordSheet.Part
    let barsToALine: Int
    let rename: () -> Void
    @ScaledMetric(relativeTo: .title3) private var boxHeight: CGFloat = 56

    private var isCurrent: Bool { maker.part == part.id }
    private static let names = ["Verse", "Chorus", "Bridge", "Intro", "Pre-chorus", "Solo", "Ending"]

    var body: some View {
        let bars = maker.sheet.layout(of: part)
        let ghosts = isCurrent ? maker.ghosts : []
        VStack(alignment: .leading, spacing: Space.m) {
            header(bars: bars.count)
            boxes(bars, ghosts: ghosts)
            if part.boxes.isEmpty && ghosts.isEmpty && isCurrent && maker.sheet.isEmpty {
                Text("One box is one bar. Tap a chord below, type them, or copy a page of chords and tap Paste: the app keeps the chords and drops the words.")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            ForEach(unknown, id: \.self) { help in
                Label(help, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Color.ink)
            }
        }
        .pageCard()
        // The part that the next chords go to has a line of the app's blue at its side, when there are several.
        .overlay(alignment: .leading) {
            if isCurrent && maker.sheet.parts.count > 1 {
                Capsule().fill(Color.brand).frame(width: 4).padding(.vertical, Space.l).offset(x: -1)
            }
        }
    }

    /// Each unknown name once, with what to type instead.
    private var unknown: [String] {
        part.boxes.compactMap(\.reading.help).reduce(into: []) { if !$0.contains($1.message) { $0.append($1.message) } }
    }

    private func header(bars: Int) -> some View {
        HStack(spacing: Space.s) {
            Menu {
                ForEach(ChordPartCard.names, id: \.self) { name in Button(name) { maker.rename(part.id, to: name) } }
                Divider()
                Button("Another name\u{2026}", systemImage: "pencil", action: rename)
            } label: {
                HStack(spacing: Space.s) {
                    Text(part.name).font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                }
                .frame(minHeight: 44)
            }
            .accessibilityLabel("Part: \(part.name)")
            .accessibilityHint("Changes its name.")
            Text(bars == 0 ? "no chords yet" : "\(bars) bar\(bars == 1 ? "" : "s")").font(.subheadline).foregroundStyle(Color.readableSecondary)
            Spacer(minLength: 0)
            Menu {
                Button("Put a copy after the others", systemImage: "plus.square.on.square") { maker.copyPart(part.id) }
                Menu("Make every box") {
                    Button("Half a bar") { maker.setAllLengths(part.id, 2) }
                    Button("One bar") { maker.setAllLengths(part.id, 4) }
                    Button("Two bars") { maker.setAllLengths(part.id, 8) }
                }
                Button("Delete \(part.name)", systemImage: "trash", role: .destructive) { maker.change { $0.removePart(part.id) } }
            } label: {
                Image(systemName: "ellipsis").font(.title3.weight(.semibold)).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("More for \(part.name)")
        }
    }

    private enum Cell: Hashable { case bar(Int), ghost(Int), add }

    private func boxes(_ bars: [[ChordSheet.Slot]], ghosts: [ChordSheet.Box]) -> some View {
        let cells = bars.indices.map(Cell.bar) + ghosts.indices.map(Cell.ghost) + (ghosts.isEmpty ? [.add] : [])
        return VStack(spacing: Space.s) {
            ForEach(Array(stride(from: 0, to: cells.count, by: barsToALine)), id: \.self) { row in
                HStack(spacing: Space.s) {
                    ForEach(0..<barsToALine, id: \.self) { column in
                        if row + column < cells.count {
                            cell(cells[row + column], bars: bars, ghosts: ghosts).frame(maxWidth: .infinity)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
                        }
                    }
                }
                .frame(height: boxHeight)
                // The last line can be scrolled to: it is where the next chord goes.
                .background { if row + barsToALine >= cells.count { Color.clear.id("end \(part.id)") } }
                .background { Color.clear.id("line \(part.id) \(row / barsToALine)") }
            }
        }
    }

    @ViewBuilder private func cell(_ cell: Cell, bars: [[ChordSheet.Slot]], ghosts: [ChordSheet.Box]) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous)
        switch cell {
        case .bar(let index):
            BarRow(shares: bars[index].map { CGFloat($0.length) }, spacing: 5) {
                ForEach(Array(bars[index].enumerated()), id: \.offset) { _, slot in
                    let goesOn = index > 0 && bars[index - 1].last?.box == slot.box
                    chordBox(slot.box, bar: index + 1, goesOn: goesOn, small: slot.length <= 4 && bars[index].count > 1)
                }
            }
        case .ghost(let index):
            Text(ghosts[index].shown).font(.title3.weight(.bold)).foregroundStyle(Color.readableSecondary)
                .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(shape.stroke(Color.brand.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        case .add:
            Button { maker.fill(part.id, typing: true) } label: {
                Image(systemName: "plus").font(.title2.weight(.semibold)).foregroundStyle(Color.brand)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(shape.stroke(Color.brand.opacity(isCurrent ? 0.65 : 0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add chords to \(part.name)")
        }
    }

    private func chordBox(_ index: Int, bar: Int, goesOn: Bool, small: Bool) -> some View {
        let box = part.boxes[index], place = ChordMaker.Selection(part: part.id, box: index)
        let chosen = maker.selected == place, unknown = box.reading.help != nil
        let shape = RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous)
        let ink: Color = chosen ? .white : unknown ? .timing : goesOn ? .readableSecondary : .ink
        let fill: Color = chosen ? .brand : unknown ? Color(red: 0.995, green: 0.953, blue: 0.898) : Color.brand.opacity(goesOn ? 0.02 : 0.06)
        return Button { maker.select(place) } label: {
            Text(goesOn ? "\u{2014}" : box.shown)
                .font(small ? .headline.weight(.bold) : .title3.weight(.bold))
                .foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.45)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(fill, in: shape)
                .overlay(shape.stroke(unknown ? Color.timing : Color.brand.opacity(0.25), lineWidth: unknown ? 2 : 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(goesOn ? "Bar \(bar), \(box.shown) goes on" : "Bar \(bar), \(box.shown)\(unknown ? ", not a chord the app knows" : "")")
        .accessibilityHint(chosen ? "Tap again when it is right." : "Changes this chord.")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// The boxes of one bar side by side, each as wide as its share of the bar.
struct BarRow: Layout {
    let shares: [CGFloat]
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 160, height: 56))
        return CGSize(width: size.width.isFinite ? size.width : 160, height: size.height.isFinite ? size.height : 56)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let total = max(shares.reduce(0, +), 1), room = bounds.width - spacing * CGFloat(max(subviews.count - 1, 0))
        var x = bounds.minX
        for (subview, share) in zip(subviews, shares) {
            let width = room * share / total
            subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

// MARK: - The bar along the bottom

/// The key's usual chords, and under them the field to type in, or the choices for the box being changed.
private struct ChordDock: View {
    @ObservedObject var maker: ChordMaker
    let narrow: Bool
    let large: Bool
    @State private var retyping = false
    @State private var newText = ""

    var body: some View {
        VStack(spacing: Space.s) {
            if narrow || large {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: Space.s) { chords; ChordKeyMenu(maker: maker) } }
            } else {
                HStack(spacing: Space.s) { chords; ChordKeyMenu(maker: maker) }
            }
            if maker.selected != nil { change } else { type }
        }
        .padding(.horizontal, narrow ? Space.m : 20)
        .padding(.vertical, Space.s + 2)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.985, green: 0.98, blue: 0.97), ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1) }
        .alert("Type this chord", isPresented: $retyping) {
            TextField("Am7, D/F\u{266F}, Csus4", text: $newText).autocorrectionDisabled().textInputAutocapitalization(.never)
            Button("OK") { if !newText.trimmingCharacters(in: .whitespaces).isEmpty { maker.setText(newText) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private var chords: some View {
        ForEach(maker.sheet.key.usualChords, id: \.self) { chord in
            Button { maker.tap(chord) } label: {
                Text(chord.symbol).font(.title3.weight(.bold)).foregroundStyle(Color.brand).lineLimit(1)
                    .padding(.horizontal, Space.s)
                    .frame(minWidth: 54, maxWidth: .infinity, minHeight: 48)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous).stroke(Color.brand.opacity(0.35), lineWidth: 1.5))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(maker.selected == nil ? "Adds a bar to \(maker.partName)." : "Puts it in the chosen box and goes to the next one.")
        }
    }

    private var type: some View {
        let layout = large ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.s))
        return layout {
            ChordTextField(text: $maker.typed, asked: maker.typingAsked, submit: { maker.addTyped() }, paste: { maker.paste($0) })
                .frame(maxWidth: .infinity, minHeight: 46)
                .padding(.horizontal, Space.m)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous)
                    .stroke(maker.typed.isEmpty ? Color.primary.opacity(0.18) : Color.brand, lineWidth: maker.typed.isEmpty ? 1.5 : 2))
            HStack(spacing: Space.s) {
                if !maker.typed.isEmpty {
                    Button { maker.addTyped() } label: { Text("Add").font(.headline).frame(minHeight: 32) }.buttonStyle(.borderedProminent)
                }
                // The system's own button, so the iPad does not ask each time whether the app may read what was copied.
                PasteButton(payloadType: String.self) { copied in
                    DispatchQueue.main.async { maker.paste(copied.joined(separator: "\n")) }
                }
                .tint(Color.brand)
                .controlSize(.large)
            }
        }
    }

    // MARK: Changing a box

    /// On one line where it all fits, else on two, so that Remove and Done are always on the screen.
    private var change: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s) { place; kinds; length; Spacer(minLength: 0); ends }
            VStack(spacing: Space.s) {
                HStack(spacing: Space.s) { place; Spacer(minLength: 0); length; ends }
                scrolling { kinds }
            }
            VStack(spacing: Space.s) {
                HStack(spacing: Space.s) { place; Spacer(minLength: 0); ends }
                scrolling { length; kinds }
            }
        }
        .frame(minHeight: 46)
    }

    private func scrolling<Row: View>(@ViewBuilder _ row: () -> Row) -> some View {
        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: Space.s, content: row) }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            // It scrolls, so it fits in any width.
            .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
    }

    private var place: some View {
        Text(maker.selectedBar.map { "Changing bar \($0)" } ?? "").font(.headline).foregroundStyle(Color.ink).fixedSize()
    }

    @ViewBuilder private var kinds: some View {
        let box = maker.selectedBox, chord = box?.reading.chord
        if let near = box?.reading.help?.suggestion {
            Button("Use \(near)") { maker.setText(near) }.buttonStyle(.borderedProminent).font(.headline).fixedSize()
        }
        if let chord {
            ForEach(TypedChord.Kind.buttons, id: \.self) { kind in
                kindButton(kind.suffix, pressed: chord.kind.has(kind)) { maker.setKind(chord.kind.tapped(kind)) }
            }
        }
        more(chord)
    }

    private var length: some View {
        Picker("How long", selection: Binding(get: { maker.selectedBox?.length ?? 4 }, set: { maker.setLength($0) })) {
            Text("\u{00BD} bar").tag(2); Text("1 bar").tag(4); Text("2 bars").tag(8)
        }
        .pickerStyle(.segmented).fixedSize()
    }

    @ViewBuilder private var ends: some View {
        Button("Remove", role: .destructive) { maker.removeBox() }.font(.headline).fixedSize().frame(minHeight: 44).padding(.horizontal, Space.xs)
        Button { maker.deselect() } label: { Text("Done").font(.headline).fixedSize().frame(minHeight: 32) }.buttonStyle(.bordered)
    }

    private func kindButton(_ title: String, pressed: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(pressed ? Color.white : Color.brand).fixedSize()
                .frame(minWidth: 46, minHeight: 44)
                .padding(.horizontal, 6)
                .background(pressed ? Color.brand : Color.brand.opacity(0.13), in: RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(pressed ? .isSelected : [])
    }

    /// Every other kind of chord, any low note, any root, and silence.
    private func more(_ chord: TypedChord?) -> some View {
        Menu("More") {
            Button("Type it\u{2026}", systemImage: "keyboard") { newText = maker.selectedBox?.text ?? ""; retyping = true }
            if let chord {
                Menu("Kind of chord") {
                    ForEach(TypedChord.Kind.allCases, id: \.self) { kind in
                        Button(TypedChord(chord.root, kind).symbol) { maker.setKind(kind) }
                    }
                }
                Menu("Lowest note") {
                    Button("The chord\u{2019}s own") { maker.setBass(nil) }
                    ForEach(roots, id: \.self) { note in Button("\(note)") { maker.setBass(note) } }
                }
            }
            Menu("Another chord") {
                ForEach(roots, id: \.self) { note in Button("\(note)") { maker.setText(note.ascii) } }
            }
            Button("Silence (N.C.)") { maker.setText("N.C.") }
        }
        .font(.headline)
        .buttonStyle(.bordered)
    }

    private var roots: [NoteName] { maker.sheet.key.everyNote }
}

/// "G major", with every key to choose from, and back to the app's own reading.
private struct ChordKeyMenu: View {
    @ObservedObject var maker: ChordMaker

    var body: some View {
        Menu {
            if maker.sheet.chosenKey != nil {
                Button("Work it out from the chords", systemImage: "wand.and.stars") { maker.change { $0.chosenKey = nil } }
            }
            Menu("Major") { keys(minor: false) }
            Menu("Minor") { keys(minor: true) }
        } label: {
            HStack(spacing: Space.s) {
                Text(maker.sheet.key.name).font(.headline).lineLimit(1)
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(Color.brand)
            .padding(.horizontal, 14).frame(minHeight: 48)
            .background(Color.brand.opacity(0.15), in: RoundedRectangle(cornerRadius: Corner.button - 2, style: .continuous))
        }
        .fixedSize()
        .accessibilityLabel("Key: \(maker.sheet.key.name)")
        .accessibilityHint("The chords beside it are the ones this key uses most.")
    }

    private func keys(minor: Bool) -> some View {
        ForEach(ChordKey.all(minor: minor), id: \.self) { key in
            Button { maker.change { $0.chosenKey = key } } label: {
                if key == maker.sheet.key { Label(key.name, systemImage: "checkmark") } else { Text(key.name) }
            }
        }
    }
}

/// The field chords are typed in. UIKit's, because it must leave what is typed alone (no correction, capitals or curly
/// marks), and because a whole page pasted into it must arrive with its lines.
private struct ChordTextField: UIViewRepresentable {
    @Binding var text: String
    /// Brings the keyboard up each time it changes.
    let asked: Int
    let submit: () -> Void
    let paste: (String) -> Void

    final class Field: UITextField {
        var pasted: ((String) -> Void)?
        override func paste(_ sender: Any?) {
            // One short line goes into the field; anything longer is a page.
            guard let text = UIPasteboard.general.string else { return }
            if text.contains("\n") || text.count > 80 { pasted?(text) } else { super.paste(sender) }
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: ChordTextField
        var asked: Int
        init(_ parent: ChordTextField) { self.parent = parent; asked = parent.asked }
        @objc func edited(_ field: UITextField) { parent.text = field.text ?? "" }
        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            if (field.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty { field.resignFirstResponder() } else { parent.submit() }
            return false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.placeholder = "Or type them here: G D/F\u{266F} Em C"
        field.font = UIFontMetrics(forTextStyle: .title3).scaledFont(for: .systemFont(ofSize: 20, weight: .medium))
        field.adjustsFontForContentSizeCategory = true
        field.textColor = UIColor(Color.ink)
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.smartInsertDeleteType = .no
        field.keyboardType = .asciiCapable
        field.returnKeyType = .done
        // No row of suggestions above the keyboard: sideways, the boxes need that room.
        field.inputAssistantItem.leadingBarButtonGroups = []
        field.inputAssistantItem.trailingBarButtonGroups = []
        field.accessibilityLabel = "Type chords"
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.edited(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    /// One line high and as wide as there is room. Without this a text field takes all the height it is offered, which
    /// at the bottom of the page is the whole page.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        let own = uiView.intrinsicContentSize
        let width = proposal.width.map { $0.isFinite ? $0 : own.width } ?? own.width
        return CGSize(width: width, height: own.height)
    }

    func updateUIView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        field.pasted = paste
        if field.text != text { field.text = text }
        if context.coordinator.asked != asked {
            context.coordinator.asked = asked
            DispatchQueue.main.async { field.becomeFirstResponder() }
        }
    }
}

// MARK: - The first bars

/// The first bars as the practice screen draws them, at least two to a line, in a box as tall as the music. One web page
/// for as long as the card is there: it draws again when the music changes, instead of opening another page each time.
private struct FirstBarsNotation: View {
    let xml: String
    @StateObject private var controller = NotationController()
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0
    @State private var height: CGFloat = 260

    var body: some View {
        NotationView(controller: controller)
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25)))
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { width = proxy.size.width; draw() }
                        .onChange(of: proxy.size.width) { _, now in width = now; draw() }
                }
            }
            .onChange(of: xml) { _, _ in draw() }
            .onChange(of: typeSize) { _, _ in draw() }
            .accessibilityLabel("The first bars of the music")
    }

    private func draw() {
        // Measured in a browser over every way of playing: the largest size that still puts two bars on a line.
        let size = (width >= 600 ? 0.9 : width >= 490 ? 0.8 : 0.7) * NotationScale.factor(for: typeSize)
        controller.onExampleHeight = { height = min(max($0, 160), 700) }
        controller.exampleFloor = size
        controller.load(xml: xml, zoom: size)
    }
}
