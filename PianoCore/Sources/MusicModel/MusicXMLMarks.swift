import Foundation

/// Adds finger numbers and chord names to a MusicXML file as it is, for pieces drawn from their own converted file
/// (which keeps slurs, dynamics and layout that `MusicXMLWriter` does not write). Notes are found by their `<note>`
/// element's place in the file, counted from 0 (`ImportResult.noteElementIndex`).
public enum MusicXMLMarks {
    /// `fingers`: element number → finger, added only to notes that have no `<fingering>` yet.
    /// `harmonies`: element number → chord name, written just before that `<note>` element, so it sits at that note's
    /// time. Give the first note of a chord (not one marked `<chord/>`), or the name lands after it.
    public static func add(to xml: String, fingers: [Int: Int], harmonies: [Int: HarmonyLabel] = [:]) -> String {
        guard !fingers.isEmpty || !harmonies.isEmpty else { return xml }
        let text = Array(xml.utf8)
        var out: [UInt8] = []
        out.reserveCapacity(text.count + fingers.count * 64 + harmonies.count * 160)
        let open = Array("<note".utf8), close = Array("</note>".utf8)
        var i = 0, element = -1
        while i < text.count {
            // A <note> start tag: "<note>" or "<note " (not <notations>, <notehead>, <note-size>).
            if text[i] == UInt8(ascii: "<"), matches(text, i, open), i + 5 < text.count,
               text[i + 5] == UInt8(ascii: ">") || text[i + 5] == UInt8(ascii: " ") || text[i + 5] == UInt8(ascii: "\n") || text[i + 5] == UInt8(ascii: "\t") {
                element += 1
                if let h = harmonies[element] { out += Array(MusicXMLWriter.harmonyElement(h).utf8) }
                guard let f = fingers[element], let end = find(text, close, from: i) else { out.append(text[i]); i += 1; continue }
                let body = Array(text[i..<end])
                out += marked(body, finger: f)
                out += close
                i = end + close.count
                continue
            }
            out.append(text[i]); i += 1
        }
        return String(decoding: out, as: UTF8.self)
    }

    /// The note's contents with a finger number added: inside its `<notations>` if it has one, else in a new one
    /// placed before any `<lyric>` or `<play>` (the order MusicXML asks for), else at the end.
    static func marked(_ body: [UInt8], finger: Int) -> [UInt8] {
        if find(body, Array("<fingering".utf8), from: 0) != nil { return body }
        let technical = Array("<technical><fingering>\(finger)</fingering></technical>".utf8)
        if let end = find(body, Array("</notations>".utf8), from: 0) {
            return Array(body[..<end]) + technical + Array(body[end...])
        }
        let wrapped = Array("<notations>".utf8) + technical + Array("</notations>".utf8)
        let before = [find(body, Array("<lyric".utf8), from: 0), find(body, Array("<play".utf8), from: 0)].compactMap { $0 }.min()
        if let at = before { return Array(body[..<at]) + wrapped + Array(body[at...]) }
        return body + wrapped
    }

    static func matches(_ text: [UInt8], _ at: Int, _ word: [UInt8]) -> Bool {
        guard at + word.count <= text.count else { return false }
        for k in 0..<word.count where text[at + k] != word[k] { return false }
        return true
    }

    static func find(_ text: [UInt8], _ word: [UInt8], from: Int) -> Int? {
        guard let first = word.first, word.count <= text.count else { return nil }
        var i = from
        while i + word.count <= text.count {
            if text[i] == first && matches(text, i, word) { return i }
            i += 1
        }
        return nil
    }
}
