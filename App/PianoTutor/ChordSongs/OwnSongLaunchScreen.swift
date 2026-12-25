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
struct OwnSongLaunchScreen: View {
    @EnvironmentObject private var app: AppModel
    let page: String
    @State private var song: SongEntry?

    var body: some View {
        let bits = page.split(separator: "@").map(String.init), name = bits.first ?? ""
        Group {
            switch name {
            case "empty", "making", "half", "long", "change", "typing":
                ChordMakerView(maker: Self.maker(app, name), openAt: bits.count > 1 ? bits[1] : nil)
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
