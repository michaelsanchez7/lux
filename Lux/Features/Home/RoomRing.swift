import SwiftUI

/// Sizes of the ring of room cards at the top of the home screen.
nonisolated enum Ring {
    static let cardSize = CGSize(width: 208, height: 262)
    /// From one card to the next, when they're full size.
    static let pitch: CGFloat = 220
    /// Height of its space on the page, as cards and as a row of balls.
    static let openHeight: CGFloat = 316
    static let closedHeight: CGFloat = 76
    /// How far to scroll to go from one to the other.
    static let travel = openHeight - closedHeight
}

/// Where the ring is, straight from the two scroll views. Not observed: the
/// ring reads it on every frame anyway, and nothing else should redraw for it.
@Observable
final class RingState {
    /// Down the page, 0 with the cards at full size.
    @ObservationIgnored var offset: CGFloat = 0
    /// Which card is in the middle, counted along the repeating row of pages.
    @ObservationIgnored var spin: CGFloat = 0
    /// A finger has turned it, and it hasn't stopped yet.
    @ObservationIgnored var isTurned = false
    /// It's a row of balls, which can be tapped.
    var isClosed = false
    /// Which way it rests, or is on its way to: balls, or cards.
    @ObservationIgnored var isShut = false
    /// Where the page was when the finger started to move it, until it stops.
    @ObservationIgnored var swipeStart: CGFloat?
    /// The card it opens to or closed from, counted like `spin`.
    @ObservationIgnored private var lead: CGFloat = 0
    /// The balls' own time, in seconds. Building a room's page can hold up a
    /// frame, and this waits for it, so none of a bounce is skipped.
    @ObservationIgnored private var clock: Double = 0
    @ObservationIgnored private var lastFrame = Date.distantPast
    /// The light going from one ball straight to another.
    @ObservationIgnored private var hop: (from: [CGFloat], to: Int, start: Double)?
    /// How far each ball is from the size it's going to, where 1 is all the way
    /// from a small one to the chosen one.
    @ObservationIgnored private var bounces: [Int: Bounce] = [:]
    /// When the last room was added.
    @ObservationIgnored private var arrival = Date.distantPast

    /// 0 for cards, 1 for balls.
    var progress: CGFloat { min(max(offset / Ring.travel, 0), 1) }

    /// It's settled before the ring starts to turn, and stays the same until it's
    /// done, even if the cards are turned to another one on the way.
    func lead(at progress: CGFloat) -> CGFloat {
        if progress < RingLayout.turning.lowerBound || progress > RingLayout.turning.upperBound { lead = spin.rounded() }
        return lead
    }

    /// Called for every frame, before it's drawn.
    func tick(_ date: Date) {
        clock += min(max(date.timeIntervalSince(lastFrame), 0), 0.04)
        lastFrame = date
    }

    func scrolled(to offset: CGFloat) {
        self.offset = offset
        let closed = progress > 0.9
        if closed != isClosed { isClosed = closed }
    }

    /// The swipe has only just gone up from the cards, or down from the balls.
    /// That's all it takes to set the ring going. It gives the place to go from:
    /// a quick flick is already well past it, and would skip the start.
    var swiped: CGFloat? {
        guard let swipeStart else { return nil }
        let enough: CGFloat = 6, most: CGFloat = 10
        let rest = isShut ? min(swipeStart, Ring.travel) : max(swipeStart, 0)
        let moved = isShut ? rest - offset : offset - rest
        guard moved > enough else { return nil }
        return isShut ? rest - min(moved, most) : rest + min(moved, most)
    }

    /// Lights another ball, however far along, without passing through the ones
    /// between. That one pops up, and the one it was drops back.
    func light(_ index: Int, count: Int) {
        let sizes = (0..<count).map { size($0, count: count) }
        hop = ((0..<count).map { glow($0, count: count) }, index, clock)
        for ball in 0..<count {
            let off = sizes[ball] - size(ball, count: count, still: true)
            guard ball == index || abs(off) > 0.01 else { continue }
            bounces[ball] = Bounce(from: off, to: 0, speed: bounces[ball]?.speed(at: clock) ?? 0, spring: Motion.bounce, start: clock)
        }
    }

    /// A finger is on this ball, or has let go of it.
    func press(_ index: Int, _ isDown: Bool) {
        let bounce = bounces[index]
        // It has been let go of already.
        if !isDown, bounce?.to ?? 0 == 0 { return }
        bounces[index] = Bounce(from: bounce?.value(at: clock) ?? 0, to: isDown ? -0.3 : 0, speed: bounce?.speed(at: clock) ?? 0,
                                spring: isDown ? Motion.squeeze : Motion.bounce, start: clock)
    }

    /// How big this ball is, from 0 for a small one to 1 for the chosen one, and
    /// past either while it bounces. `still` is where it comes to rest.
    func size(_ index: Int, count: Int, still: Bool = false) -> CGFloat {
        let rest = if let hop, clock - hop.start < Self.hopLength { index == hop.to ? CGFloat(1) : 0 }
                   else { RingLayout.nearness(index, spin: spin, count: count) }
        return still ? rest : rest + (bounces[index]?.value(at: clock) ?? 0)
    }

    private struct Bounce {
        var from: CGFloat, to: CGFloat, speed: CGFloat
        var spring: Spring
        var start: Double

        func value(at time: Double) -> CGFloat {
            spring.value(fromValue: from, toValue: to, initialVelocity: speed, time: time - start)
        }
        func speed(at time: Double) -> CGFloat {
            spring.velocity(fromValue: from, toValue: to, initialVelocity: speed, time: time - start)
        }
    }

    /// How long the light takes from one ball to another.
    private static let hopLength = 0.45

    /// How much this one is the chosen one, 0 to 1.
    func glow(_ index: Int, count: Int) -> CGFloat {
        guard let hop, clock - hop.start < Self.hopLength, index < hop.from.count else {
            return RingLayout.nearness(index, spin: spin, count: count)
        }
        let t = Self.ease((clock - hop.start) / Self.hopLength)
        return hop.from[index] * (1 - t) + (index == hop.to ? t : 0)
    }

    /// The plus has just turned into a room, and a new plus comes out from
    /// behind it.
    func roomAdded() { arrival = .now }
    func arrived(at date: Date) -> CGFloat { Self.ease(date.timeIntervalSince(arrival) / 0.7) }

    private static func ease(_ t: Double) -> CGFloat {
        let t = min(max(t, 0), 1)
        return CGFloat(t * t * (3 - 2 * t))
    }
}

/// Draws the rooms. As the page moves up the cards tilt back, shrink and spin
/// into a small ring, which opens out into a row of balls. A swipe starts it,
/// and it plays by itself from there. Nothing else does: when the app opens, the
/// cards load in like the rest of the screen.
struct RoomRing: View {
    var state: RingState
    var rooms: [Room]
    var labels: Image
    /// Out of sight, so there's nothing to draw.
    var isPaused = false
    /// From the top of this view to the ring's space.
    var top: CGFloat

    @State private var start = Date.now

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: isPaused)) { timeline in
                let _ = state.tick(timeline.date)
                let progress = state.progress
                let count = Self.cards(for: rooms), arrival = state.arrived(at: timeline.date)
                let layout = RingLayout(progress: progress, spin: state.spin, lead: state.lead(at: progress), count: count, width: geo.size.width,
                                        glow: { state.glow($0, count: count) },
                                        size: { state.size($0, count: count) }, arrival: arrival)
                Rectangle()
                    .colorEffect(Self.shader(layout: layout, rooms: rooms, labels: labels, arrival: arrival,
                                             // The glass flattens out as the cards close.
                                             lens: max(1 - progress * 3, 0),
                                             centre: CGPoint(x: geo.size.width / 2, y: top + layout.middle),
                                             time: timeline.date.timeIntervalSince(start)))
            }
        }
        .accessibilityHidden(true)
    }

    /// One for each room, then the one that adds a room.
    static func cards(for rooms: [Room]) -> Int { rooms.count + 1 }

    private static func shader(layout: RingLayout, rooms: [Room], labels: Image, arrival: CGFloat = 1, lens: CGFloat, centre: CGPoint, time: Double) -> Shader {
        let plain = RoomColor.plain.floats
        let tints = rooms.enumerated().flatMap { index, room -> [Float] in
            // A new room's colour comes up over the plus.
            let new = index == rooms.count - 1 ? Float(arrival) : 1
            return zip(plain, room.color.floats).map { $0 + ($1 - $0) * new } + [Float(index), 1 - new]
        }
        return ShaderLibrary.roomRing(
            .float2(centre),
            .float(time),
            .float3(RoomLabels.size.width, RoomLabels.height(for: rooms), RoomLabels.wordsHeight(for: rooms)),
            .float(lens),
            .floatArray(layout.cards),
            .floatArray(tints + plain + [Float(rooms.count), 1]),
            .image(labels)
        )
    }

    /// Gets the ring ready while the logo is showing, so the first
    /// frame of the home screen isn't late.
    static func prepare(rooms: [Room]) async {
        let layout = RingLayout(progress: 0, spin: 0, count: cards(for: rooms), width: 400)
        let ring = shader(layout: layout, rooms: rooms, labels: RoomLabels.image(for: rooms, at: 0), lens: 1, centre: .zero, time: 0)
        try? await ring.compile(as: .colorEffect)
    }
}

/// Works out where each card is, and how round.
nonisolated struct RingLayout {
    /// Down from the top of the ring's space to its middle.
    var middle: CGFloat
    /// 13 numbers a card for the `roomRing` shader.
    var cards: [Float]

    /// How far down the page the ring has closed, and starts to open again.
    private static let closed: CGFloat = 0.55
    /// The small ring's radius.
    private static let small: CGFloat = 84
    /// Only in here does it matter which card it opens to.
    static let turning: ClosedRange<CGFloat> = 0.08...0.8

    /// Every room opens and closes the same way, the way the last room does (the
    /// smoothest one): the right end of the row lifts and rolls round behind,
    /// and the ring goes on turning that way until the card comes in from the left.
    ///
    /// `glow` is how much each card is the chosen one, if that isn't just what's
    /// in the middle, and `size` is how big its ball is. `arrival` goes from 0 to 1 as the last card comes out from
    /// behind the one before it.
    init(progress p: CGFloat, spin: CGFloat, lead: CGFloat? = nil, count: Int, width: CGFloat, glow: ((Int) -> CGFloat)? = nil, size ballSize: ((Int) -> CGFloat)? = nil, arrival: CGFloat = 1) {
        let n = CGFloat(count)
        // First the wide arc closes into a small ring, tilted to show its far side.
        let closing = Self.smooth(0, Self.closed, p)
        let ringStep = 2 * .pi / n
        let ringGap = Self.small * ringStep
        let tilt = 0.52 * Self.smooth(0.04, 0.5, p) * (1 - Self.smooth(0.6, 0.94, p))
        // At the end, the cards round off into balls.
        let round = Self.smooth(0.8, 0.98, p)

        // It turns by whole cards, about half way round, so one of them faces you
        // when the ring starts to open.
        let passed = (2.7 / ringStep).rounded(), lead = lead ?? spin.rounded()
        let fullTurn = -(passed + lead - spin) * ringStep
        let turned = Self.smooth(Self.turning.lowerBound, 0.74, p)
        // The card that stays facing you as the last room's row rolls up. The
        // others have this many more to go.
        let front = min(max(Int(passed) - 2, 0), count - 1)
        let toLast = n - 2 - (lead.truncatingRemainder(dividingBy: n) + n).truncatingRemainder(dividingBy: n)

        // The row closes up a little to make room for a new one.
        let rowGap = Self.mix(min(56, (width - 48) / max(n - 1, 1)), min(56, (width - 48) / n), arrival)
        let ballScale = min(1, rowGap / 46)

        // Lifted a little on the way, clear of the room's name on a fast swipe.
        middle = Self.mix(Ring.cardSize.height / 2 + 14, Ring.closedHeight / 2 - 2, p) - 16 * sin(.pi * min(max(p, 0), 1))

        /// Where a card stands, seen from above: across, towards you, which way
        /// it faces, how curved it is, and how far it is from ring to row.
        var stands: [(x: CGFloat, z: CGFloat, angle: CGFloat, radius: CGFloat, opened: CGFloat)] = []
        let radius: CGFloat
        if p <= Self.closed {
            radius = Self.mix(430, Self.small, closing)
            let step = Self.mix(Ring.pitch / 430, ringStep, closing)
            // With many rooms the ends of the wide arc would come round behind.
            let furthest = Self.mix(2.05, 4, closing)
            for index in 0..<count {
                var away = Self.away(index, spin: spin, count: count)
                if away > 0 { away -= 1 - arrival }
                let angle = min(max(away * step, -furthest), furthest) + fullTurn * turned
                stands.append((radius * sin(angle), radius * cos(angle), angle, radius, 0))
            }
        } else {
            // Then it opens. The cards stay on one strip, which unrolls from its
            // first card to its last, so none of them can pass through another.
            radius = Self.small
            let joints = (0..<max(count - 1, 0)).map { joint -> (bend: CGFloat, length: CGFloat, opened: CGFloat) in
                let late = 0.15 * CGFloat(joint) / n
                let opened = Self.smooth(Self.closed + late, 0.8 + late, p)
                let length = Self.mix(ringGap, rowGap, opened) * (joint == count - 2 ? arrival : 1)
                return (ringStep * (1 - opened), length, opened)
            }
            let row = rowGap * (n - 2 + arrival)
            let slot = min(CGFloat(front) * rowGap, row) - row / 2
            let left = -fullTurn * (1 - turned)
            let start = (x: slot * Self.smooth(Self.closed, 0.86, p) + Self.small * sin(left), z: Self.small * cos(left), angle: left)

            func next(_ from: (x: CGFloat, z: CGFloat, angle: CGFloat), _ joint: Int, _ way: CGFloat) -> (x: CGFloat, z: CGFloat, angle: CGFloat) {
                let half = joints[joint].bend / 2
                let chord = joints[joint].length * (half < 1e-4 ? 1 : sin(half) / half)
                let heading = from.angle + way * half
                return (from.x + way * chord * cos(heading), from.z - way * chord * sin(heading), from.angle + way * half * 2)
            }
            var places = Array(repeating: start, count: count)
            for index in stride(from: front + 1, to: count, by: 1) { places[index] = next(places[index - 1], index - 1, 1) }
            for index in stride(from: front - 1, through: 0, by: -1) { places[index] = next(places[index + 1], index, -1) }

            // The rest of the way for the others: all of it swings round its middle.
            let swing = toLast * joints[0].bend
            let middle = (x: places.map(\.x).reduce(0, +) / n, z: places.map(\.z).reduce(0, +) / n)
            for index in places.indices {
                let x = places[index].x - middle.x, z = places[index].z - middle.z
                places[index] = (middle.x + x * cos(swing) + z * sin(swing), middle.z + z * cos(swing) - x * sin(swing), places[index].angle + swing)
            }

            for index in 0..<count {
                // Each card bends as much as the strip does on either side of it.
                let before = joints[max(index - 1, 0)], after = joints[min(index, count - 2)]
                let bend = (before.bend + after.bend) / 2, opened = (before.opened + after.opened) / 2
                let gap = Self.mix(ringGap, rowGap, opened)
                stands.append((places[index].x, places[index].z, places[index].angle, gap / max(bend, gap / 2800), opened))
            }
        }

        cards = stands.enumerated().flatMap { index, stand -> [Float] in
            let chosen = glow?(index) ?? Self.nearness(index, spin: spin, count: count)
            let ball = Self.mix(34, 46, ballSize?(index) ?? chosen) * ballScale
            let full = CGSize(width: Self.mix(Ring.cardSize.width, ringGap * 0.9, closing), height: Self.mix(Ring.cardSize.height, 70, closing))
            let size = CGSize(width: Self.mix(full.width, ball, stand.opened), height: Self.mix(full.height, ball, stand.opened))
            let corner = Self.mix(Self.mix(28, 13, closing), ball / 2, round)
            // The one coming out starts just behind.
            let behind = index == count - 1 ? 8 * (1 - arrival) : 0
            return [
                Float(stand.x), Float(stand.z * sin(tilt)), Float(stand.z * cos(tilt) - radius - behind),
                Float(stand.angle), Float(tilt), Float(stand.radius),
                Float(size.width / 2), Float(size.height / 2), Float(min(corner, min(size.width, size.height) / 2)),
                Float(round), Float(chosen), Float(1 - Self.smooth(0.18, 0.42, p)), Float(index),
            ]
        }
    }

    /// How many cards from the middle, the short way round.
    static func away(_ index: Int, spin: CGFloat, count: Int) -> CGFloat {
        let n = CGFloat(count)
        let away = (CGFloat(index) - spin).truncatingRemainder(dividingBy: n)
        return away < -n / 2 ? away + n : away >= n / 2 ? away - n : away
    }

    /// 1 for the card in the middle, 0 once it's a whole card away.
    static func nearness(_ index: Int, spin: CGFloat, count: Int) -> CGFloat {
        max(0, 1 - abs(away(index, spin: spin, count: count)))
    }

    private static func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    private static func smooth(_ from: CGFloat, _ to: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(max((x - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// The words on the cards, and under them the pictures on the balls, drawn once
/// onto one sheet that the ring prints from.
enum RoomLabels {
    static let columns = 3
    /// The pictures are small, so more of them go side by side. The shader knows
    /// these numbers too.
    static let glyphColumns = 12
    static let glyphSize: CGFloat = 52
    static let size = CGSize(width: Ring.cardSize.width * CGFloat(columns), height: Ring.cardSize.height)

    static func rows(for rooms: [Room]) -> Int { (RoomRing.cards(for: rooms) + columns - 1) / columns }
    static func glyphRows(for rooms: [Room]) -> Int { (RoomRing.cards(for: rooms) + glyphColumns - 1) / glyphColumns }
    static func wordsHeight(for rooms: [Room]) -> CGFloat { size.height * CGFloat(rows(for: rooms)) }
    static func height(for rooms: [Room]) -> CGFloat { wordsHeight(for: rooms) + glyphSize * CGFloat(glyphRows(for: rooms)) }

    /// Where a card's temperature is, on its page. It can be tapped.
    static func isClimate(_ place: CGPoint) -> Bool {
        place.x > (Ring.pitch + Ring.cardSize.width) / 2 - 86 && place.y < 84
    }

    /// Everything the words say, to tell when they have to be drawn again.
    static func words(for rooms: [Room], at minute: Int) -> [String] {
        rooms.map { room in
            let scene = room.nextScene(at: minute).map { $0.name + $0.time } ?? "", air = (room.climate?.air?.temperature ?? 0).rounded()
            return "\(room.name) \(room.listed.count) \(room.onCount) \(air) \(room.watts.roughWatts) \(scene)"
        }
    }

    static func image(for rooms: [Room], at minute: Int) -> Image {
        let sheet = VStack(spacing: 0) {
            ForEach(0..<rows(for: rooms), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<columns, id: \.self) { column in
                        let index = row * columns + column
                        Group {
                            if index < rooms.count { RoomLabel(room: rooms[index], minute: minute) } else { Color.clear }
                        }
                        .frame(width: Ring.cardSize.width, height: Ring.cardSize.height)
                    }
                }
            }
            ForEach(0..<glyphRows(for: rooms), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<glyphColumns, id: \.self) { column in
                        let index = row * glyphColumns + column
                        Group {
                            if index < rooms.count { Image(systemName: rooms[index].symbol) } else { Color.clear }
                        }
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: glyphSize, height: glyphSize)
                    }
                }
            }
        }
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 3
        return Image(uiImage: renderer.uiImage ?? UIImage())
    }
}

private struct RoomLabel: View {
    var room: Room
    var minute: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Space.line) {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text(room.name).font(.heading).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if let climate = room.climate, let air = climate.air {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Image(systemName: climate.symbol).font(.system(size: 13, weight: .semibold))
                        Text(air.temperature.rounded().degrees).font(.item)
                    }
                    .fixedSize()
                }
            }
            Text(room.listed.isEmpty ? "No devices yet" : room.onCount == 0 ? "All off" : "\(room.onCount) on").font(.note).opacity(0.85)
            Spacer()
            // Dark from here, since the card is pale.
            Group {
                HStack(spacing: Space.xs) {
                    Image(systemName: "bolt.fill").font(.system(size: 13, weight: .semibold))
                    Text(room.watts.roughWatts).font(.item)
                }
                if let scene = room.nextScene(at: minute) {
                    Text("\(scene.name) at \(scene.time)").font(.note)
                }
            }
            .foregroundStyle(Color(hex: 0x14233F))
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
