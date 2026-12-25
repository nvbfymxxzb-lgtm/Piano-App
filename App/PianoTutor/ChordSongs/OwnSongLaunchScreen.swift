import SwiftUI
import PianoCore

/// The pages of a song made from its chords, opened by `-uiScreen own:<page>` for the cloud build's pictures and its
/// scripted run. No effect in normal use. The chords are the page's own example, and a page with something to put right.
///
/// `making` the example, `making@how` and `making@ways` lower down it; `empty`; `half` a page being filled, with an unknown
/// chord and a page's capo; `long` a pasted song as long as a real one (made up); `change` a box being changed; `typing` with
/// the keyboard up; `song` the saved song's page;
/// `play` its Play along; `heart` the same song learned by heart; `run` saves the example and opens its first step with both hands, for `-uiAutoPlay`; `check`
/// after `run`, in a fresh launch: writes what came back to `own-song-check.json` and shows the song's page.
///
/// `tap@beat`, `tap@changes`, `tap@again` and `tap@result` are "Tap the changes" at each of its stages, for pictures. `tap@run`
/// taps through the example, uses what came of it, undoes and uses it again, and saves the song; `tapcheck`, in a fresh
/// launch, writes the lengths and the speed read back from the file to `own-tap-check.json` and deletes the song.
struct OwnSongLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String
    @State private var song: SongEntry?
    @State private var tapper: ChangeTapper?

    var body: some View {
        let bits = page.split(separator: "@").map(String.init), name = bits.first ?? ""
        Group {
            switch name {
            case "empty", "making", "half", "long", "change", "typing":
                ChordMakerView(maker: Self.maker(app, name), openAt: bits.count > 1 ? bits[1] : nil)
            case "tap":
                if let tapper { TapChangesView(tapper: tapper) {} } else { Color.paper }
            default:
                if let song {
                    NavigationStack {
                        if name == "play" {
                            PracticeView(app: app, song: song, justPlay: true)
                        } else if name == "heart" {
                            PracticeView(app: app, song: song, byHeart: true)
                        } else if name == "run" {
                            PracticeView(app: app, song: song, step: song.steps.first { $0.kind == .phrase && $0.mode == .wait && $0.hand == .both })
                        } else {
                            SongDetailView(song: song)
                        }
                    }
                } else {
                    Text("There is no song made from chords here.")
                }
            }
        }
        .onAppear {
            if ["song", "play", "heart", "run"].contains(name), let id = app.finishChordSong("example", sheet: .example, way: .broken) {
                song = app.song(id)
            } else if name == "check" {
                song = app.songs.first { $0.origin == .chords }
                writeCheck()
            } else if name == "tap", tapper == nil {
                openTapping(bits.count > 1 ? bits[1] : "beat")
            } else if name == "tapcheck" {
                writeTapCheck()
            }
        }
    }

    private static func maker(_ app: AppModel, _ name: String) -> ChordMaker {
        let maker = ChordMaker(app: app, id: "picture-\(name)")
        guard name != "empty" else { return maker }
        if name == "long" {
            maker.paste(longPage)
            maker.change { $0.name = "A longer example" }
            return maker
        }
        maker.fillExample()
        switch name {
        case "half":
            maker.change { $0.parts[0].boxes += [ChordSheet.Box("Emx7"), ChordSheet.Box("Cadd9")] }
            maker.paste("Capo 2\nWords that are left out\nG  D/F#  Em  C\nMore words that are left out")
        case "change": maker.select(ChordMaker.Selection(part: maker.sheet.parts[0].id, box: 1))
        case "typing":
            maker.fill(maker.sheet.parts[0].id, typing: false)
            maker.typed = "Am7 D7sus4"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { maker.fill(maker.sheet.parts[0].id, typing: true) }
        default: break
        }
        return maker
    }

    // MARK: Tap the changes

    /// Beats each chord of the example is given here: not what its boxes say, so that the page has something to change.
    private static let verse = [4, 4, 4, 4, 2, 2, 8, 4], chorus = [4, 4, 4, 4, 4, 4, 2, 2, 8]

    /// Notes from the piano, as Core MIDI hands them over, with the times they would have been played at. The hand is a
    /// little early and late, 25 ms at most.
    private func openTapping(_ stage: String) {
        let maker = ChordMaker(app: app, id: "tapped")
        maker.fillExample()
        // A part after the ones that come back, so that there is one to rest for.
        if stage == "again" { maker.change { $0.addPart(named: "Bridge", boxes: ["Em", "Am7", "D"].map { ChordSheet.Box($0) }) } }
        guard let tapper = ChangeTapper(app: app, maker: maker) else { return }
        self.tapper = tapper
        let beat = 0.6, begun = Double(Clock.nowUs) / 1_000_000 - 120
        var places = (0..<(stage == "beat" ? 5 : 8)).map(Double.init)
        var at = 16.0
        if stage != "beat" { places.append(at) }
        // One change half way between two beats, for the mark "Check".
        let verse = Self.verse.enumerated().map { stage == "result" ? Double($1) + ($0 == 2 ? 0.5 : $0 == 3 ? -0.5 : 0) : Double($1) }
        let all = verse + Self.chorus.map(Double.init)
        let count = stage == "beat" ? 0 : stage == "changes" ? 3 : all.count
        for n in all.prefix(count) { at += n; places.append(at) }
        let off = [0.0, 0.02, -0.015, 0.025, -0.02, 0.01, -0.025]
        let times = places.enumerated().map { begun + $1 * beat + off[$0 % off.count] }
        // Once the page is there and listens to the piano.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard let key = MIDIDecoder.decode(status: 0x90, data1: 60, data2: 70) else { return }
            for time in times { app.midi.deliver(key, timeUs: Int64(time * 1_000_000)) }
            guard stage == "run" else { return }
            let before = maker.sheet
            tapper.use()
            maker.undo()
            guard maker.sheet == before else { return }
            tapper.use()
            _ = maker.save()
            app.saveNow()
        }
    }

    private func writeTapCheck() {
        let sheet = app.progress.chordSongs["tapped"]?.sheet
        let found: [String: Any] = ["lengths": sheet?.parts.map { part in part.boxes.map { "\($0.length)" }.joined(separator: " ") } ?? [],
                                    "bars": sheet?.barCount ?? 0, "speed": sheet?.speed ?? 0]
        app.deleteChordSong("tapped")
        app.saveNow()
        guard let data = try? JSONSerialization.data(withJSONObject: found),
              let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        try? data.write(to: folder.appendingPathComponent("own-tap-check.json"))
    }

    /// Five parts and 68 bars: on a page with two columns, the parts are longer than the music and the ways beside them.
    private static let longPage = """
        [Intro]
        Em  Am  Em  Bm
        [Verse]
        Em  Am  D  G
        C  Am  B7  B7
        [Pre-chorus]
        C  D  Em  Em
        [Chorus]
        G  Bm  C  D
        G  Bm  Am7  D/F#
        [Verse]
        [Pre-chorus]
        [Chorus]
        [Bridge]
        C  Cm  G  E7
        Am7  Bm7  Cadd9  D
        [Chorus]
        [Chorus]
        """

    /// Saved again from what was read back, so the file the build looks at has been through one more launch.
    private func writeCheck() {
        app.saveNow()
        let ticks = song.map { app.songProgress($0.id).completedSteps.sorted() } ?? []
        let found: [String: Any] = ["song": song?.title ?? "", "steps": song?.steps.count ?? 0, "ticks": ticks, "chordSongs": app.progress.chordSongs.count]
        guard let data = try? JSONSerialization.data(withJSONObject: found),
              let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        try? data.write(to: folder.appendingPathComponent("own-song-check.json"))
    }
}
