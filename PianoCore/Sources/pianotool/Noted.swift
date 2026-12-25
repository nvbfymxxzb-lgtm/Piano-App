import Foundation
import MusicModel
import PracticeEngine
import Curriculum

/// `pianotool noted <file>`: reads the text the app's "Things you noted" list copies or sends. For each note: the place,
/// what the screen showed, and what today's app shows at the same moments, "same" or "changed", with what the caption
/// checker finds. A saved progress backup can be read too.
enum Noted {
    static func run(_ url: URL, pack: ContentPack) throws -> Bool {
        let data = try Data(contentsOf: url)
        var read = NotedText.read(String(decoding: data, as: UTF8.self))
        if read.spots.isEmpty, let backup = try? ProgressStore.readBackup(data) {
            read.spots = backup.progress.notedSpots.enumerated().map { ($0.offset + 1, $0.element.spot) }
        }
        for n in read.damaged { print("NOTE \(n) arrived damaged and could not be read.\n") }
        for (n, spot) in read.spots { show(spot, n, pack) }
        print("\(read.spots.count) note\(read.spots.count == 1 ? "" : "s") read, \(read.damaged.count) damaged.")
        return !read.spots.isEmpty && read.damaged.isEmpty
    }

    static func show(_ spot: NotedSpot, _ n: Int, _ pack: ContentPack) {
        print("\(n). \(spot.heading)  [\(spot.date.formatted(.iso8601)), app \(spot.app)]")
        if !spot.said.isEmpty { print("   You said: \(spot.said)") }
        guard let p = spot.place else { print(""); return }
        print("   \(p.songId), \(p.barsText), \(p.hand), \(p.modeText)" + (p.openedText.map { ", \($0)" } ?? "") + (p.easierId.map { ", \($0)" } ?? ""))
        if let s = spot.screen {
            print("   Screen \(s.width) x \(s.height), text \(s.textSize), music \(s.musicSize), hints \(s.hints), help \(s.help), hands \(s.hands), "
                + "\(s.handSize) hand, lines \(s.handHints), chord names \(s.chordNames ? "on" : "off"), note names \(s.noteNames ? "on" : "off")")
        }
        if !spot.message.isEmpty { print("   Message: \(spot.message)") }
        if !spot.keys.isEmpty {
            print("   Keys pressed: " + spot.keys.map { "\(MIDINote.name($0.midi)) \(seconds($0.agoMs))" }.joined(separator: ", "))
        }
        let check = NotedCheck(spot, songs: pack.songs)
        if check == nil { print("   This piece is not one the tool can make (an imported song, one from chords, or a lesson's): no comparison with today's app.") }
        if check?.songChanged == true { print("   THE SONG'S NOTES HAVE CHANGED since this was noted: the comparison may be of other notes.") }
        for m in spot.moments {
            let kind = m.kind == .beforeStart ? "before Start" : m.kind == .listening ? "listening" : "playing"
            print("   bar \(m.bar), \(m.inBar) into it, \(seconds(m.agoMs)) before the tap, \(kind)\(m.hidden ? ", HIDDEN by heart" : "")\(m.wentBackToUs != nil ? ", after going back" : "")")
            print("      due:  \(m.dueText)")
            for l in m.lines { print("      line: \(l.text.isEmpty ? "(empty)" : l.text)") }
            for d in m.drawn { print("      drawn \(d.hand): \(tips(d))") }
            guard let check else { continue }
            guard let now = check.now(m) else { print("      today: no notes come due at this moment any more"); continue }
            // With the hand guide off, or a bar hidden, the screen had no lines or hands to compare.
            var changed: [String] = []
            if now.notes != m.notes { var t = m; t.notes = now.notes; changed.append("due \(t.dueText)") }
            if !m.lines.isEmpty, now.lines != m.lines { changed += now.lines.map { "line \($0.text)" } }
            if !m.drawn.isEmpty, now.drawn != m.drawn { changed += now.drawn.map { "drawn \($0.hand): \(tips($0))" } }
            print("      today: " + (changed.isEmpty ? "same" : "changed"))
            for c in changed { print("         \(c)") }
            if !m.lines.isEmpty {
                print("      checker, today's lines: \(words(now.faults))" + (now.lines == m.lines ? "" : "; the noted lines: \(words(now.faultsThen))"))
            }
        }
        print("")
    }

    private static func words(_ faults: [CaptionCheck.Fault]) -> String { faults.isEmpty ? "no fault" : faults.map(\.rawValue).joined(separator: "; ") }
    private static func seconds(_ ms: Int) -> String { String(format: "%.1f s", Double(ms) / 1000) }
    private static func tips(_ d: NotedSpot.Drawn) -> String {
        d.tips.map { $0.map { tip in MIDINote.name((21...108).min { abs(HandShape.centre(of: $0) - tip) < abs(HandShape.centre(of: $1) - tip) }!) }.joined(separator: " ") } ?? "no picture"
    }
}
