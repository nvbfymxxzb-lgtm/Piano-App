import SwiftUI

/// The card look of the Theory page, "Where to start" and the practice plan (docs/UX-PLAN.md 7.5): white boxes on the
/// grouped grey page, like the Progress tiles and the list's own boxes. Plain shapes; none of these screens is on
/// screen during a run.
enum CardStyle {
    static let corner: CGFloat = Corner.card
    static let padding: CGFloat = 16
    static let spacing: CGFloat = 16
    /// The page behind the cards: the warm paper (UX plan 8.2).
    static let page = Color.paper
}

extension Color {
    /// The grey for secondary text on every screen (UX plan 7.3): darker than the system's secondary grey, which is about
    /// 3.5:1 on white, below the 4.5:1 that small text needs. This one is about 7:1 on white and 6.4:1 on the grouped
    /// grey page. Dark mode is not offered (the owner's choice), so one fixed colour serves.
    static let readableSecondary = Color(red: 0.33, green: 0.33, blue: 0.36)
}

extension View {
    /// A white card with rounded corners and a faint edge.
    func pageCard(padding: CGFloat = CardStyle.padding) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

extension View {
    /// A white card that takes the height its row gives it, so the cards of a `BalancedCards` row line up, their
    /// buttons at the bottom (UX plan 8.3).
    func rowCard() -> some View {
        self
            .padding(CardStyle.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

/// Cards side by side at one width and one height where each gets at least `minWidth`, in as few rows as fit and the
/// rows as even as they can be (four cards make two rows of two, not three and one; a last odd card takes its row's
/// width). Decided from the width offered, so a squeezed row is never taken as fitting (UX plan 7.6's lesson).
struct BalancedCards: Layout {
    var minWidth: CGFloat
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // A row that asks how wide the cards could get offers an endless width: the answer is as wide as it likes, and the
        // cards are arranged at an ordinary width to give it a height (an endless one cannot be shared out, and crashed).
        let width = proposal.width ?? 1000
        return CGSize(width: width, height: arrange(subviews, width: width.isFinite ? width : 1000).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], height: CGFloat) {
        let count = subviews.count
        guard count > 0 else { return ([], 0) }
        let fit = max(1, min(count, Int((width + spacing) / (minWidth + spacing))))
        let rows = (count + fit - 1) / fit
        let perRow = (count + rows - 1) / rows
        var frames = Array(repeating: CGRect.zero, count: count)
        var y: CGFloat = 0
        var start = 0
        while start < count {
            let row = start..<min(count, start + perRow)
            let cardWidth = (width - spacing * CGFloat(row.count - 1)) / CGFloat(row.count)
            let height = row.map { subviews[$0].sizeThatFits(ProposedViewSize(width: cardWidth, height: nil)).height }.max() ?? 0
            for (k, i) in row.enumerated() {
                frames[i] = CGRect(x: CGFloat(k) * (cardWidth + spacing), y: y, width: cardWidth, height: height)
            }
            y += height + spacing
            start = row.upperBound
        }
        return (frames, y - spacing)
    }
}

/// A screen's one "Draft" tag (UX plan 8.7): what the app worked out and nobody has checked yet, said once, in its ⓘ,
/// instead of a caution on every card. The honesty is unchanged (owner rule 5); only the repeats go.
struct DraftInfoTag: View {
    let info: SettingInfo
    @State private var shown = false

    var body: some View {
        Button { shown = true } label: {
            HStack(spacing: 4) {
                Text("Draft")
                Image(systemName: "info.circle").accessibilityHidden(true)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 26)
            .background(Color.paperDeep, in: Capsule())
            // A 44-point target without making the line taller.
            .contentShape(Capsule().inset(by: -9))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("Draft")
        .accessibilityHint("Says what is not yet checked.")
        .popover(isPresented: $shown) {
            InfoCard(info: info).presentationCompactAdaptation(.popover)
        }
    }
}

/// A card's title row: an optional picture, the title, and one line under it.
struct CardHeading<Picture: View>: View {
    let title: String
    let line: String?
    let picture: Picture

    init(_ title: String, line: String? = nil, @ViewBuilder picture: () -> Picture) {
        self.title = title
        self.line = line
        self.picture = picture()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            picture
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let line {
                    Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

extension CardHeading where Picture == EmptyView {
    init(_ title: String, line: String? = nil) {
        self.init(title, line: line) { EmptyView() }
    }
}

/// A small coloured square with a white picture, for cards without a track or song of their own.
struct CardSymbol: View {
    let systemName: String
    let color: Color
    var size: CGFloat = 44

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(width: size, height: size)
            .background(shape.fill(color))
            .accessibilityHidden(true)
    }
}

/// A thin progress bar: the filled part in the card's colour on a light grey track. Its numbers are said in words
/// next to it, so it is hidden from VoiceOver.
struct ThinProgressBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.tertiarySystemFill))
                Capsule().fill(color)
                    .frame(width: fraction > 0 ? max(6, proxy.size.width * min(1, fraction)) : 0)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// A note under a card, in the page's grey, lined up with the card's text.
struct CardFootnote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.readableSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CardStyle.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Rows inside a card, with a thin line between them.
struct CardRows<Item, ID: Hashable, Row: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    let row: (Item) -> Row

    init(_ items: [Item], id: KeyPath<Item, ID>, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.id = id
        self.row = row
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider() }
                row(item).id(item[keyPath: id])
            }
        }
    }
}

extension CardRows where Item: Identifiable, ID == Item.ID {
    init(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) {
        self.init(items, id: \.id, row: row)
    }
}
