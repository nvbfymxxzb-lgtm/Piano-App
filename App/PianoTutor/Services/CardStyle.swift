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
