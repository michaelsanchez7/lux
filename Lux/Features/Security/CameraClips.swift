import Foundation

/// Someone or something a camera noticed, that can be played again.
enum Visitor {
    case cat, fox, duck
    /// Stopped on the street, with your own car in the drive or out.
    case car, van
    /// At the front door.
    case leaving, home, caller, package
    case carOut, carIn
    case gardener, gardenerOut, passerby
    case cover, leaves

    /// The part of the clip that shows it best, for when it isn't playing.
    var still: Double {
        switch self {
        case .leaving: 0.32
        case .home, .carIn: 0.62
        case .carOut: 0.36
        case .package: 0.4
        case .gardener, .cover: 0.55
        case .gardenerOut: 0.45
        default: 0.5
        }
    }
}

extension CameraView {
    /// One moment of a clip.
    struct Moment {
        var scene: LineScene
        /// Whoever is there, on top of it.
        var guest: LineScene?
        var strength = 1.0
        /// How far along the wall the lights of a car are.
        var car: CGFloat?
    }

    /// Seconds from the start of a clip to its end.
    static let clipLength = 7.0

    /// `t` goes from 0 to 1. Everyone comes into the picture, does what they
    /// came for, and goes again.
    func moment(_ t: Double, of visitor: Visitor) -> Moment {
        let there = ease(0, 0.08, t) * (1 - ease(0.92, 1, t))
        func walker(_ route: Route, hasHat: Bool = false, hasPackage: Bool = false, isBehind: Bool = false) -> LineScene {
            let (place, stride) = route.at(t)
            return .person(at: place, step: t * Self.clipLength * 5.6, stride: stride, hasHat: hasHat, hasPackage: hasPackage, isBehind: isBehind, in: scene)
        }

        switch (self, visitor) {
        case (.porch, .cat):
            return Moment(scene: scene, guest: .cat(at: [2.36, 0.42, 0.16], in: scene), strength: there)
        case (.gate, .cat):
            return Moment(scene: scene, guest: .cat(at: [2.12, 1.4, 0], in: scene), strength: there)
        case (.driveway, .fox):
            // It trots, so it goes up and down a little.
            let at = mix([5.7, 0.65, 0], [3.5, 2.85, 0], t)
            return Moment(scene: scene, guest: .fox(at: at + [0, 0, 0.022 * abs(sin(t * Self.clipLength * 5))], in: scene), strength: there)
        case (.pool, .duck):
            // Down out of the sky, and then it swims.
            let fall = 1 - ease(0, 0.24, t)
            return Moment(scene: scene, guest: .duck(at: mix([3.95, 1.9, -0.16], [2.65, 3.2, -0.16], t) + [0.5 * fall, -0.5 * fall, 1.5 * fall], in: scene), strength: there)

        case (.porch, .leaving):
            let route = Route([(0.06, [2.1, 0.5, 0.16]), (0.16, [2.1, 0.62, 0.16]), (0.24, [2.1, 0.95, 0]), (1, [2.1, 3.7, 0])])
            return Moment(scene: .porchBefore, guest: walker(route), strength: there)
        case (.porch, .home):
            let route = Route([(0, [2.1, 3.7, 0]), (0.72, [2.1, 0.95, 0]), (0.8, [2.1, 0.62, 0.16]), (0.88, [2.1, 0.5, 0.16])])
            return Moment(scene: .porchBefore, guest: walker(route), strength: there)
        case (.porch, .caller):
            let route = Route([(0, [2.1, 2.7, 0]), (0.3, [2.1, 0.95, 0]), (0.36, [2.1, 0.55, 0.16]), (0.64, [2.1, 0.55, 0.16]), (0.7, [2.1, 0.95, 0]), (1, [2.1, 2.7, 0])])
            return Moment(scene: .porchBefore, guest: walker(route), strength: there)
        case (.porch, .package):
            let route = Route([(0, [1.9, 2.7, 0]), (0.36, [1.9, 0.95, 0]), (0.6, [1.9, 0.95, 0]), (1, [1.9, 2.7, 0])])
            return Moment(scene: t < 0.5 ? .porchBefore : scene, guest: walker(route, hasPackage: t < 0.5), strength: there)

        case (_, .car), (_, .van):
            // Slows down, stops, and drives on.
            let along = 0.3 * ease(0, 0.28, t) + 0.7 * ease(0.74, 1, t)
            return Moment(scene: visitor == .van ? .emptyDriveway : scene, car: along)
        case (.driveway, .carOut):
            let out = pow(ease(0.1, 1.35, t) * 1.22, 1.5)
            return Moment(scene: .emptyDriveway, guest: .car(out: 8 * out), strength: 1 - ease(0.88, 1, t))
        case (.driveway, .carIn):
            let out = pow(ease(0.1, 1.35, 1 - t) * 1.22, 1.5)
            return Moment(scene: .emptyDriveway, guest: .car(out: 8 * out), strength: ease(0, 0.12, t))

        case (.pool, .gardener):
            return Moment(scene: scene, guest: walker(Route([(0, [-0.6, 3.95, 0]), (1, [4.1, 3.95, 0])]), hasHat: true), strength: there)
        case (.pool, .cover):
            return Moment(scene: scene, guest: .poolCover(closed: 1 - ease(0.1, 0.92, t)))
        case (.pool, .leaves):
            return Moment(scene: scene, guest: .leaves(drift: t), strength: there)

        case (.gate, .gardener):
            return Moment(scene: scene, guest: walker(Route([(0, [2.1, 0.12, 0]), (1, [2.1, 3.5, 0])]), hasHat: true), strength: there)
        case (.gate, .gardenerOut):
            return Moment(scene: scene, guest: walker(Route([(0, [2.1, 3.5, 0]), (1, [2.1, 0.12, 0])]), hasHat: true), strength: there)
        case (.gate, .passerby):
            // Seen between the boards of the fence, and hidden by the posts.
            var scene = scene, figure = walker(Route([(0, [-0.4, -0.5, 0]), (1, [4.9, -0.5, 0])]), isBehind: true).items
            for item in figure.indices { for shape in figure[item].shapes.indices { figure[item].shapes[shape].strength *= 0.65 * there } }
            scene.items.insert(contentsOf: figure, at: 2)
            return Moment(scene: scene)
        default:
            return Moment(scene: scene)
        }
    }

    private func ease(_ from: Double, _ to: Double, _ x: Double) -> Double {
        let t = min(max((x - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }

    private func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> { a + (b - a) * t }
}

/// Where someone walks, and when they're where.
private struct Route {
    var points: [(time: Double, place: SIMD3<Double>)]
    init(_ points: [(time: Double, place: SIMD3<Double>)]) { self.points = points }

    /// Their place, and how far their legs swing: not at all while they stand.
    func at(_ t: Double) -> (place: SIMD3<Double>, stride: Double) {
        guard let next = points.firstIndex(where: { $0.time > t }), next > 0 else {
            return (t < points[0].time ? points[0].place : points[points.count - 1].place, 0)
        }
        let from = points[next - 1], to = points[next]
        let walks = { (a: SIMD3<Double>, b: SIMD3<Double>) in a != b }
        let place = from.place + (to.place - from.place) * ((t - from.time) / (to.time - from.time))
        guard walks(from.place, to.place) else { return (place, 0) }
        // They start and stop within a step.
        let starts = next == 1 ? t < 0.001 : !walks(points[max(next - 2, 0)].place, from.place)
        let stops = next < points.count - 1 && !walks(to.place, points[next + 1].place)
        return (place, min(starts ? (t - from.time) / 0.04 : 1, stops ? (to.time - t) / 0.04 : 1, 1))
    }
}

private extension LineScene {
    /// Somebody in a coat. They have no face, so they could be coming or going.
    static func person(at place: SIMD3<Double>, step: Double, stride: Double, hasHat: Bool, hasPackage: Bool, isBehind: Bool, in scene: LineScene) -> LineScene {
        let at = facing(place + [0, 0, 0.018 * stride * abs(cos(step))], size: 1)
        func part(_ points: [SIMD2<Double>], _ strength: Double = 0.9, isClosed: Bool = true) -> Shape {
            Shape(points: points.map(at), isClosed: isClosed, isSolid: isClosed && !isBehind, strength: strength)
        }
        let swing = 0.15 * stride * sin(step)
        let legs = [-1.0, 1.0].map { side -> Shape in
            let hip = 0.07 * side, foot = 0.08 * side + swing * side, up = 0.07 * stride * max(0, cos(step) * side)
            return part([[hip - 0.065, 0.82], [hip + 0.065, 0.82], [foot + 0.05, 0.05 + up], [foot + 0.055, up], [foot - 0.055, up], [foot - 0.05, 0.05 + up]], 0.8)
        }
        let side = smooth([[-0.05, 1.45], [-0.13, 1.425], [-0.2, 1.36], [-0.235, 1.18], [-0.25, 0.98], [-0.245, 0.84], [-0.2, 0.82]]) + [SIMD2(-0.19, 0.68)]
        let coat = side + side.reversed().map { SIMD2(-$0.x, $0.y) }
        let head = (0..<24).map { index -> SIMD2<Double> in
            let a = Double(index) / 12 * .pi
            return [0.098 * cos(a), 1.575 + 0.12 * sin(a)]
        }
        var shapes = legs + [part(coat), part([[-0.165, 1.2], [-0.185, 0.84]], 0.5, isClosed: false), part([[0.165, 1.2], [0.185, 0.84]], 0.5, isClosed: false), part(head)]
        if hasPackage {
            shapes += [part([[-0.2, 0.98], [0.2, 0.98], [0.2, 1.24], [-0.2, 1.24]]), part([[0, 1.24], [0, 1.12]], 0.6, isClosed: false)]
        }
        if hasHat {
            shapes += [part(smooth([[-0.1, 1.63], [-0.095, 1.71], [-0.05, 1.755], [0.05, 1.755], [0.095, 1.71], [0.1, 1.63]])),
                       part(smooth([[-0.21, 1.62], [-0.1, 1.65], [0.1, 1.65], [0.21, 1.62], [0.1, 1.605], [-0.1, 1.605], [-0.21, 1.62]]))]
        }
        return LineScene(size: scene.size, deviceCount: 1, items: [Item(shapes: shapes)])
    }

    /// Your car, this far from where it parks.
    static func car(out: Double) -> LineScene {
        LineScene(size: drivewaySize, deviceCount: 1, items: car(from: 1.1, to: 2.75, y: 0.95 + out))
    }

    /// The slats over the pool. It rolls away to one end.
    static func poolCover(closed: Double) -> LineScene {
        let x0 = 0.86, x1 = 4.74, y0 = 1.46, y1 = 3.44, end = x0 + (x1 - x0) * closed
        guard closed > 0.01 else { return LineScene(size: pool.size, deviceCount: 1, items: []) }
        let slats = stride(from: end - 0.24, to: x0, by: -0.24).map { line([$0, y0, 0.02], [$0, y1, 0.02], 0.35) }
        let sheet = Shape(points: [[x0, y0, 0.02], [end, y0, 0.02], [end, y1, 0.02], [x0, y1, 0.02]], strength: 0.85)
        // The roll it winds up on gets thicker.
        let roll = 0.05 + 0.09 * (1 - closed)
        return LineScene(size: pool.size, deviceCount: 1, items: [Item(shapes: [sheet] + slats + box([x0 - 0.14 - roll, y0, 0], [2 * roll, y1 - y0, 2 * roll]))])
    }

    /// A few leaves, going the way the wind does.
    static func leaves(drift: Double) -> LineScene {
        let places: [(x: Double, y: Double, turn: Double)] = [(1.3, 2.0, 0.3), (1.9, 2.75, 1.6), (2.35, 1.95, 2.4), (2.7, 2.95, 0.9), (3.15, 2.3, 2.0), (3.5, 2.8, 0.1), (1.55, 2.45, 2.9), (3.75, 2.05, 1.2)]
        let shapes = places.flatMap { place -> [Shape] in
            let turn = place.turn + 0.9 * drift, middle = SIMD3(place.x + 0.4 * drift, place.y + 0.12 * sin(drift * 5 + place.turn), -0.15)
            func at(_ p: SIMD2<Double>) -> SIMD3<Double> { middle + SIMD3(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn), 0) }
            return [Shape(points: smooth([[-0.13, 0], [-0.05, 0.062], [0.06, 0.05], [0.15, 0], [0.06, -0.05], [-0.05, -0.062], [-0.13, 0]]).map(at), strength: 0.9),
                    line(at([-0.19, 0]), at([0.1, 0]), 0.6)]
        }
        return LineScene(size: pool.size, deviceCount: 1, items: [Item(shapes: shapes, floats: true)])
    }
}
