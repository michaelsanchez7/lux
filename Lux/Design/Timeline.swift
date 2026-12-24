import SwiftUI

// What a device's activity and a room's scenes have in common: circles on one
// line, on their cards and on the full screen.

enum Timeline {
    /// The part of the line that's still to come, and the circles on it.
    static let dark = Color(hex: 0x2A2C33)
    /// As thick as the bar under a room's name.
    static let lineWidth: CGFloat = OnBar.height
    /// How the line on a card is drawn as it comes in.
    static let draw = Animation.easeInOut(duration: 1.0).delay(0.3)
}

/// Something that happened. A tick, a bell for what it noticed or a warning for
/// what's wrong, with a hair of an outline. The logo's orb is for what Lux did
/// itself.
struct EventMark: View {
    var kind: Device.Event.Kind
    var fit: CGFloat

    var body: some View {
        switch kind {
        case .normal: RoundMark(symbol: "checkmark", outline: .good, fit: fit)
        case .notice: RoundMark(symbol: "bell.fill", outline: .good, fit: fit)
        case .alert: RoundMark(symbol: "exclamationmark", ink: .white, fill: .high, outline: .high, fit: fit)
        case .lux:
            Circle()
                .fill(.radialGradient(colors: [Color(hex: 0x8DB6F7), .white], center: UnitPoint(x: 0.55, y: 0.62), startRadius: 0, endRadius: 16 * fit))
                .frame(width: 32 * fit + 1, height: 32 * fit + 1)
                .shadow(color: .glow.opacity(0.7), radius: 5)
        }
    }
}

struct RoundMark: View {
    var symbol: String
    var ink = Color.background
    var fill = Color.white
    var outline: Color
    var fit: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13 * fit, weight: .bold))
            .foregroundStyle(ink)
            .frame(width: 32 * fit, height: 32 * fit)
            .background(fill, in: .circle)
            .padding(1.5)
            .background(outline, in: .circle)
    }
}

/// The light of the big circle on the line, and a little way up it.
struct MarkGlow: View {
    var color: RoomColor
    var size: CGFloat
    var hasLine = true

    var body: some View {
        let mid = Color(hex: color.mid)
        ZStack(alignment: .top) {
            LinearGradient(colors: [mid.opacity(0), mid], startPoint: .top, endPoint: .bottom)
                .frame(width: Timeline.lineWidth + 4, height: 34)
                .blur(radius: 5)
                .offset(y: -30)
                .opacity(hasLine ? 1 : 0)
            Circle().fill(mid)
                .padding(1)
                .shadow(color: mid.opacity(0.8), radius: 12)
                .frame(width: size, height: size)
        }
    }
}

/// The end of the line, taking on the shade of the big circle on its way in, so
/// the two are one piece.
struct LineShade: View {
    var color: RoomColor
    var size: CGFloat

    var body: some View {
        LinearGradient(stops: [.init(color: color.top.opacity(0), location: 0), .init(color: color.top, location: 0.4)], startPoint: .top, endPoint: .bottom)
            .frame(width: Timeline.lineWidth, height: size / 1.2)
    }
}

/// One row's part of the line on a full screen, where rows aren't all as tall.
/// They go in one stack behind the rows, see `runsDown`.
struct RowLine: View {
    var above: Color
    var below: Color
    /// What it has become by the next row.
    var next: Color
    var isFirst: Bool
    var isLast: Bool
    /// From the top of the row to the middle of its circle.
    var middle: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [isFirst ? above.opacity(0) : above, above], startPoint: .top, endPoint: .bottom)
                .frame(height: middle)
            LinearGradient(colors: [below, isLast ? next.opacity(0) : next], startPoint: .top, endPoint: .bottom)
        }
        .frame(width: Timeline.lineWidth)
    }
}

extension View {
    /// How the line on a full screen comes in: in one piece, down the screen,
    /// along with the rows. Each row comes out of a blur of its own, so a line
    /// drawn in pieces on them would come apart where they meet.
    /// `top` and `space` are the part of it that's on the screen.
    func runsDown(_ isShown: Bool, from top: CGFloat, over space: CGFloat) -> some View {
        modifier(RunDown(amount: isShown ? 1 : 0, top: top, space: space))
            .animation(.easeInOut(duration: 0.8).delay(0.12), value: isShown)
    }
}

private struct RunDown: ViewModifier, Animatable {
    var amount: CGFloat
    var top: CGFloat
    var space: CGFloat

    /// How long its fading end is.
    private static let soft: CGFloat = 160

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        let end = top + (space + Self.soft) * amount - Self.soft
        content.mask(alignment: .top) {
            if amount >= 1 {
                Color.black
            } else {
                Color.clear
                    .overlay(alignment: .top) { Color.black.frame(height: max(end, 0)) }
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Self.soft).offset(y: end)
                    }
            }
        }
    }
}

extension [Device.Event] {
    /// Green, then red from the moment something went wrong. The last one goes
    /// by how it's doing now, so it can turn green again.
    func color(of index: Int, isHigh: Bool) -> RoomColor {
        if index == count - 1 { return isHigh ? .high : .good }
        guard let alert = firstIndex(where: { $0.kind == .alert }) else { return .good }
        return index >= alert ? .high : .good
    }
}
