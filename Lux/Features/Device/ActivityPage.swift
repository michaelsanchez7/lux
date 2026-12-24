import SwiftUI

/// All of the activity on a screen of its own. The latest is at the bottom, as
/// on the card. Whatever a camera noticed has its clip under it.
struct ActivityPage: View {
    var place: String
    /// Oldest first.
    var events: [Device.Event]
    var symbol: String
    var isOn: Bool
    var isHigh = false
    /// What the camera looks at, if it's all from one.
    var view: CameraView?
    var isCovered = false
    /// Opens the camera that saw it.
    var onOpen: ((Device.ID) -> Void)?
    var onClose: () -> Void

    @Environment(House.self) private var house
    /// The clip that's playing. Only one does.
    @State private var playing: Device.Event.ID?

    var body: some View {
        FullPage(title: "Activity", place: place, isCovered: isCovered, onClose: onClose) {
        } content: { isShown in
            Rows(page: self, isShown: isShown, playing: $playing)
        }
        .onChange(of: isCovered) { if isCovered { playing = nil } }
    }

    private struct Rows: View {
        var page: ActivityPage
        var isShown: Bool
        @Binding var playing: Device.Event.ID?
        @Environment(\.fit) private var fit
        @Environment(House.self) private var house

        private var rowHeight: CGFloat { 72 * fit }
        private var button: CGFloat { 48 * fit }

        var body: some View {
            GeometryReader { geo in
                let events = page.events, clip = (geo.size.width - 2 * ScreenPlan.gap - button - 12 * fit) * 9 / 16
                let stops = RowStops(heights: events.map { rowHeight + (view(of: $0) == nil ? 0 : clip + Space.m) }, space: geo.size.height)
                // The first one on the screen as it opens.
                let first = stops.tops.firstIndex { $0 >= stops.offset(of: nil) - 1 } ?? 0

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                            // The ones above the screen come in with the first on it.
                            row(event, index: index, clip: clip)
                                .arrives(isShown, order: max(index - first, 0) + 1)
                                .transition(.opacity)
                        }
                    }
                    .background(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            ForEach(Array(events.enumerated()), id: \.element.id) { index, _ in
                                line(index).frame(height: stops.heights[index]).transition(.opacity)
                            }
                        }
                        .runsDown(isShown, from: stops.offset(of: nil) - RowStops.head, over: geo.size.height)
                        .frame(width: button)
                    }
                    .padding(.horizontal, ScreenPlan.gap)
                    .padding(.top, RowStops.head)
                    .padding(.bottom, stops.foot)
                    .background { OwnInsets() }
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(stops)
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .fadesUnderTitle()
            }
        }

        /// The camera that has a clip of it, if any.
        private func view(of event: Device.Event) -> CameraView? {
            event.visitor == nil ? nil : event.camera.flatMap { house[device: $0]?.view } ?? page.view
        }

        private func row(_ event: Device.Event, index: Int, clip: CGFloat) -> some View {
            let events = page.events, isLatest = index == events.count - 1
            let color = events.color(of: index, isHigh: page.isHigh)
            let camera = event.camera

            return HStack(alignment: .top, spacing: 12 * fit) {
                Group {
                    if isLatest {
                        RoundIcon(symbol: page.symbol, color: color, isOn: page.isOn, size: button)
                    } else {
                        EventMark(kind: event.kind, fit: fit)
                    }
                }
                .frame(width: button, height: rowHeight)

                VStack(alignment: .leading, spacing: 0) {
                    Button { if let camera { page.onOpen?(camera) } } label: {
                        words(event, isLatest: isLatest).contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .allowsHitTesting(camera != nil && page.onOpen != nil)

                    if let visitor = event.visitor, let view = view(of: event) {
                        ClipView(view: view, visitor: visitor, isPlaying: Binding { playing == event.id } set: { playing = $0 ? event.id : nil })
                            .frame(height: clip)
                            .padding(.bottom, Space.m)
                    }
                }
            }
            .background(alignment: .leading) {
                ZStack(alignment: .top) {
                    Color.clear
                    if isLatest, page.isOn {
                        MarkGlow(color: color, size: button, hasLine: index > 0)
                            .opacity(0.8)
                            .offset(y: (rowHeight - button) / 2)
                        LineShade(color: color, size: button)
                            .offset(y: rowHeight / 2 - button / 1.2)
                            .opacity(index > 0 ? 1 : 0)
                    }
                }
                .frame(width: button)
            }
        }

        private func line(_ index: Int) -> some View {
            let events = page.events, isLatest = index == events.count - 1
            let mid = Color(hex: events.color(of: index, isHigh: page.isHigh).mid)
            let after = index + 1 == events.count - 1 && !page.isOn ? Timeline.dark : Color(hex: events.color(of: min(index + 1, events.count - 1), isHigh: page.isHigh).mid)
            return RowLine(above: isLatest && !page.isOn ? Timeline.dark : mid, below: isLatest ? Timeline.dark : mid, next: isLatest ? Timeline.dark : after,
                           isFirst: index == 0, isLast: isLatest, middle: rowHeight / 2)
        }

        private func words(_ event: Device.Event, isLatest: Bool) -> some View {
            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(event.title)
                        .font(.item(fit))
                        .foregroundStyle(Color.text)
                    Text(event.detail)
                        .font(.note(fit))
                        .foregroundStyle(Color.textQuiet)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(event.minutesAgo(at: house.now) == 0 ? "Now" : event.time)
                    .font(.note(fit))
                    .monospacedDigit()
                    .foregroundStyle(Color.textQuiet)
                    .fixedSize()
            }
            .frame(height: rowHeight)
        }
    }
}

/// What a camera recorded. It shows its best moment until it's tapped, and then
/// plays once through.
struct ClipView: View {
    var view: CameraView
    var visitor: Visitor
    @Binding var isPlaying: Bool

    @State private var start = Date.distantPast
    /// On the screen. The rest aren't drawn.
    @State private var isNear = false

    var body: some View {
        Button {
            start = .now
            withAnimation(.easeOut(duration: 0.25)) { isPlaying.toggle() }
        } label: {
            Color.black
                .overlay { if isNear { picture } }
                .clipShape(.rect(cornerRadius: Radius.row))
                .overlay { RoundedRectangle(cornerRadius: Radius.row).strokeBorder(.white.opacity(0.1), lineWidth: 1) }
                .contentShape(.rect(cornerRadius: Radius.row))
        }
        .buttonStyle(PressableStyle())
        .onScrollVisibilityChange(threshold: 0.01) { isNear = $0 }
        .task(id: isPlaying) {
            guard isPlaying else { return }
            try? await Task.sleep(for: .seconds(CameraView.clipLength))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.35)) { isPlaying = false } }
        }
        .accessibilityLabel(isPlaying ? "Stop the clip" : "Play the clip")
    }

    private var picture: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { timeline in
            let t = min(max(timeline.date.timeIntervalSince(start) / CameraView.clipLength, 0), 1)
            ZStack(alignment: .bottom) {
                CameraFeed(view: view, isOn: true, visitor: visitor, clip: isPlaying ? t : nil, part: 0.64, rise: 1, isStill: !isPlaying)
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
                HStack(spacing: Space.m) {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.text)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 32, height: 32)
                        .background(Color.cardRaised, in: .circle)
                    // How far it is.
                    Capsule().fill(.white.opacity(0.2))
                        .overlay(alignment: .leading) {
                            GeometryReader { geo in Capsule().fill(.white).frame(width: geo.size.width * t) }
                        }
                        .frame(height: 4)
                        .opacity(isPlaying ? 1 : 0)
                }
                .padding(.leading, 12)
                .padding(.trailing, Space.m + Space.xs)
                .padding(.bottom, 12)
            }
        }
    }
}
