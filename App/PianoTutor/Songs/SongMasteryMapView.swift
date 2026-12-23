import SwiftUI
import PianoCore

private extension SongMasteryMap.Status {
    var symbol: String {
        switch self {
        case .mastered: "checkmark.circle.fill"
        case .developing: "circle.lefthalf.filled"
        case .needsWork: "arrow.counterclockwise.circle.fill"
        case .unplayed: "circle"
        }
    }

    var color: Color {
        switch self {
        case .mastered: .correct
        case .developing: .ink
        case .needsWork: .timing
        case .unplayed: .readableSecondary
        }
    }

    var height: CGFloat {
        switch self {
        case .mastered: 20
        case .developing: 14
        case .needsWork: 9
        case .unplayed: 4
        }
    }
}

private struct PhraseStrip: View {
    let map: SongMasteryMap

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .bottom, spacing: map.phrases.count > 24 ? 1 : Space.xs) {
                ForEach(map.phrases) { phrase in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(phrase.status == .unplayed ? Color.paperDeep : phrase.status.color)
                        .frame(height: phrase.status.height)
                }
            }
            .frame(height: 20, alignment: .bottom)
            .accessibilityHidden(true)
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var summary: String {
        let total = map.phrases.count
        if map.phrases.allSatisfy({ $0.status == .unplayed }) {
            return total == 1 ? "Start with this phrase" : "Choose a phrase to start"
        }
        let count = "\(map.mastered) of \(total) mastered"
        if map.needsWork == 1 { return count + " · 1 needs work" }
        if map.needsWork > 1 { return count + " · \(map.needsWork) need work" }
        let developing = map.phrases.filter { $0.status == .developing }.count
        return developing == 0 ? count : count + " · \(developing) developing"
    }
}

/// The compact entry always describes the full score. Refresh on return from practice.
struct SongMasteryLink: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    @State private var map: SongMasteryMap?

    var body: some View {
        NavigationLink {
            SongMasteryMapView(song: song)
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                Label("Mastery map", systemImage: "chart.bar.fill").font(.headline).foregroundStyle(Color.brand)
                if let map {
                    PhraseStrip(map: map)
                    if map.hands.count > 1 {
                        Text("All notes · Open to see each hand").font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                }
            }
            .padding(.vertical, Space.xs)
            .accessibilityElement(children: .combine)
        }
        .onAppear { map = SongMasteryMap(song: song, progress: app.songProgress(song.id)) }
    }
}

struct SongMasteryMapView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    let song: SongEntry
    @State private var hand: HandSelection = .both
    @State private var withoutHelp = false
    @State private var map: SongMasteryMap?

    var body: some View {
        ScrollView {
            if let map {
                VStack(alignment: .leading, spacing: Space.l) {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text(song.title).font(.serifTitle(.title2)).accessibilityAddTraits(.isHeader)
                        if map.hands.count > 1 {
                            Picker("Hands to practise", selection: $hand) {
                                ForEach(map.hands, id: \.self) { option in
                                    Text(option == .both ? "All notes" : option == .left ? "Left" : "Right").tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        PhraseStrip(map: map)
                        Toggle("Practise without hints or hand cues", isOn: $withoutHelp)
                    }
                    .pageCard()
                    BalancedCards(minWidth: typeSize.isAccessibilitySize ? 480 : 256, spacing: Space.m) {
                        ForEach(map.phrases) { phrase in
                            NavigationLink {
                                PracticeView(app: app, song: song, step: phrase.step, unassisted: withoutHelp)
                            } label: {
                                phraseCard(phrase)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("Mastered means a full-speed pass with no wrong, missed or extra notes, hints or note names. A clean run of the whole piece counts too. A later check shows how the same phrase went on another day.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                }
                .padding(Space.l)
            }
        }
        .paperPage()
        .navigationTitle("Mastery map")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .onAppear { refresh() }
        .onChange(of: hand) { _, _ in refresh() }
        .onChange(of: app.progress.songs[song.id]?.gradedRuns) { _, _ in refresh() }
    }

    private func refresh() {
        map = SongMasteryMap(song: song, progress: app.songProgress(song.id), hand: hand)
    }

    private func phraseCard(_ phrase: SongMasteryMap.Phrase) -> some View {
        let record = phrase.record
        let step = phrase.step
        return VStack(alignment: .leading, spacing: Space.s) {
            Text("Phrase \(phrase.id + 1)").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
            Text(phrase.bars).font(.serifTitle(.title2))
            Label(phrase.status.rawValue, systemImage: phrase.status.symbol)
                .font(.headline).foregroundStyle(phrase.status.color)
            if let tempo = record?.bestCleanTempo {
                Text("Best without help · \(tempo)%")
            }
            if let tempo = record?.bestWithHelp {
                Text("Best with help · \(tempo)%")
            }
            if let tempo = record?.lastCheckTempo, let clean = record?.lastCheckClean {
                Text(clean ? "Clean later check at \(tempo)%" : "Later check at \(tempo)% needs work")
            }
            Spacer(minLength: Space.xs)
            Label(step.mode == .wait ? "Find the notes" : "Practise at \(step.tempoPercent)%", systemImage: "play.fill")
                .font(.headline).foregroundStyle(Color.brand)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, Space.s)
                .background(Color.brand.opacity(0.09), in: RoundedRectangle(cornerRadius: Corner.button))
        }
        .font(.subheadline)
        .foregroundStyle(Color.ink)
        .multilineTextAlignment(.leading)
        .rowCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
