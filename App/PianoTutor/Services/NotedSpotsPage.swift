import SwiftUI
import UIKit
import PianoCore

/// "Things you noted" in Settings: every spot noted with the flag, newest first, to open again, say more about, copy, send
/// or delete (docs/SOMETHING-OFF.md).
struct NotedSpotsPage: View {
    @EnvironmentObject private var app: AppModel
    /// The notes written out in full. Nil until that is done, away from the main thread.
    @State private var rows: [Row]?
    @State private var file = FileToShare()
    @State private var copied = false
    @State private var writing: Writing?
    @State private var opened: NotedSpot?
    @State private var deleting: Row?

    fileprivate struct Row: Identifiable {
        /// As in the text to send, so that "note 3" is the same one here and there.
        let number: Int
        let spot: NotedSpot
        let canOpen: Bool
        var id: String { spot.id }
    }
    /// What the words sheet is open for: a note in the list, or a new one.
    private struct Writing: Identifiable {
        let spot: NotedSpot?
        let id: String

        init(_ spot: NotedSpot? = nil) { self.spot = spot; id = spot?.id ?? UUID().uuidString }
    }

    var body: some View {
        let count = app.progress.notedSpots.count
        SettingsPage(title: SettingsMore.noted.title) {
            Section {
                Button { withText { UIPasteboard.general.string = $0; showCopied() } } label: {
                    Label(copied ? "Copied" : "Copy all", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(count == 0)
                .opacity(count == 0 ? 0.4 : 1)   // the list's own colours leave a disabled row looking ready to press
                Button { withText { text in file.make { try app.makeNotedText(text) } } } label: {
                    Label("Save or send", systemImage: "square.and.arrow.up")
                }
                .disabled(count == 0)
                .opacity(count == 0 ? 0.4 : 1)   // the list's own colours leave a disabled row looking ready to press
                Button { writing = Writing() } label: { Label("Add a note", systemImage: "square.and.pencil") }
            } footer: { SettingsFooter(footer(count)) }
            if count == 0 {
                Section {
                    Text("Nothing noted yet. When something looks or sounds wrong while you practise, tap the flag at the top of the screen. The music goes on, and the spot is kept here.")
                        .foregroundStyle(Color.readableSecondary)
                }
            } else if let rows {
                Section {
                    ForEach(rows) { row in
                        NotedSpotRow(row: row, open: { opened = row.spot }, write: { writing = Writing(row.spot) }, delete: { deleting = row })
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task(id: app.progress.notedSpots) { await writeOut() }
        .navigationDestination(item: $opened) { NotedSpotScreen(spot: $0) }
        .sheet(item: $writing) { writing in
            if let spot = writing.spot {
                SpotWordsSheet(title: "Your words", heading: spot.heading, asksWhat: spot.place != nil, about: spot.about, words: spot.words) {
                    app.say($0, $1, ofNote: spot.id)
                }
            } else {
                SpotWordsSheet(title: "Add a note", heading: "Anything you noticed, on any page", asksWhat: false) { _, words in
                    app.writeNote(words, id: writing.id)
                }
            }
        }
        .confirmationDialog("Delete this note?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { row in
            Button("Delete", role: .destructive) { app.deleteNote(row.id) }
        } message: { Text("\($0.spot.heading). This can\u{2019}t be undone.") }
        .sharing($file)
    }

    private func footer(_ count: Int) -> String {
        let room = AppProgress.notedSpotsLength - count
        let limit = room > 10 ? "" : " The list holds \(AppProgress.notedSpotsLength) notes"
            + (room > 0 ? ", and has room for \(room) more. After that the oldest leave it." : " and is full: each new one pushes out the oldest.")
        return "Copying and sending give one text with all your notes. Nothing leaves this iPad unless you send it, and your name is not in it.\(limit)"
    }

    private func writeOut() async {
        let kept = app.progress.notedSpots, songs = app.songs
        let made = await Task.detached(priority: .userInitiated) {
            kept.enumerated().map { i, one in
                let spot = one.spot
                return Row(number: i + 1, spot: spot, canOpen: spot.place?.base(in: songs) != nil)
            }.reversed() as [Row]
        }.value
        if !Task.isCancelled { rows = made }
    }

    private func withText(_ act: @escaping (String) -> Void) {
        let kept = app.progress.notedSpots
        Task { @MainActor in
            act(await Task.detached(priority: .userInitiated) { NotedText.make(kept.map(\.spot)) }.value)
        }
    }

    private func showCopied() {
        copied = true
        UIAccessibility.post(notification: .announcement, argument: "Copied")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
    }
}

private struct NotedSpotRow: View {
    let row: NotedSpotsPage.Row
    let open: () -> Void
    let write: () -> Void
    let delete: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.settingsAreNarrow) private var narrow

    var body: some View {
        let spot = row.spot
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(row.number). \(spot.heading)").font(.headline)
                Text(under).font(.subheadline).foregroundStyle(Color.readableSecondary)
                if !spot.lineText.isEmpty { Text("The line said: \(spot.lineText)").font(.subheadline) }
                if !spot.said.isEmpty { Text("You said: \(spot.said)").font(.subheadline) }
                if spot.place != nil, !row.canOpen {
                    Text("This one can\u{2019}t be opened: it was in a lesson, or in a song that is no longer here.")
                        .font(.footnote).foregroundStyle(Color.readableSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            // One under the other in Split View and with large text; from the page's width, never the row's own (`SettingRow`).
            Group {
                if narrow || typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 0) { actions }
                } else {
                    HStack(spacing: Space.xl) { actions }
                }
            }
            // Borderless, or a tap anywhere in the row would press all three.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var actions: some View {
        if row.canOpen { Button("Open this spot", action: open).frame(minHeight: 44) }
        Button(row.spot.said.isEmpty ? "Add words" : "Change the words", action: write).frame(minHeight: 44)
        Button("Delete", role: .destructive, action: delete).frame(minHeight: 44)
    }

    /// "Right hand, Wait for me · 25 December, 14:05".
    private var under: String {
        let day = row.spot.date.formatted(date: .long, time: .shortened)
        guard let place = row.spot.place else { return day }
        let hand = place.handText.prefix(1).uppercased() + place.handText.dropFirst()
        return "\(hand), \(place.modeText) · \(day)"
    }
}

/// The practice screen on a noted spot: the same bars, hand, mode, speed and hints. A warm-up, a hard part's drill and an
/// easier version are worked out again first.
struct NotedSpotScreen: View {
    @EnvironmentObject private var app: AppModel
    let spot: NotedSpot
    @State private var found: Found?
    @State private var gone = false

    private struct Found: Sendable {
        let song: SongEntry
        let easier: EasierStep?
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            if let found, let place = spot.place {
                // By heart it opens as Just play, so that the bars are there to look at.
                let step = place.byHeart || place.exercise ? nil : found.song.steps.first { $0.id == place.stepId && $0.kind != .mix }
                PracticeView(app: app, song: found.song, step: step, easier: found.easier,
                             justPlay: step == nil && found.easier == nil && !place.exercise, spot: spot,
                             // An exercise's runs were not saved to the song, and are not here.
                             onExerciseFinished: place.exercise ? { _, _, _ in } : nil)
            } else if gone {
                Text("This spot can\u{2019}t be opened: its song has changed or is no longer here.")
                    .multilineTextAlignment(.center).padding(Space.xl)
            } else {
                ProgressView()
            }
        }
        .task {
            guard found == nil, let place = spot.place else { gone = found == nil; return }
            let songs = app.songs, size = app.progress.settings.handSize
            let familiar = place.base(in: songs).map { HardParts.familiarChords(progress: app.progress, except: $0.id) } ?? []
            let made = await Task.detached(priority: .userInitiated) {
                place.piece(in: songs, familiarChords: familiar, handSize: size).map { Found(song: $0.song, easier: $0.easier) }
            }.value
            if let made { found = made } else { gone = true }
        }
    }
}
