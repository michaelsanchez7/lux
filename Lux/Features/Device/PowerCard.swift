import SwiftUI

/// The last hour of power, edge to edge in a square. A light draws the line as
/// it goes, green while the power is normal and red as it climbs past that. Take
/// the light back along the line to read any minute.
///
/// A camera shows what it sees instead, with the line small at the bottom. There,
/// taking the light back goes back in the picture too.
struct PowerCard: View {
    var device: Device
    var title = "Power"
    /// Before the light sets off. It waits until the card can be seen.
    var delay = 0.3

    @Environment(House.self) private var house
    @Environment(\.fit) private var fit
    @Environment(\.isRehearsal) private var isRehearsal
    /// How far along the light is, in minutes.
    @State private var tip: CGFloat = 0
    /// How much can be seen of the line after the light.
    @State private var rest = 0.0
    /// The minute under the finger.
    @State private var picked: Int?

    private var last: Int { device.power.count - 1 }
    private var watts: Double { picked.map { device.power[$0] } ?? device.watts }
    private var isHigh: Bool { watts > device.usual.upperBound }

    var body: some View {
        Group {
            if let view = device.view { picture(of: view) } else { graph }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .onAppear {
            guard !isRehearsal else { (tip, rest) = (CGFloat(last) - 8, 0.3); return }
            withAnimation(.easeInOut(duration: 1.3).delay(delay)) { tip = CGFloat(last) } completion: { rest = 0.3 }
        }
    }

    private var graph: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(title).font(.heading).foregroundStyle(Color.text)
                    Text(caption)
                        .font(.note(fit))
                        .foregroundStyle(isHigh ? Color.high : Color.textQuiet)
                        .contentTransition(.opacity)
                        // It runs on under the number, however long that is.
                        .fixedSize()
                        .frame(width: 0, alignment: .leading)
                }
                Spacer(minLength: Space.s)
                amount.font(.title)
            }
            .lineLimit(1)
            .padding(.horizontal, 20)
            .padding(.top, Space.m)

            GeometryReader { geo in
                PowerGraph(values: device.power, usual: device.usual, alert: alert, isOn: device.hasPower,
                           isPicked: picked != nil, rest: rest, now: device.watts, tip: tip)
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag in pick(at: drag.location.x / PowerGraph.width(in: geo.size.width)) }
                            .onEnded { _ in letGo() }
                    )
            }

            times
                .padding(.bottom, 14)
        }
        .background(Color.card)
        .clipShape(.rect(cornerRadius: Radius.card))
    }

    private var amount: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
            Text(watts.formatted(.number.precision(.fractionLength(0))))
                .foregroundStyle(Color.text)
                .contentTransition(.numericText(value: watts))
            Text("W").foregroundStyle(Color.textQuiet.opacity(0.6))
        }
        .monospacedDigit()
    }

    // MARK: A camera

    /// How many minutes back the picture is.
    private var ago: Int { last - (picked ?? last) }

    /// Who was there at that minute, if anyone.
    private var seen: Device.Event? {
        guard picked != nil else { return nil }
        let ago = ago, now = house.now
        return device.events.last { event in
            guard event.visitor != nil else { return false }
            let off = event.minutesAgo(at: now) - ago
            return off >= -1 && off <= 1
        }
    }

    private var pictureTitle: String {
        if let picked { return time(at: picked) }
        return device.isOn ? "Live" : "Off"
    }

    private var pictureCaption: String {
        if let seen { return seen.title }
        guard picked != nil else { return "Power" }
        return ago == 0 ? "Now" : "\(ago) min ago"
    }

    /// What it sees, edge to edge. Drag anywhere on it to go back.
    private func picture(of view: CameraView) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                // From before it was added there's nothing to go back to.
                CameraFeed(view: view, isOn: device.isOn && picked.map { device.power[$0] > 0 } ?? true, ago: ago, visitor: seen?.visitor, part: 0.84, rise: 22)
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.85), .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 124)
                // So "Live" can be read over any picture.
                LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 88)
                    .frame(maxHeight: .infinity, alignment: .top)

                VStack(spacing: 0) {
                    HStack(spacing: Space.s) {
                        if device.isOn, picked == nil { LiveDot() }
                        Text(pictureTitle)
                            .font(.heading)
                            .foregroundStyle(device.isOn ? Color.text : Color.textQuiet)
                            .monospacedDigit()
                        Spacer()
                    }
                    .padding(.top, Space.m)
                    Spacer()
                    HStack(alignment: .firstTextBaseline) {
                        Text(pictureCaption)
                            .font(.note(fit))
                            .foregroundStyle(seen == nil ? Color.textQuiet : Color.text)
                        Spacer()
                        amount.font(.item(fit))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 60)

                PowerGraph(values: device.power, usual: device.usual, isOn: device.isOn, isPicked: picked != nil,
                           isSmall: true, rest: rest, now: device.watts, tip: tip)
                    .frame(height: 64)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { drag in if device.isOn { pick(at: drag.location.x / PowerGraph.width(in: geo.size.width)) } }
                    .onEnded { _ in letGo() }
            )
        }
        .background(.black)
        .clipShape(.rect(cornerRadius: Radius.card))
        .overlay { RoundedRectangle(cornerRadius: Radius.card).strokeBorder(.white.opacity(0.1), lineWidth: 1).allowsHitTesting(false) }
    }

    private func pick(at part: CGFloat) {
        let index = min(max(Int((part * CGFloat(last)).rounded()), 0), last)
        guard index != picked else { return }
        rest = 0.3
        withAnimation(.interactiveSpring) {
            picked = index
            tip = CGFloat(index)
        }
    }

    private func letGo() {
        withAnimation(Motion.standard) {
            picked = nil
            tip = CGFloat(last)
        }
    }

    private var caption: String {
        if let picked { return picked == last ? "Now" : "\(last - picked) min ago" }
        if !device.hasPower { return "Switched off" }
        let low = Int(device.usual.lowerBound), high = Int(device.usual.upperBound).formatted()
        if isHigh { return "Above its usual \(high) W" }
        return low == 0 ? "Its usual is under \(high) W" : "Its usual is \(low) to \(high) W"
    }

    /// The minute the trouble started, if there was any.
    private var alert: Int? {
        guard device.isHigh, let event = device.events.last(where: { $0.kind == .alert }) else { return nil }
        let index = last - event.minutesAgo(at: house.now)
        return index > 0 ? index : nil
    }

    // MARK: Times

    /// Under the graph. While you're reading a minute, only its time shows.
    private var times: some View {
        GeometryReader { geo in
            let width = PowerGraph.width(in: geo.size.width)
            ZStack(alignment: .leading) {
                HStack {
                    Text(time(at: 0))
                    Spacer()
                    Text("Now")
                }
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity)
                .opacity(picked == nil ? 1 : 0)
                if let index = picked ?? alert {
                    Text(time(at: index))
                        .foregroundStyle(picked == nil ? Color.textQuiet : Color.text)
                        .fixedSize()
                        .position(x: min(max(width * CGFloat(index) / CGFloat(last), 46), geo.size.width - 46), y: geo.size.height / 2)
                }
            }
        }
        .font(.note(fit))
        .monospacedDigit()
        .foregroundStyle(Color.textQuiet)
        .frame(height: 20)
    }

    private func time(at index: Int) -> String {
        RoomScene.time(at: (House.minute(of: house.now) - (last - index) + 1440) % 1440)
    }
}

/// The line, its light, and the usual it's measured against.
private struct PowerGraph: View, Animatable {
    var values: [Double]
    var usual: ClosedRange<Double>
    var alert: Int?
    var isOn: Bool
    var isPicked: Bool
    /// Only the line, for on top of something else.
    var isSmall = false
    var rest: Double
    /// The latest reading. It moves as the slider does.
    var now: Double
    var tip: CGFloat

    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(now, tip) }
        set { now = newValue.first; tip = newValue.second }
    }

    /// The line stops short of the right edge, to leave room for the light.
    static func width(in width: CGFloat) -> CGFloat { width - 26 }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size, curve = Curve(through: points(in: size)), light = curve.point(at: tip)
            let limit = y(usual.upperBound, in: size), isHigh = light.y < limit

            ZStack(alignment: .topLeading) {
                if !isSmall {
                    // Its usual, a line the power stays under.
                    Rectangle().fill(Color.white.opacity(0.13)).frame(height: 1).offset(y: limit)
                    Text("Usual")
                        .font(.note(0.82))
                        .foregroundStyle(Color.textQuiet.opacity(0.6))
                        .padding(.leading, 20)
                        .offset(y: limit - 19)
                }

                Canvas { context, size in draw(curve, light: light, limit: limit, in: &context, size: size) }
                    // It comes in from the past.
                    .mask {
                        LinearGradient(stops: [.init(color: .black.opacity(0), location: 0), .init(color: .black, location: 0.24)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    // Off, it goes grey like everything else.
                    .saturation(isOn ? 1 : 0)
                    .opacity(isOn ? 1 : 0.55)

                // The light at its tip.
                ZStack {
                    if isOn, !isPicked { Beat(color: isHigh ? .high : .good) }
                    Circle().fill(isHigh ? Color.high : Color.good)
                        .frame(width: 26, height: 26).blur(radius: 9).opacity(isOn ? 0.9 : 0)
                    Circle().fill(isOn ? .white : Color(hex: 0x6B6F78)).frame(width: 13, height: 13)
                        .shadow(color: .white.opacity(isOn ? 0.8 : 0), radius: 5)
                }
                .position(light)
            }
        }
    }

    private func draw(_ curve: Curve, light: CGPoint, limit: CGFloat, in context: inout GraphicsContext, size: CGSize) {
        let line = curve.path, points = curve.points, top = CGPoint.zero, bottom = CGPoint(x: 0, y: size.height), at = limit / size.height
        // Green up to the usual, red past it.
        let shade = GraphicsContext.Shading.linearGradient(
            Gradient(stops: [.init(color: .high, location: 0), .init(color: .high, location: max(0, at - 0.12)), .init(color: .good, location: min(1, at + 0.03)), .init(color: .good, location: 1)]),
            startPoint: top, endPoint: bottom)
        var area = line
        area.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height))
        area.addLine(to: CGPoint(x: points[0].x, y: size.height))
        area.closeSubpath()

        if let alert {
            // From the moment it went past, down to its time.
            let from = curve.point(at: CGFloat(alert))
            context.fill(Path(CGRect(x: from.x, y: from.y, width: 1, height: size.height - from.y)), with: .color(.white.opacity(light.x >= from.x ? 0.28 : 0)))
        }

        // What the light has passed, and then what it hasn't. At the end there's
        // nothing to hold back, and a steep drop keeps the glow on its far side.
        let isWhole = tip >= CGFloat(points.count - 1)
        for (part, strength) in [(CGRect(x: 0, y: -20, width: isWhole ? size.width : light.x, height: size.height + 40), 1.0),
                                 (CGRect(x: light.x, y: -20, width: size.width, height: size.height + 40), isWhole ? 0 : rest)] where strength > 0 {
            var layer = context
            let end = part.minX == 0 ? light.x : points[points.count - 1].x
            layer.clip(to: Path(part))
            layer.opacity = strength
            // It lights up what's under it, down to nothing, and up to the light.
            layer.drawLayer { under in
                under.fill(area, with: shade)
                under.blendMode = .destinationIn
                under.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [.black.opacity(0.5), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: points.map(\.y).min() ?? 0), endPoint: bottom))
                under.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [.black, .black.opacity(0)]), startPoint: CGPoint(x: end - 46, y: 0), endPoint: CGPoint(x: end, y: 0)))
            }
            layer.drawLayer { glow in
                glow.addFilter(.blur(radius: 7))
                glow.stroke(line, with: shade, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            }
            layer.stroke(line, with: shade, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Minutes and watts

    private func y(_ watts: Double, in size: CGSize) -> CGFloat {
        // The small one has no room to spare, so it fills what it has.
        let most = isSmall ? max(values.max() ?? 1, usual.upperBound) : max(values.max() ?? 1, usual.upperBound * 1.3)
        let top: CGFloat = isSmall ? 10 : 20, bottom = size.height - 10
        return bottom - (bottom - top) * CGFloat(max(watts, 0) / most)
    }

    private func points(in size: CGSize) -> [CGPoint] {
        let last = values.count - 1
        return values.indices.map { index in
            // The reading before it is on the way there.
            let watts = index == last ? now : index == last - 1 ? (values[last - 2] + now) / 2 : values[index]
            return CGPoint(x: Self.width(in: size.width) * CGFloat(index) / CGFloat(last), y: y(watts, in: size))
        }
    }
}

/// A smooth line through some points, evenly spaced across. It never goes past
/// one on its way to the next, so there are no bumps that weren't in the power.
private struct Curve {
    let points: [CGPoint]
    /// How steep it is at each point.
    private let slopes: [CGFloat]

    init(through points: [CGPoint]) {
        self.points = points
        let steps = zip(points, points.dropFirst()).map { ($1.y - $0.y) / ($1.x - $0.x) }
        slopes = points.indices.map { index in
            guard index > 0, index < steps.count else { return index == 0 ? steps[0] : steps[steps.count - 1] }
            let before = steps[index - 1], after = steps[index]
            return before * after > 0 ? 2 * before * after / (before + after) : 0
        }
    }

    /// The two bends on the way to this point.
    private func bends(to index: Int) -> (CGPoint, CGPoint) {
        let from = points[index - 1], to = points[index], third = (to.x - from.x) / 3
        return (CGPoint(x: from.x + third, y: from.y + slopes[index - 1] * third), CGPoint(x: to.x - third, y: to.y - slopes[index] * third))
    }

    var path: Path {
        var path = Path()
        path.move(to: points[0])
        for index in 1..<points.count {
            let (first, second) = bends(to: index)
            path.addCurve(to: points[index], control1: first, control2: second)
        }
        return path
    }

    /// Exactly on the line, so the light never leaves it.
    func point(at minute: CGFloat) -> CGPoint {
        let minute = min(max(minute, 0), CGFloat(points.count - 1)), index = max(Int(minute.rounded(.up)), 1)
        let t = minute - CGFloat(index - 1), u = 1 - t, (first, second) = bends(to: index), from = points[index - 1], to = points[index]
        return CGPoint(x: from.x + (to.x - from.x) * t,
                       y: u * u * u * from.y + 3 * u * u * t * first.y + 3 * u * t * t * second.y + t * t * t * to.y)
    }
}

/// A slow, faint ring that goes out from the light: this is live.
private struct Beat: View {
    var color: Color

    var body: some View {
        KeyframeAnimator(initialValue: 0.0, repeating: true) { out in
            Circle().stroke(color, lineWidth: 1.5)
                .scaleEffect(1 + 2.2 * out)
                .opacity(0.6 * (1 - out))
        } keyframes: { _ in
            LinearKeyframe(1, duration: 2.6, timingCurve: .easeOut)
        }
        .frame(width: 13, height: 13)
    }
}
