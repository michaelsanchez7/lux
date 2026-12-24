import SwiftUI

/// Everything from one device, the way iOS stacks notifications: the latest on
/// top, with the edges of the ones before it showing underneath. Tap it and they
/// come out from behind, one under the other.
struct AlertPile: View {
    var pile: AlertGroup
    var isOpen: Bool
    var isNew: (Alert) -> Bool
    /// Opens it out, or puts it back.
    var onToggle: () -> Void
    var onOpen: (Alert) -> Void

    private var isStacked: Bool { pile.alerts.count > 1 && !isOpen }

    var body: some View {
        PileLayout(isOpen: isOpen && pile.alerts.count > 1) {
            title
            ForEach(Array(pile.alerts.enumerated()), id: \.element.id) { index, alert in
                let depth = CGFloat(min(index, 2))
                AlertCard(alert: alert, isNew: isNew(alert), others: isStacked && index == 0 ? pile.alerts.count - 1 : 0,
                          isListed: isOpen && pile.alerts.count > 1) { isStacked ? onToggle() : onOpen(alert) }
                    // Nothing's written on the edges.
                    .environment(\.isBlank, isStacked && index > 0)
                    .background {
                        // A thin dark line round each, so the edges stay apart.
                        RoundedRectangle(cornerRadius: Radius.card + 2).fill(Color.background).padding(-2).opacity(isStacked ? 1 : 0)
                    }
                    .scaleEffect(isStacked ? 1 - 0.06 * depth : 1, anchor: .bottom)
                    .opacity(isStacked && index > 2 ? 0 : 1)
                    .zIndex(-Double(index))
                    .transition(.arrive)
            }
        }
    }

    private var title: some View {
        HStack {
            Text(pile.name).font(.heading).foregroundStyle(Color.text).lineLimit(1)
            Spacer(minLength: Space.s)
            Button(action: onToggle) {
                Text("Show less")
                    .font(.note)
                    .foregroundStyle(Color.text)
                    .padding(.horizontal, Space.m)
                    .frame(height: 36)
                    .background(Color.cardRaised, in: .capsule)
                    .padding(.vertical, 4)
                    .contentShape(.rect)
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.horizontal, Space.margin - Space.m)
        .blur(radius: isOpen ? 0 : 8)
        .opacity(isOpen ? 1 : 0)
        .allowsHitTesting(isOpen)
    }
}

/// The title and the cards, one under the other when it's open. When it isn't,
/// they're behind the first card, two of them low enough to show their edges.
private struct PileLayout: Layout {
    var isOpen: Bool

    /// How much of an edge shows.
    private static let edge: CGFloat = 11
    private static let gap = Space.s

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: places(in: proposal.width ?? 0, of: subviews).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let tops = places(in: bounds.width, of: subviews).tops
        for (view, top) in zip(subviews, tops) {
            view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + top), proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }

    private func places(in width: CGFloat, of subviews: Subviews) -> (tops: [CGFloat], height: CGFloat) {
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        guard heights.count > 1 else { return (heights.map { _ in 0 }, 0) }
        guard isOpen else {
            let edges = heights.indices.map { Self.edge * CGFloat(min(max($0 - 1, 0), 2)) }
            return (edges, heights[1] + (edges.last ?? 0))
        }
        // More room over and under it, so it's clear what belongs to it.
        var tops: [CGFloat] = [Space.m], top = Space.m + heights[0] + Self.gap
        for height in heights.dropFirst() {
            tops.append(top)
            top += height + Self.gap
        }
        return (tops, top - Self.gap + Space.m)
    }
}

/// One thing that happened. Its circle is red while it's still going on.
private struct AlertCard: View {
    var alert: Alert
    var isNew: Bool
    /// How many are behind it.
    var others: Int
    /// Under its device's name, so it can say more about what happened instead.
    var isListed: Bool
    var onTap: () -> Void

    @Environment(House.self) private var house
    @Environment(\.isBlank) private var isBlank

    var body: some View {
        let isToday = Calendar.current.isDate(alert.event.date, inSameDayAs: house.now)

        Button(action: onTap) {
            HStack(spacing: 14) {
                RoundIcon(symbol: alert.device.glyph, color: alert.isUrgent ? .high : .lux, isOn: true, size: 48)
                    .newsDot(isNew, size: 10, gap: 3, inset: CGSize(width: 1, height: 1))
                VStack(spacing: Space.line) {
                    HStack(spacing: Space.s) {
                        Text(alert.event.title).font(.item).foregroundStyle(Color.text)
                        Spacer(minLength: 0)
                        Text(!isToday ? "Yesterday" : alert.event.minutesAgo(at: house.now) == 0 ? "Now" : alert.event.time).fixedSize()
                    }
                    HStack(spacing: Space.s) {
                        ZStack(alignment: .leading) {
                            Text(alert.name).blur(radius: isListed ? 8 : 0).opacity(isListed ? 0 : 1)
                            Text(alert.event.detail).blur(radius: isListed ? 0 : 8).opacity(isListed ? 1 : 0)
                        }
                        Spacer(minLength: 0)
                        ZStack(alignment: .trailing) {
                            Text("\(max(others, 1)) more").opacity(others > 0 ? 1 : 0)
                            if !isToday { Text(alert.event.time).opacity(others > 0 ? 0 : 1) }
                        }
                        .fixedSize()
                    }
                }
                .font(.note)
                .monospacedDigit()
                .foregroundStyle(Color.textQuiet)
                .lineLimit(1)
            }
            .opacity(isBlank ? 0 : 1)
            .padding(14)
            // The words end as far in as on any card.
            .padding(.trailing, 6)
            .background(Color.card, in: .rect(cornerRadius: Radius.card))
            .contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(PressableStyle())
    }
}

private extension EnvironmentValues {
    /// A card that only shows its edge.
    @Entry var isBlank = false
}
