import SwiftUI

/// Where the rows of a full screen are, when they aren't all as tall, and where
/// swiping stops: with one of them whole, right under the title.
struct RowStops: ScrollTargetBehavior {
    /// Over the first row, clear of the fade.
    static let head = Space.s
    let heights: [CGFloat]
    /// How far it's scrolled with each row at the top.
    private(set) var tops: [CGFloat] = []
    /// Under the last row.
    private(set) var foot: CGFloat = Space.xl
    private var stops: [CGFloat] = [0]
    /// From the top of the list to its end, and what can be seen of it.
    private var length: CGFloat = 0
    private var space: CGFloat

    init(heights: [CGFloat], space: CGFloat) {
        (self.heights, self.space) = (heights, space)
        var total: CGFloat = 0
        for height in heights {
            tops.append(total)
            total += height
        }
        // At the end a whole row is at the top as well, with a little more or
        // less room under the last. Only if that would leave a hole does the
        // list end where it ends.
        if let first = tops.first(where: { Self.head + total - $0 + Space.m <= space }) {
            let room = space - Self.head - (total - first)
            if first == 0 || room <= space / 3 { foot = room }
        }
        length = Self.head + total + foot
        let end = max(length - space, 0)
        stops = tops.filter { $0 < end - 44 } + [end]
    }

    /// The end, or a row at the top.
    func offset(of row: Int?) -> CGFloat {
        guard let row, tops.indices.contains(row) else { return stops[stops.count - 1] }
        return stops[nearest(to: tops[row])]
    }

    /// For `defaultScrollAnchor`, to start there.
    func anchor(at offset: CGFloat) -> UnitPoint { UnitPoint(x: 0.5, y: offset / max(length - space, 1)) }

    private func nearest(to offset: CGFloat) -> Int {
        stops.indices.min { abs(stops[$0] - offset) < abs(stops[$1] - offset) } ?? 0
    }

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        var stop = nearest(to: target.rect.minY)
        // Rows can be tall, so a flick always gets to the next one.
        let from = nearest(to: context.originalTarget.rect.minY)
        if stop == from, abs(context.velocity.dy) > 0.25 { stop += context.velocity.dy > 0 ? 1 : -1 }
        target.rect.origin.y = stops[min(max(stop, 0), stops.count - 1)]
    }
}
