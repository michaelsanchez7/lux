import SwiftUI

/// Words in the middle of the screen, each one coming up as it's said. The ones
/// already there move over to make room.
struct SpokenWords: View {
    var text: String
    /// Nothing more is coming, so the lines can be evened out.
    var isWhole = true

    var body: some View {
        CenteredWords(isEven: isWhole) {
            ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { _, word in
                Text(String(word))
                    .fixedSize()
                    .contentTransition(.opacity)
                    .transition(.blurReplace)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

private struct CenteredWords: Layout {
    var isEven: Bool
    /// Between two words.
    private static let gap: CGFloat = 5.5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: CGFloat(lines(sizes, width).count) * (sizes.first?.height ?? 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        for line in lines(sizes, bounds.width) {
            var x = bounds.midX - length(sizes[line]) / 2
            for index in line {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += sizes[index].width + Self.gap
            }
            y += sizes.first?.height ?? 0
        }
    }

    private func length(_ sizes: ArraySlice<CGSize>) -> CGFloat {
        sizes.reduce(0) { $0 + $1.width } + Self.gap * CGFloat(max(sizes.count - 1, 0))
    }

    private func lines(_ sizes: [CGSize], _ width: CGFloat) -> [Range<Int>] {
        let lines = filled(sizes, width)
        guard isEven, lines.count > 1 else { return lines }
        return filled(sizes, narrowest(width) { filled(sizes, $0).count <= lines.count })
    }

    private func filled(_ sizes: [CGSize], _ width: CGFloat) -> [Range<Int>] {
        var lines: [Range<Int>] = [], start = 0
        for index in sizes.indices where index > start && length(sizes[start...index]) > width {
            lines.append(start..<index)
            start = index
        }
        if start < sizes.count { lines.append(start..<sizes.count) }
        return lines
    }
}

/// Text whose lines come out about as long as each other, so there's never one
/// word left on the last.
struct EvenLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: height(of: text, at: width))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let full = height(of: text, at: bounds.width)
        let width = narrowest(bounds.width) { height(of: text, at: $0) <= full }
        text.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: .init(width: width, height: full))
    }

    private func height(of text: LayoutSubview, at width: CGFloat) -> CGFloat {
        text.sizeThatFits(.init(width: width, height: nil)).height
    }
}

/// Something drawn smaller, that takes up less height too.
struct Shrunk: Layout {
    var scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: size.width, height: size.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: proposal)
    }
}

/// The least width, from half of this one up, where it still fits.
private func narrowest(_ width: CGFloat, fits: (CGFloat) -> Bool) -> CGFloat {
    var (low, high) = (width / 2, width)
    while high - low > 2 {
        let middle = (low + high) / 2
        if fits(middle) { high = middle } else { low = middle }
    }
    return high
}
