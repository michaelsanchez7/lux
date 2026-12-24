import SwiftUI

/// Something drawn in white lines, seen from above one corner. Its devices
/// light up and dim one after another. As `lift` goes to 1 every line is drawn
/// into the orb.
struct LineArt: View, Animatable {
    var scene: LineScene
    /// 0 is the whole drawing, 1 is all of it inside the orb.
    var lift: CGFloat
    var orb: CGPoint
    /// Where the orb sits before the swipe.
    var rest: CGPoint
    /// Middle of the drawing.
    var middle: CGPoint
    var width: CGFloat
    /// Its lights are simply on, instead of taking turns.
    var isLit = false
    /// Or these ones are.
    var lights: [Bool]?
    /// Seconds back from now.
    var ago = 0.0
    /// Seconds between two frames, for a picture that can do with fewer.
    var pause: Double?
    /// It keeps still, while something is in front of it.
    var isStill = false

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(lift, .init(orb.x, orb.y)) }
        set { lift = newValue.first; orb = CGPoint(x: newValue.second.first, y: newValue.second.second) }
    }

    /// Seconds each device has to light up and dim again.
    private static let turn = 2.6

    var body: some View {
        TimelineView(.animation(minimumInterval: pause, paused: isStill)) { timeline in
            Canvas { context, _ in
                draw(in: context, time: timeline.date.timeIntervalSinceReferenceDate - ago)
            }
        }
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext, time: Double) {
        guard lift < 0.995 else { return }
        let view = LineCamera(size: scene.size, width: width, middle: middle, yaw: lights == nil ? 0.045 * sin(time * 0.45) : 0)
        let fade = 1 - smooth(0.86, 0.99, lift)

        for item in scene.items {
            let glow = item.device.map { brightness(of: $0, time: time) } ?? 0

            // The pool of light around a device that's on.
            if glow > 0.01, let light = item.light {
                let centre = pull(view.point(light.at))
                let radius = light.radius * view.unit * (1 - 0.7 * lift)
                var context = context
                if item.keepsLight {
                    context.clip(to: Path { $0.addLines(item.shapes[0].points.map { pull(view.point($0)) }) })
                }
                context.fill(
                    Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                    with: .radialGradient(Gradient(colors: [Color.glow.opacity(0.42 * glow * fade), Color.glow.opacity(0)]),
                                          center: centre, startRadius: 0, endRadius: radius))
            }

            // A breeze that comes and goes.
            let breeze = (sin(time * 0.9) + 0.45 * sin(time * 2.3 + 1)) * (0.65 + 0.35 * sin(time * 0.21))

            for shape in item.shapes {
                var path = Path()
                for (index, point) in shape.points.enumerated() {
                    var point = point
                    if let root = item.bendsAbove, point.z > root {
                        point.x += 0.11 * breeze * (point.z - root) * (point.z - root)
                    }
                    if item.floats { point.z += 0.022 * sin(time * 1.3 + point.x * 2.6 + point.y * 1.7) }
                    let at = pull(view.point(point))
                    if index == 0 { path.move(to: at) } else { path.addLine(to: at) }
                }
                if shape.isClosed { path.closeSubpath() }
                // Solid black, so nearer things hide what's behind them.
                if shape.isSolid { context.fill(path, with: .color(.black.opacity(1 - smooth(0.05, 0.35, lift)))) }
                if shape.isLamp { context.fill(path, with: .color(.white.opacity(shape.lampPower * glow * fade))) }
                let strength = shape.strength + (1 - shape.strength) * max(glow, lift * 0.8)
                context.stroke(path, with: .color(.white.opacity(strength * fade)),
                               style: StrokeStyle(lineWidth: 1.15 + 0.35 * glow, lineCap: .round, lineJoin: .round))
            }
        }

        // Names, brighter with the light they're in.
        for label in scene.labels {
            let light = 0.55 + 0.45 * brightness(of: label.device, time: time)
            context.draw(Text(label.text).font(.note(width / 380)).foregroundStyle(.white.opacity(light * fade * (1 - lift))), at: view.point(label.at))
        }
    }

    /// Draws a point toward the orb. What's near goes first, and everything
    /// curls a little on the way in.
    private func pull(_ point: CGPoint) -> CGPoint {
        guard lift > 0 else { return point }
        let dx = point.x - orb.x, dy = point.y - orb.y
        let distance = hypot(point.x - rest.x, point.y - rest.y)
        let late = min(max(distance / width - 0.25, 0), 1) * 0.52
        let t = smooth(late, late + 0.48, lift)
        let near = 1 - t
        let curl = 1.5 * t * t
        return CGPoint(x: orb.x + (dx * cos(curl) - dy * sin(curl)) * near,
                       y: orb.y + (dx * sin(curl) + dy * cos(curl)) * near)
    }

    /// Up, a moment on, and down again, one device at a time.
    private func brightness(of device: Int, time: Double) -> Double {
        let count = Double(scene.deviceCount)
        if let lights { return lights[device] ? 0.95 : 0 }
        if isLit { return 0.94 + 0.05 * sin(time * 0.9 + Double(device)) }
        // On its own it just comes and goes.
        if count == 1 { return 0.5 - 0.5 * cos(time / 3.6 * 2 * .pi) }
        var t = (time / Self.turn - Double(device)).truncatingRemainder(dividingBy: count)
        if t < 0 { t += count }
        return Double(smooth(0, 0.35, t) * (1 - smooth(0.7, 1.12, t)))
    }

    private func smooth(_ from: CGFloat, _ to: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(max((x - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// Looks down at the drawing from its open corner.
nonisolated struct LineCamera {
    var unit: CGFloat
    private var origin: CGPoint
    private var yaw: Double
    private var room: SIMD3<Double>

    init(size room: SIMD3<Double>, width: CGFloat, middle: CGPoint, yaw: Double) {
        self.room = room
        unit = width / ((room.x + room.y) * 0.866)
        self.yaw = yaw
        origin = CGPoint(x: middle.x - (room.x - room.y) * 0.866 * unit / 2,
                         y: middle.y - ((room.x + room.y) * 0.5 - room.z) * unit / 2)
    }

    /// x runs along the right wall, y along the left wall, z up.
    func point(_ p: SIMD3<Double>) -> CGPoint {
        // Turn it a touch about the middle of the floor.
        let cx = room.x / 2, cy = room.y / 2
        let x = cx + (p.x - cx) * cos(yaw) - (p.y - cy) * sin(yaw)
        let y = cy + (p.x - cx) * sin(yaw) + (p.y - cy) * cos(yaw)
        return CGPoint(x: origin.x + (x - y) * 0.866 * unit, y: origin.y + ((x + y) * 0.5 - p.z) * unit)
    }
}

/// What to draw, in rough metres, from the back corner out.
nonisolated struct LineScene {
    var size: SIMD3<Double>
    /// How many things in it light up.
    var deviceCount: Int
    var items: [Item]
    /// Words on it, each with the device whose light it's in.
    var labels: [Label] = []

    struct Label {
        var text: String
        var at: SIMD3<Double>
        var device: Int
    }

    /// `step` is how far apart to put points along an edge, so it can bend.
    init(size: SIMD3<Double>, deviceCount: Int, items: [Item], step: Double = 0.35) {
        self.size = size
        self.deviceCount = deviceCount
        self.items = items.map { Self.bendable($0, step: step) }
    }

    struct Shape {
        var points: [SIMD3<Double>]
        var isClosed = true
        var isSolid = true
        /// Fills with light when its device is on.
        var isLamp = false
        /// How bright that fill gets. Lower for something as big as a screen.
        var lampPower = 0.92
        var strength = 0.62
    }

    struct Item {
        var shapes: [Shape]
        /// Its turn to light up, if it's a device.
        var device: Int?
        var light: (at: SIMD3<Double>, radius: Double)?
        /// The light stays inside its first shape.
        var keepsLight = false
        /// It moves in the wind from this height up.
        var bendsAbove: Double?
        /// It lies on water, and goes up and down with it.
        var floats = false
    }

    // MARK: The drawings

    /// The whole home, for the first time the app opens.
    static let room = LineScene(size: roomSize, deviceCount: 6, items: [
        shell, windows, pictures, rug,
        wallLights, thermostat, television,
        desk, deskLamp, chair,
        plant(x: 2.75, y: 0.5, size: 1),
        console, speaker,
        plant(x: 0.55, y: 4.55, size: 1.15),
        sofa, table, floorLamp,
    ])
    private static let roomSize = SIMD3<Double>(6.4, 5.2, 3.0)

    /// One device on its own, for adding it.
    static func device(_ device: Device) -> LineScene {
        let shapes: [Shape]
        let light: (at: SIMD3<Double>, radius: Double)
        switch device.symbol {
        case "air.purifier.fill":
            // A tall drum, with slots round the lower half and light from the top.
            shapes = cylinder([0.6, 0.6, 0], height: 0.95, bottom: 0.25, top: 0.25)
                + stride(from: 0.1, through: 0.52, by: 0.06).map { band([0.6, 0.6, 0], radius: 0.25, z: $0) }
                + [Shape(points: circle([0.6, 0.6, 0.95], 0.16), isLamp: true, strength: 0.75),
                   Shape(points: circle([0.6, 0.6, 0.95], 0.06), strength: 0.5)]
            light = ([0.6, 0.6, 0.97], 0.7)
        case "hifispeaker.fill", "hifispeaker.2.fill":
            shapes = box([0.4, 0.42, 0], [0.42, 0.36, 0.8]) + [(0.27, 0.145), (0.6, 0.075)].flatMap { z, r in
                [Shape(points: upright([0.61, 0.78, z], r), isLamp: true, strength: 0.75),
                 Shape(points: upright([0.61, 0.78, z], r * 0.72), isSolid: false, strength: 0.4),
                 Shape(points: upright([0.61, 0.78, z], r * 0.28), isSolid: false, strength: 0.6)]
            }
            light = ([0.61, 0.8, 0.38], 0.75)
        case "video.fill":
            // On a stand, looking your way: a barrel with a hood over it.
            let x = 0.62, z = 0.62, r = 0.17, back = 0.3, front = 0.86
            func arc(_ y: Double, _ r: Double, _ from: Double, _ to: Double) -> [SIMD3<Double>] {
                (0...18).map { i in
                    let a = (from + (to - from) * Double(i) / 18) * .pi / 180
                    return [x + r * cos(a), y, z + r * sin(a)]
                }
            }
            let barrel = arc(back, r, -45, 135) + arc(front, r, 135, 315)
            let hood = arc(front + 0.09, r + 0.03, -12, 135) + arc(back + 0.06, r + 0.03, 135, -12)
            shapes = cylinder([x, 0.55, 0], height: 0.04, bottom: 0.18, top: 0.18)
                + cylinder([x, 0.55, 0.04], height: 0.42, bottom: 0.035, top: 0.035)
                + [Shape(points: barrel, strength: 0.8),
                   Shape(points: arc(front, r, 0, 360), strength: 0.8),
                   Shape(points: upright([x, front, z], 0.125), isSolid: false, strength: 0.45),
                   Shape(points: upright([x, front, z], 0.075), isLamp: true, strength: 0.85),
                   // The far side of the hood, back to the barrel.
                   Shape(points: arc(front + 0.09, r + 0.03, 135, 172) + [arc(front, r, 172, 172)[0]], isClosed: false, isSolid: false, strength: 0.8),
                   Shape(points: hood, strength: 0.8)]
            light = ([x, front, z], 0.7)
        case "door.left.hand.closed":
            // In its frame, on a step. The light is the lock.
            shapes = box([0.18, 0.5, 0], [0.86, 0.42, 0.06]) + box([0.3, 0.5, 0.06], [0.62, 0.12, 1.02])
                + [Shape(points: front(0.36, 0.86, 0.06, 1.02), strength: 0.8),
                   Shape(points: front(0.43, 0.79, 0.62, 0.94), isSolid: false, strength: 0.45), Shape(points: front(0.43, 0.7, 0.16, 0.48), isSolid: false, strength: 0.45),
                   Shape(points: front(0.765, 0.825, 0.47, 0.58), isLamp: true, strength: 0.9), line([0.795, 0.65, 0.42], [0.7, 0.65, 0.42], 0.9)]
            light = ([0.795, 0.62, 0.52], 0.7)
        case "door.french.closed":
            shapes = box([0, 0.5, 0], [1.2, 0.42, 0.06]) + box([0.08, 0.5, 0.06], [1.04, 0.12, 1.0])
                + [(0.14, 0.6), (0.6, 1.06)].flatMap { from, to -> [Shape] in
                    let a = from + 0.07, b = to - 0.07
                    return [Shape(points: front(from, to, 0.06, 1.0), strength: 0.8),
                            Shape(points: front(a, b, 0.2, 0.92), isLamp: true, lampPower: 0.16, strength: 0.6),
                            line([(a + b) / 2, 0.62, 0.2], [(a + b) / 2, 0.62, 0.92], 0.4)]
                        + [0.44, 0.68].map { line([a, 0.62, $0], [b, 0.62, $0], 0.4) }
                }
                + [0.57, 0.63].map { line([$0, 0.65, 0.46], [$0, 0.65, 0.62], 0.95) }
            light = ([0.6, 0.62, 0.56], 1.0)
        case "window.vertical.closed":
            // Two sashes, one over the other, and its sill.
            shapes = box([0.12, 0.5, 0.1], [0.96, 0.24, 0.07]) + box([0.18, 0.5, 0.17], [0.84, 0.12, 0.92])
                + [(0.24, 0.6), (0.66, 1.02)].flatMap { low, high -> [Shape] in
                    [Shape(points: front(0.25, 0.95, low, high), isLamp: true, lampPower: 0.16, strength: 0.7), line([0.6, 0.62, low], [0.6, 0.62, high], 0.4)]
                }
                + [line([0.54, 0.64, 0.63], [0.66, 0.64, 0.63], 0.95)]
            light = ([0.6, 0.62, 0.62], 1.0)
        case "door.garage.closed":
            shapes = box([0, 0.5, 0], [1.24, 0.12, 0.88])
                + [Shape(points: front(0.08, 1.16, 0, 0.8), strength: 0.8)]
                + [0.2, 0.4, 0.6].map { line([0.08, 0.62, $0], [1.16, 0.62, $0], 0.45) }
                + (0..<4).map { index in
                    let from = 0.13 + Double(index) * 0.26
                    return Shape(points: front(from, from + 0.2, 0.65, 0.75), isLamp: true, lampPower: 0.4, strength: 0.7)
                }
            light = ([0.62, 0.62, 0.68], 0.95)
        case "pedestrian.gate.closed":
            shapes = box([0.06, 0.5, 0], [0.14, 0.14, 0.92]) + cylinder([0.13, 0.57, 0.92], height: 0.13, bottom: 0.045, top: 0.045, isLamp: true)
                + [Shape(points: front(0.24, 0.96, 0.05, 0.84), strength: 0.8)]
                + (1..<7).map { line([0.24 + 0.72 * Double($0) / 7, 0.62, 0.05], [0.24 + 0.72 * Double($0) / 7, 0.62, 0.84], 0.4) }
                + [Shape(points: front(0.24, 0.96, 0.16, 0.24), strength: 0.7), Shape(points: front(0.24, 0.96, 0.66, 0.74), strength: 0.7),
                   Shape(points: upright([0.88, 0.64, 0.45], 0.035), strength: 0.95)]
                + box([1.0, 0.5, 0], [0.14, 0.14, 0.92]) + cylinder([1.07, 0.57, 0.92], height: 0.13, bottom: 0.045, top: 0.045, isLamp: true)
            light = ([0.6, 0.57, 0.9], 0.95)
        case "lightbulb.fill" where device.id == "floorlamp":
            shapes = cylinder([0.6, 0.6, 0], height: 0.03, bottom: 0.15, top: 0.15)
                + [line([0.6, 0.6, 0.03], [0.6, 0.6, 0.86], 0.75)]
                + cylinder([0.6, 0.6, 0.8], height: 0.26, bottom: 0.21, top: 0.14, isLamp: true)
            light = ([0.6, 0.6, 0.85], 0.85)
        default:
            // Its neck goes up, over and down into the shade, side on to you.
            let across = { (d: Double, z: Double) -> SIMD3<Double> in [0.5 + d * 0.707, 0.7 - d * 0.707, z] }
            let bend = 0.17
            let neck = [across(0, 0.04)] + (0...14).map { i -> SIMD3<Double> in
                let a = .pi * (1 - Double(i) / 14)
                return across(bend + bend * cos(a), 0.68 + bend * sin(a))
            } + [across(bend * 2, 0.62)]
            shapes = cylinder(across(0, 0), height: 0.04, bottom: 0.15, top: 0.15)
                + [Shape(points: neck, isClosed: false, isSolid: false, strength: 0.8)]
                + cylinder(across(bend * 2, 0.42), height: 0.2, bottom: 0.17, top: 0.06, isLamp: true)
            light = (across(bend * 2, 0.42), 0.8)
        }
        var item = Item(shapes: shapes, device: 0, light: light)
        // Large on the screen, so it's lit from inside rather than solid white.
        for index in item.shapes.indices { item.shapes[index].lampPower = min(item.shapes[index].lampPower, 0.55) }
        return LineScene(size: [1.3, 1.3, 1.0], deviceCount: 1, items: [item], step: 0.06)
    }

    /// A rectangle on the front of a door or a window.
    private static func front(_ x0: Double, _ x1: Double, _ z0: Double, _ z1: Double) -> [SIMD3<Double>] {
        [[x0, 0.62, z0], [x1, 0.62, z0], [x1, 0.62, z1], [x0, 0.62, z1]]
    }

    /// Adds points along the long edges, so they can bend on the way to the orb.
    private static func bendable(_ item: Item, step: Double) -> Item {
        var item = item
        for index in item.shapes.indices {
            let shape = item.shapes[index]
            let ends = shape.isClosed ? shape.points + [shape.points[0]] : shape.points
            var points: [SIMD3<Double>] = []
            for (from, to) in zip(ends, ends.dropFirst()) {
                let d = to - from
                let steps = max(1, Int(((d.x * d.x + d.y * d.y + d.z * d.z).squareRoot() / step).rounded(.up)))
                points += (0..<steps).map { from + d * (Double($0) / Double(steps)) }
            }
            if !shape.isClosed { points.append(ends[ends.count - 1]) }
            item.shapes[index].points = points
        }
        return item
    }

    // MARK: Walls and floor

    private static var shell: Item {
        let s = roomSize, t = 0.16, b = -0.26
        var shapes = [
            // Floor, then the two walls.
            Shape(points: [[0, 0, 0], [s.x, 0, 0], [s.x, s.y, 0], [0, s.y, 0]], strength: 0.8),
            Shape(points: [[0, 0, 0], [0, s.y, 0], [0, s.y, s.z], [0, 0, s.z]], strength: 0.8),
            Shape(points: [[0, 0, 0], [s.x, 0, 0], [s.x, 0, s.z], [0, 0, s.z]], strength: 0.8),
            // Their thickness, along the top and down the open ends.
            Shape(points: [[0, s.y, s.z], [0, 0, s.z], [s.x, 0, s.z], [s.x, -t, s.z], [-t, -t, s.z], [-t, s.y, s.z]], strength: 0.8),
            Shape(points: [[0, s.y, s.z], [-t, s.y, s.z], [-t, s.y, b], [0, s.y, b]], strength: 0.8),
            Shape(points: [[s.x, 0, s.z], [s.x, -t, s.z], [s.x, -t, b], [s.x, 0, b]], strength: 0.8),
            // The edge of the floor.
            Shape(points: [[0, s.y, 0], [s.x, s.y, 0], [s.x, s.y, b], [0, s.y, b]], strength: 0.8),
            Shape(points: [[s.x, 0, 0], [s.x, s.y, 0], [s.x, s.y, b], [s.x, 0, b]], strength: 0.8),
        ]
        // Floorboards.
        for y in stride(from: 0.52, to: s.y, by: 0.52) {
            shapes.append(Shape(points: [[0, y, 0], [s.x, y, 0]], isClosed: false, isSolid: false, strength: 0.13))
        }
        return Item(shapes: shapes)
    }

    private static var windows: Item {
        var shapes: [Shape] = []
        for (from, to) in [(0.75, 1.65), (3.35, 4.35)] {
            shapes.append(Shape(points: leftWall(from, to, 1.05, 2.55)))
            shapes.append(Shape(points: leftWall(from + 0.07, to - 0.07, 1.12, 2.48), strength: 0.4))
            let middle = (from + to) / 2
            shapes.append(line([0, middle, 1.12], [0, middle, 2.48], 0.4))
            shapes.append(line([0, from + 0.07, 1.8], [0, to - 0.07, 1.8], 0.4))
        }
        // A blind half down on one.
        for z in stride(from: 2.12, through: 2.48, by: 0.09) { shapes.append(line([0.03, 0.8, z], [0.03, 1.6, z], 0.45)) }
        return Item(shapes: shapes)
    }

    private static var pictures: Item {
        Item(shapes: [
            Shape(points: rightWall(0.75, 1.15, 1.75, 2.35)),
            Shape(points: rightWall(1.35, 1.75, 1.6, 2.2)),
            Shape(points: rightWall(1.95, 2.35, 1.45, 2.05)),
        ])
    }

    private static var rug: Item {
        Item(shapes: [
            Shape(points: [[3.3, 1.75, 0], [6.0, 1.75, 0], [6.0, 4.6, 0], [3.3, 4.6, 0]], strength: 0.45),
        ])
    }

    // MARK: Devices

    private static var wallLights: Item {
        var shapes: [Shape] = []
        for x in [3.15, 5.75] {
            shapes.append(line([x, 0, 2.62], [x, 0.16, 2.62], 0.7))
            shapes += cylinder([x, 0.2, 2.36], height: 0.26, bottom: 0.13, top: 0.07, isLamp: true)
        }
        return Item(shapes: shapes, device: 0, light: ([4.45, 0, 2.2], 2.1))
    }

    private static var television: Item {
        Item(shapes: [
            Shape(points: [[3.6, 0.08, 1.12], [5.35, 0.08, 1.12], [5.35, 0.08, 2.1], [3.6, 0.08, 2.1]], isLamp: true, lampPower: 0.3, strength: 0.8),
            Shape(points: [[5.35, 0, 1.12], [5.35, 0.08, 1.12], [5.35, 0.08, 2.1], [5.35, 0, 2.1]], strength: 0.8),
        ], device: 3, light: ([4.5, 0.4, 1.5], 2.0))
    }

    private static var thermostat: Item {
        let dial = (0..<24).map { i -> SIMD3<Double> in
            let a = Double(i) / 24 * 2 * .pi
            return [2.72 + 0.11 * cos(a), 0.02, 1.5 + 0.11 * sin(a)]
        }
        return Item(shapes: [Shape(points: dial, isLamp: true, strength: 0.8)], device: 4, light: ([2.72, 0, 1.5], 0.9))
    }

    private static var deskLamp: Item {
        Item(shapes: cylinder([0.32, 1.2, 0.98], height: 0.04, bottom: 0.11, top: 0.11) + [
            Shape(points: [[0.32, 1.2, 1.02], [0.24, 1.2, 1.38], [0.5, 1.32, 1.62]], isClosed: false, isSolid: false, strength: 0.75),
        ] + cylinder([0.56, 1.35, 1.46], height: 0.17, bottom: 0.15, top: 0.06, isLamp: true),
             device: 1, light: ([0.56, 1.35, 1.35], 1.35))
    }

    private static var floorLamp: Item {
        Item(shapes: cylinder([2.95, 4.75, 0], height: 0.04, bottom: 0.19, top: 0.19) + [
            line([2.95, 4.75, 0.04], [2.95, 4.75, 1.6], 0.75),
        ] + cylinder([2.95, 4.75, 1.42], height: 0.36, bottom: 0.27, top: 0.17, isLamp: true),
             device: 2, light: ([2.95, 4.75, 1.45], 1.9))
    }

    private static var speaker: Item {
        Item(shapes: box([5.02, 0.12, 0.66], [0.26, 0.24, 0.36], isLamp: true) + [
            Shape(points: (0..<20).map { i -> SIMD3<Double> in
                let a = Double(i) / 20 * 2 * .pi
                return [5.15 + 0.08 * cos(a), 0.36, 0.84 + 0.08 * sin(a)]
            }, isSolid: false, strength: 0.7),
        ], device: 5, light: ([5.15, 0.3, 0.85], 1.0))
    }

    // MARK: Furniture

    private static var desk: Item {
        let legs = [[0.12, 2.55], [0.86, 2.55], [0.86, 0.95]].map { cylinderLeg($0[0], $0[1], 0.92) }
        return Item(shapes: legs + box([0.05, 0.85, 0.92], [0.88, 1.8, 0.06])
            // An open laptop.
            + [Shape(points: [[0.35, 1.75, 0.99], [0.68, 1.75, 0.99], [0.68, 2.2, 0.99], [0.35, 2.2, 0.99]]),
               Shape(points: [[0.35, 1.75, 0.99], [0.35, 2.2, 0.99], [0.24, 2.2, 1.29], [0.24, 1.75, 1.29]])])
    }

    private static var chair: Item {
        let legs = [[1.2, 1.35], [1.72, 1.35], [1.2, 1.87], [1.72, 1.87]].map { cylinderLeg($0[0], $0[1], 0.46) }
        return Item(shapes: legs
            + box([1.16, 1.31, 0.46], [0.6, 0.6, 0.07])
            + cushion(x: 1.68...1.76, y: 1.31...1.91, z: 0.6...1.1, facing: .x, corner: 0.13, soft: 0.02))
    }

    private static var console: Item {
        Item(shapes: box([3.35, 0.05, 0.08], [2.2, 0.5, 0.56]) + [
            line([4.1, 0.55, 0.08], [4.1, 0.55, 0.64], 0.45), line([4.83, 0.55, 0.08], [4.83, 0.55, 0.64], 0.45),
            line([3.35, 0.55, 0.36], [4.83, 0.55, 0.36], 0.45),
            line([3.45, 0.5, 0.08], [3.45, 0.5, 0]), line([5.45, 0.5, 0.08], [5.45, 0.5, 0]),
        ])
    }

    private static var table: Item {
        Item(shapes: cylinder([4.95, 3.15, 0], height: 0.34, bottom: 0.2, top: 0.2)
            + cylinder([4.95, 3.15, 0.34], height: 0.07, bottom: 0.56, top: 0.56))
    }

    /// A two-seat sofa with its back to the desk, looking across the rug.
    /// Built the way a real one is: feet, frame, seats, then the back cushions.
    private static var sofa: Item {
        let back = 2.8, front = 3.86, far = 1.95, near = 4.35
        let arm = 0.27, floor = 0.11, seat = 0.45, middle = (far + near) / 2
        let inside = (far + arm)...(near - arm)
        let seats = [inside.lowerBound...middle, middle...inside.upperBound]
        let feet = [[front - 0.12, far + 0.12], [front - 0.12, near - 0.12], [back + 0.12, near - 0.12]]
        var shapes = feet.flatMap { cylinder([$0[0], $0[1], 0], height: floor + 0.02, bottom: 0.03, top: 0.045) }
        shapes += cushion(x: back...front, y: far...(far + arm), z: floor...0.63, facing: .y, corner: 0.15, soft: 0.07)
        shapes += cushion(x: back...(back + 0.26), y: inside, z: floor...0.86, facing: .x, corner: 0.12, soft: 0.06)
        shapes += cushion(x: (back + 0.2)...(front - 0.05), y: inside, z: floor...0.27, facing: .x, corner: 0.02, soft: 0.01)
        for side in seats {
            shapes += cushion(x: (back + 0.24)...(front + 0.03), y: side, z: 0.26...seat, facing: .z, corner: 0.12, soft: 0.06)
        }
        for side in seats {
            shapes += cushion(x: (back + 0.24)...(back + 0.48), y: side, z: seat...0.92, facing: .x, corner: 0.13, soft: 0.07)
        }
        shapes += cushion(x: back...front, y: (near - arm)...near, z: floor...0.63, facing: .y, corner: 0.15, soft: 0.07)
        return Item(shapes: shapes)
    }

    static func plant(x: Double, y: Double, size k: Double, isOutside: Bool = false) -> Item {
        let rim = 0.38 * k
        var shapes = cylinder([x, y, 0], height: rim, bottom: 0.15 * k, top: 0.21 * k)
        for i in 0..<9 {
            let a = Double(i) * 2.4 + 0.4
            let reach = (0.32 + 0.09 * Double(i % 3)) * k, tall = (0.62 + 0.17 * Double((i * 2) % 4)) * k
            var near: [SIMD3<Double>] = [], far: [SIMD3<Double>] = []
            for step in 0...8 {
                let s = Double(step) / 8
                let middle = SIMD3(x + cos(a) * reach * s, y + sin(a) * reach * s, rim + tall * (1.5 * s - 0.62 * s * s))
                let wide = 0.085 * k * sin(.pi * pow(s, 0.8))
                near.append(middle + SIMD3(-sin(a) * wide, cos(a) * wide, 0))
                far.append(middle - SIMD3(-sin(a) * wide, cos(a) * wide, 0))
            }
            shapes.append(Shape(points: near + far.reversed(), strength: 0.6))
        }
        return Item(shapes: shapes, bendsAbove: isOutside ? rim : nil)
    }

    // MARK: Building blocks

    static func line(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ strength: Double = 0.62) -> Shape {
        Shape(points: [a, b], isClosed: false, isSolid: false, strength: strength)
    }

    private static func cylinderLeg(_ x: Double, _ y: Double, _ height: Double) -> Shape {
        line([x, y, 0], [x, y, height], 0.7)
    }

    static func leftWall(_ y0: Double, _ y1: Double, _ z0: Double, _ z1: Double) -> [SIMD3<Double>] {
        [[0, y0, z0], [0, y1, z0], [0, y1, z1], [0, y0, z1]]
    }

    static func rightWall(_ x0: Double, _ x1: Double, _ z0: Double, _ z1: Double) -> [SIMD3<Double>] {
        [[x0, 0, z0], [x1, 0, z0], [x1, 0, z1], [x0, 0, z1]]
    }

    /// The near half of a ring round something upright.
    static func band(_ at: SIMD3<Double>, radius r: Double, z: Double) -> Shape {
        Shape(points: (0...16).map { i in
            let a = -Double.pi / 4 + Double(i) / 16 * .pi
            return [at.x + r * cos(a), at.y + r * sin(a), z]
        }, isClosed: false, isSolid: false, strength: 0.4)
    }

    /// A circle on a wall, or on the front of something.
    static func upright(_ c: SIMD3<Double>, _ r: Double) -> [SIMD3<Double>] {
        (0..<28).map { i in
            let a = Double(i) / 28 * 2 * .pi
            return [c.x + r * cos(a), c.y, c.z + r * sin(a)]
        }
    }

    static func circle(_ c: SIMD3<Double>, _ r: Double) -> [SIMD3<Double>] {
        (0..<32).map { i in
            let a = Double(i) / 32 * 2 * .pi
            return [c.x + r * cos(a), c.y + r * sin(a), c.z]
        }
    }

    /// The three sides you can see: the top, and the two facing the open corner.
    static func box(_ o: SIMD3<Double>, _ d: SIMD3<Double>, isLamp: Bool = false) -> [Shape] {
        let x = o.x + d.x, y = o.y + d.y, z = o.z + d.z
        return [
            Shape(points: [[o.x, o.y, z], [x, o.y, z], [x, y, z], [o.x, y, z]], isLamp: isLamp, strength: 0.75),
            Shape(points: [[o.x, y, o.z], [x, y, o.z], [x, y, z], [o.x, y, z]], isLamp: isLamp, strength: 0.75),
            Shape(points: [[x, o.y, o.z], [x, y, o.z], [x, y, z], [x, o.y, z]], isLamp: isLamp, strength: 0.75),
        ]
    }

    private enum Axis { case x, y, z }

    /// A padded block. The side it's `facing` has rounded corners, and its rim
    /// rolls over by `soft`. Drawn as its outline and the seam round that side.
    private static func cushion(x: ClosedRange<Double>, y: ClosedRange<Double>, z: ClosedRange<Double>,
                                facing: Axis, corner: Double, soft: Double) -> [Shape] {
        let (u, v, depth) = switch facing {
        case .x: (y, z, x)
        case .y: (x, z, y)
        case .z: (x, y, z)
        }
        func ring(inset: Double, at d: Double) -> [SIMD3<Double>] {
            let r = max(corner - inset, 0.004)
            let corners = [(u.upperBound, v.upperBound, 0.0), (u.lowerBound, v.upperBound, 90.0),
                           (u.lowerBound, v.lowerBound, 180.0), (u.upperBound, v.lowerBound, 270.0)]
            return corners.flatMap { cu, cv, from in
                (0...6).map { i -> SIMD3<Double> in
                    let a = (from + 15 * Double(i)) * .pi / 180
                    let a0 = cu + (cu == u.upperBound ? -1 : 1) * (inset + r) + r * cos(a)
                    let a1 = cv + (cv == v.upperBound ? -1 : 1) * (inset + r) + r * sin(a)
                    return switch facing {
                    case .x: [d, a0, a1]
                    case .y: [a0, d, a1]
                    case .z: [a0, a1, d]
                    }
                }
            }
        }
        // The rim rolls over in a few steps, front and back.
        let rims = (0...3).flatMap { i -> [SIMD3<Double>] in
            let a = Double(i) * 30 * .pi / 180
            let inset = soft * (1 - cos(a)), sunk = soft * (1 - sin(a))
            return ring(inset: inset, at: depth.upperBound - sunk) + ring(inset: inset, at: depth.lowerBound + sunk)
        }
        return [
            Shape(points: outline(rims), strength: 0.8),
            Shape(points: ring(inset: soft * 0.6, at: depth.upperBound - soft * 0.1), isSolid: false, strength: 0.5),
        ]
    }

    /// The points of a solid that make its edge, as seen from the open corner.
    private static func outline(_ points: [SIMD3<Double>]) -> [SIMD3<Double>] {
        let flat = points
            .map { (x: ($0.x - $0.y) * 0.866, y: ($0.x + $0.y) * 0.5 - $0.z, point: $0) }
            .sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        func half(_ line: [(x: Double, y: Double, point: SIMD3<Double>)]) -> [SIMD3<Double>] {
            var edge: [(x: Double, y: Double, point: SIMD3<Double>)] = []
            for next in line {
                while edge.count > 1 {
                    let a = edge[edge.count - 2], b = edge[edge.count - 1]
                    guard (b.x - a.x) * (next.y - a.y) - (b.y - a.y) * (next.x - a.x) <= 0 else { break }
                    edge.removeLast()
                }
                edge.append(next)
            }
            return edge.dropLast().map(\.point)
        }
        return half(flat) + half(flat.reversed())
    }

    /// Its near side and its top. `at` is the middle of its foot.
    static func cylinder(_ at: SIMD3<Double>, height: Double, bottom: Double, top: Double, isLamp: Bool = false) -> [Shape] {
        // The near half of a circle, from one edge of what you can see to the other.
        func near(_ r: Double, _ z: Double) -> [SIMD3<Double>] {
            (0...16).map { i in
                let a = -Double.pi / 4 + Double(i) / 16 * .pi
                return [at.x + r * cos(a), at.y + r * sin(a), z]
            }
        }
        return [
            Shape(points: near(bottom, at.z) + near(top, at.z + height).reversed(), isLamp: isLamp, strength: 0.75),
            Shape(points: circle([at.x, at.y, at.z + height], top), isLamp: isLamp, strength: 0.75),
        ]
    }
}

#Preview {
    GeometryReader { geo in
        LineArt(scene: .room, lift: 0, orb: CGPoint(x: geo.size.width / 2, y: geo.size.height - 120),
                 rest: CGPoint(x: geo.size.width / 2, y: geo.size.height - 120),
                 middle: CGPoint(x: geo.size.width / 2, y: geo.size.height / 2), width: geo.size.width - 40)
    }
    .background(.black)
}
