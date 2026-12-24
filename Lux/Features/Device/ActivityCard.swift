import SwiftUI

/// What the device has been doing, on the same line as a room's scenes. It
/// comes down from the past into a big circle, the device as it is now. It's
/// green while all is well, and red from the moment something went wrong.
struct ActivityCard: View {
    /// Oldest first.
    var events: [Device.Event]
    /// What's in the big circle.
    var symbol: String
    var isOn: Bool
    var isHigh = false
    /// How tall the whole card is.
    var side: CGFloat
    /// How far the list goes on under the card. At the bottom of the screen the
    /// system stretches it down to the edge, and it can't be told not to.
    var reach: CGFloat = 0
    /// Fills the screen.
    var onExpand: (() -> Void)?

    @Environment(House.self) private var house
    @Environment(\.fit) private var fit
    @Environment(\.isRehearsal) private var isRehearsal
    /// How much of the line has been drawn.
    @State private var drawn: CGFloat = 0

    // A room's scenes use all of these too, so the two always match.
    static let inset: CGFloat = 20
    static let titleHeight: CGFloat = 28
    /// From the middle of the big circle down to the bottom of the card.
    static func foot(_ fit: CGFloat) -> CGFloat { 54 * fit }
    /// Whole at the bottom, and fading into the past at the top.
    static let fade = LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.4), location: 0.08), .init(color: .black, location: 0.16),
                                             .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom)
    /// How tall to be on a page with the bar at the bottom, given how far above
    /// the bar it starts: short enough that the big circle is never behind it.
    static func height(space: CGFloat, fit: CGFloat) -> CGFloat {
        // The page fades a little above the bar too.
        let below = foot(fit) - 24 * fit - Space.l
        return min(max(space + below, 224), 328)
    }

    private var rowHeight: CGFloat { 72 * fit }
    private var button: CGFloat { 48 * fit }

    /// The list, under the title.
    private var height: CGFloat { side - Space.m - Self.titleHeight }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Activity").font(.heading).foregroundStyle(Color.text)
                Spacer()
                clock
            }
            .frame(height: Self.titleHeight)
            .padding(.horizontal, Self.inset)
            .padding(.top, Space.m)
            list
        }
        .background(Color.card)
        .clipShape(.rect(cornerRadius: Radius.card))
        .expands(onExpand)
        .onAppear {
            withAnimation(isRehearsal ? nil : Timeline.draw) { drawn = 1 }
        }
    }

    private var clock: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let time = Calendar.current.dateComponents([.hour, .minute, .second], from: House.clock)
            HStack(spacing: 0) {
                Text("\((time.hour! + 11) % 12 + 1):\(time.minute!.formatted(.number.precision(.integerLength(2))))")
                    .foregroundStyle(Color.text)
                Text(":\(time.second!.formatted(.number.precision(.integerLength(2))))")
                    .foregroundStyle(Color.textQuiet.opacity(0.55))
            }
            .font(.heading)
            .monospacedDigit()
        }
    }

    /// Now is at the bottom, and it scrolls back into the past. It's built
    /// upside down and turned over, so it grows from the bottom by itself.
    private var list: some View {
        // From the edges of the list to the middles of the first and the latest.
        // With only a few, they start at the top instead.
        let height = height + reach, least = 58 * fit
        let foot = max(Self.foot(fit) + reach, height - least - CGFloat(events.count - 1) * rowHeight)
        // It scrolls by whole rows, so the first one stops in line as well.
        let past = max(0, least + CGFloat(events.count - 1) * rowHeight + foot - height)
        let length = height + (past / rowHeight - 0.01).rounded(.up) * rowHeight
        let top = length - CGFloat(events.count - 1) * rowHeight - foot

        return ScrollView {
            VStack(spacing: 0) {
                Color.clear.frame(height: foot - rowHeight / 2)
                ForEach(Array(events.enumerated().reversed()), id: \.element.id) { index, event in
                    row(event, isLatest: index == events.count - 1)
                        .geometryGroup()
                        .scaleEffect(y: -1)
                        .transition(.opacity)
                }
                Color.clear.frame(height: top - rowHeight / 2)
            }
            .background(alignment: .leading) {
                line(top: top, foot: foot)
                    // Drawn down from the top of what can be seen.
                    .mask(alignment: .top) {
                        // Wide enough for the light round the circle.
                        Rectangle().frame(height: max(0, length - height * (1 - drawn))).padding(.horizontal, -Self.inset)
                    }
                    .scaleEffect(y: -1)
                    .padding(.leading, Self.inset)
            }
            .background { OwnInsets() }
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(RowSnap(height: rowHeight))
        .scrollBounceBehavior(.basedOnSize)
        .scaleEffect(y: -1)
        .frame(height: self.height)
        .mask { Self.fade }
    }

    // MARK: Something that happened

    private func row(_ event: Device.Event, isLatest: Bool) -> some View {
        HStack(spacing: 12 * fit) {
            Group {
                if isLatest {
                    RoundIcon(symbol: symbol, color: color(of: events.count - 1), isOn: isOn, size: button)
                } else {
                    EventMark(kind: event.kind, fit: fit)
                }
            }
            .transition(.blurReplace)
            .frame(width: button)

            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(event.title)
                        .font(.item(fit))
                        .foregroundStyle(isLatest ? Color.text : Color.textQuiet)
                    Text(event.detail)
                        .font(.note(fit))
                        .foregroundStyle(Color.textQuiet.opacity(isLatest ? 1 : 0.7))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(event.minutesAgo(at: house.now) == 0 ? "Now" : event.time)
                    .font(.note(fit))
                    .monospacedDigit()
                    .foregroundStyle(Color.textQuiet.opacity(isLatest ? 1 : 0.7))
                    .fixedSize()
            }
        }
        .padding(.horizontal, Self.inset)
        .frame(height: rowHeight)
    }

    // MARK: The line

    private func color(of index: Int) -> RoomColor { events.color(of: index, isHigh: isHigh) }

    /// One solid line, from the first thing it remembers, through the big circle,
    /// and on into what's still to come.
    private func line(top: CGFloat, foot: CGFloat) -> some View {
        let last = events.count - 1, now = color(of: last)
        return VStack(spacing: 0) {
            Color.clear.frame(height: top)
            ForEach(Array(events.enumerated().dropFirst()), id: \.element.id) { index, _ in
                let end = index == last && !isOn ? Timeline.dark : Color(hex: color(of: index).mid)
                LinearGradient(stops: [.init(color: Color(hex: color(of: index - 1).mid), location: 0.24), .init(color: end, location: index == last ? 0.62 : 0.76)],
                               startPoint: .top, endPoint: .bottom)
                    .overlay(alignment: .bottom) {
                        if index == last, isOn { LineShade(color: now, size: button) }
                    }
                    .frame(width: Timeline.lineWidth, height: rowHeight)
            }
            Timeline.dark.frame(width: Timeline.lineWidth, height: foot)
        }
        .frame(width: button)
        .background(alignment: .bottom) {
            MarkGlow(color: now, size: button, hasLine: last > 0)
                .offset(y: button / 2 - foot)
                .opacity(isOn ? 0.8 : 0)
        }
    }
}

/// Swiping stops with a row right where the latest usually is. A room's scenes
/// stop the same way.
struct RowSnap: ScrollTargetBehavior {
    var height: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let most = context.contentSize.height - context.containerSize.height
        target.rect.origin.y = min(max((target.rect.minY / height).rounded() * height, 0), most)
    }
}

extension ActivityCard {
    /// One device, in a square.
    init(device: Device, side: CGFloat, reach: CGFloat, onExpand: @escaping () -> Void) {
        self.init(events: device.events, symbol: device.glyph, isOn: device.hasPower, isHigh: device.needsYou, side: side, reach: reach, onExpand: onExpand)
    }
}
