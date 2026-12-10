import SwiftUI
import PianoCore

/// The parts as blocks with the count beside them. The first layout that fits is used: all the blocks on one line with
/// the count after them (short pieces); the blocks wrapping with the count stacked beside them, a line of the count level
/// with each line of blocks (long pieces); the count under the blocks (one-third width).
struct PartsOverview: View {
    let outline: PieceOutline
    let color: Color

    var body: some View {
        let blocks = PartBlocks(parts: outline.parts, color: color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Parts in order: \(outline.form)")
        let repeats = outline.parts.count - outline.newParts
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 20) {
                blocks.fixedSize(horizontal: true, vertical: false)
                PartCount(new: outline.newParts, repeats: repeats, color: color, stacked: false)
            }
            HStack(alignment: .top, spacing: 20) {
                // Its ideal width, which ViewThatFits compares, is room for about eight blocks, not all on one line;
                // laid out, it is as wide as its longest line, so the count sits just after the blocks.
                blocks.frame(minWidth: 0, idealWidth: 300, alignment: .leading)
                PartCount(new: outline.newParts, repeats: repeats, color: color, stacked: true)
            }
            VStack(alignment: .leading, spacing: 10) {
                blocks
                PartCount(new: outline.newParts, repeats: repeats, color: color, stacked: false)
            }
        }
    }
}

/// "How this piece is built" as blocks (UX plan 6.4): one small block per part, in playing order, with its letter inside.
/// New music is filled in the song's colour with a white letter; a part that repeats or nearly repeats an earlier one is
/// grey with a dark letter, so the two differ in lightness as well as colour. Long pieces wrap onto more lines
/// (The Entertainer has 38 parts). Plain shapes, laid out once when the outline arrives; never on screen during a run.
struct PartBlocks: View {
    let parts: [PieceOutline.Part]
    let color: Color

    var body: some View {
        BlockRows(spacing: 5, lineSpacing: 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                PartBlock(letter: part.letter, isNew: part.kind == .new, color: color)
            }
        }
    }
}

/// One part's block: its letter in a small rounded square. Also used in the "Part by part" rows, so they match the row above.
struct PartBlock: View {
    let letter: String
    let isNew: Bool
    let color: Color
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = 30

    static let repeatFill = Color(.systemGray4)

    var body: some View {
        Text(letter)
            .font(.subheadline.weight(isNew ? .bold : .semibold))
            .foregroundStyle(isNew ? Color.white : Color.primary.opacity(0.72))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: side, minHeight: side)
            .background(isNew ? color : Self.repeatFill, in: RoundedRectangle(cornerRadius: side * 0.24, style: .continuous))
    }
}

/// The count beside the blocks, which is also their key: "13 new" by a swatch in the song's colour, "25 repeat" by a grey one.
/// Read by VoiceOver as one line ("13 new, 25 repeat").
struct PartCount: View {
    let new: Int
    let repeats: Int
    let color: Color
    /// Stacked beside the blocks (each line as tall as a block, so they line up), or in one line under them.
    let stacked: Bool
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = 30

    var text: String { repeats > 0 ? "\(new) new, \(repeats) repeat" : "\(new) new" }

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 6) { entries }
            } else {
                HStack(spacing: 16) { entries }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    @ViewBuilder private var entries: some View {
        entry(fill: color, words: "\(new) new")
        if repeats > 0 { entry(fill: PartBlock.repeatFill, words: "\(repeats) repeat") }
    }

    private func entry(fill: Color, words: String) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: side * 0.12, style: .continuous).fill(fill)
                .frame(width: side * 0.5, height: side * 0.5)
            Text(words).font(.subheadline.weight(.medium)).monospacedDigit().fixedSize()
        }
        .frame(minHeight: side)
    }
}

/// Lays its children out left to right and starts a new line when the next would not fit; the lines then share the
/// children out evenly, so a long piece does not end on a short last line. Not lazy: a few dozen small views in a list
/// row (a lazy grid in a list row made UIKit loop on the Progress page, UX plan 5.6). With no width proposed (a view's
/// ideal size) everything is on one line.
struct BlockRows: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews.map { $0.sizeThatFits(.unspecified) }, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews.map { $0.sizeThatFits(.unspecified) }, width: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(frame.size))
        }
    }

    /// As many to a line as fit; then, keeping that number of lines, the same number on each (the last may have fewer).
    private func arrange(_ sizes: [CGSize], width: CGFloat?) -> (frames: [CGRect], size: CGSize) {
        let limit = width ?? .infinity
        let greedy = flow(sizes, limit: limit, perLine: .max)
        guard greedy.lines > 1 else { return (greedy.frames, greedy.size) }
        let even = flow(sizes, limit: limit, perLine: (sizes.count + greedy.lines - 1) / greedy.lines)
        return even.lines == greedy.lines ? (even.frames, even.size) : (greedy.frames, greedy.size)
    }

    private func flow(_ sizes: [CGSize], limit: CGFloat, perLine: Int) -> (frames: [CGRect], size: CGSize, lines: Int) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        var onLine = 0, lines = sizes.isEmpty ? 0 : 1
        for size in sizes {
            if onLine > 0, onLine >= perLine || x + size.width > limit {
                y += lineHeight + lineSpacing
                x = 0; lineHeight = 0; onLine = 0; lines += 1
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            widest = max(widest, x + size.width)
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            onLine += 1
        }
        return (frames, CGSize(width: widest, height: y + lineHeight), lines)
    }
}
