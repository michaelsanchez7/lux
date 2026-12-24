import SwiftUI

/// The home from above with its roof off, in the same white lines as
/// everything else that's drawn. Its rooms light up and dim one after another,
/// or say which ones have something on.
struct FloorPlan: View {
    var width: CGFloat
    var middle: CGPoint
    /// One for each of `rooms`. Nil and they take turns.
    var lights: [Bool]?

    var body: some View {
        LineArt(scene: Self.scene, lift: 0, orb: middle, rest: middle, middle: Self.centred(middle, width: width), width: width, lights: lights, isStill: lights != nil)
    }

    /// Where on the screen a point of it is drawn.
    static func place(of point: SIMD3<Double>, width: CGFloat, middle: CGPoint) -> CGPoint {
        LineCamera(size: size, width: width, middle: centred(middle, width: width), yaw: 0).point(point)
    }

    /// It isn't a rectangle: there's nothing at its near left corner. So its
    /// middle is a little to the left of the one it's drawn around.
    private static func centred(_ middle: CGPoint, width: CGFloat) -> CGPoint {
        CGPoint(x: middle.x - 0.7 * width / (size.x + size.y), y: middle.y)
    }

    struct Place {
        var id: Room.ID
        var name: String
        var x: ClosedRange<Double>
        var y: ClosedRange<Double>
        var centre: SIMD3<Double> { [(x.lowerBound + x.upperBound) / 2, (y.lowerBound + y.upperBound) / 2, 0] }
        /// The middle of what can be seen of its floor, over the wall in front.
        var label: SIMD3<Double> { centre + [0, 0, 0.4] }
    }

    /// In rough metres, to the middle of the walls, from the back corner out.
    static let rooms = [
        Place(id: "bedroom", name: "Bedroom", x: 0...4, y: 0...3.8),
        Place(id: "bathroom", name: "Bathroom", x: 4...7.4, y: 0...3.8),
        Place(id: "kitchen", name: "Kitchen", x: 7.4...11, y: 0...3.8),
        Place(id: "office", name: "Office", x: 0...4, y: 3.8...7.4),
        Place(id: "entry", name: "Entry", x: 4...7.4, y: 3.8...7.4),
        Place(id: "living", name: "Living room", x: 7.4...11, y: 3.8...8.8),
    ]
    /// Where the living room is, for going into it.
    static let living = rooms[5].centre
    static let size = SIMD3<Double>(11, 8.8, 0.8)

    private static let tall = 0.8, thick = 0.2

    /// The walls, along their middles, with gaps for the doors.
    private static let walls: [(from: SIMD2<Double>, to: SIMD2<Double>)] = [
        // Round the outside. The front door is in the entry.
        ([0, 0], [11, 0]), ([0, 0], [0, 7.4]), ([11, 0], [11, 8.8]), ([7.4, 8.8], [11, 8.8]),
        ([0, 7.4], [4.9, 7.4]), ([5.95, 7.4], [7.4, 7.4]),
        // Between the bedroom, the bathroom and the kitchen.
        ([4, 0], [4, 1.3]), ([4, 2.3], [4, 4.6]), ([7.4, 0], [7.4, 4.5]),
        // In front of them. The kitchen is open to the living room.
        ([0, 3.8], [5, 3.8]), ([5.95, 3.8], [7.7, 3.8]), ([10.2, 3.8], [11, 3.8]),
        // On either side of the entry, which is open to the living room too.
        ([4, 5.6], [4, 7.4]), ([7.4, 6.5], [7.4, 8.8]),
    ]

    /// Where each door hangs, which way it runs when it's shut, and open.
    private static let doors: [(hinge: SIMD2<Double>, shut: SIMD2<Double>, open: SIMD2<Double>)] = [
        ([4.9, 7.4], [1.05, 0], [0, -1.05]),
        ([4, 1.3], [0, 1], [-1, 0]),
        ([5, 3.8], [0.95, 0], [0, -0.95]),
        ([4, 4.6], [0, 1], [-1, 0]),
    ]

    /// One side of a wall, facing one of the two ways you can see from here.
    private struct Side {
        var from: SIMD2<Double>, to: SIMD2<Double>
        var facesY: Bool

        /// How far across the screen it goes.
        private var across: ClosedRange<Double> { min(from.x - from.y, to.x - to.y)...max(from.x - from.y, to.x - to.y) }

        /// It's all on the far side of the other one, which can cover it.
        func isBehind(_ other: Side) -> Bool {
            guard min(across.upperBound, other.across.upperBound) - max(across.lowerBound, other.across.lowerBound) > 0.001 else { return false }
            return other.facesY ? max(from.y, to.y) <= other.from.y + 0.001 : max(from.x, to.x) <= other.from.x + 0.001
        }
    }

    static let scene: LineScene = {
        typealias Shape = LineScene.Shape
        let half = thick / 2
        // Every wall as one shape, so there are no seams where they meet.
        let whole = walls.map { wall in
            CGPath(rect: CGRect(x: min(wall.from.x, wall.to.x) - half, y: min(wall.from.y, wall.to.y) - half,
                                width: abs(wall.to.x - wall.from.x) + thick, height: abs(wall.to.y - wall.from.y) + thick), transform: nil)
        }.reduce(CGMutablePath() as CGPath) { $0.union($1) }

        var items: [LineScene.Item] = []
        // The floors, with the light in them.
        for (index, room) in rooms.enumerated() {
            let x0 = room.x.lowerBound + half, x1 = room.x.upperBound - half, y0 = room.y.lowerBound + half, y1 = room.y.upperBound - half
            items.append(.init(shapes: [Shape(points: [[x0, y0, 0], [x1, y0, 0], [x1, y1, 0], [x0, y1, 0]], isSolid: false, isLamp: true, lampPower: 0.09, strength: 0)],
                               device: index, light: (room.centre + [0, 0, 0.3], 2.8), keepsLight: true))
        }
        // The way each door swings.
        for door in doors {
            let arc = (0...10).map { step -> SIMD3<Double> in
                let turn = Double(step) / 10 * .pi / 2
                let at = door.hinge + door.shut * cos(turn) + door.open * sin(turn)
                return [at.x, at.y, 0]
            }
            let hinge = SIMD3(door.hinge.x, door.hinge.y, 0)
            items.append(.init(shapes: [Shape(points: arc, isClosed: false, isSolid: false, strength: 0.28), LineScene.line(hinge, arc[10], 0.5)]))
        }
        // The sides of the walls that can be seen.
        let loops = whole.loops
        var sides: [Side] = []
        for loop in loops {
            for (a, b) in zip(loop, loop.dropFirst() + [loop[0]]) {
                let middle = (a + b) / 2
                let out: SIMD2<Double> = abs(a.y - b.y) < 0.001 ? [0, 0.01] : [0.01, 0]
                guard !whole.contains(CGPoint(x: middle.x + out.x, y: middle.y + out.y)) else { continue }
                sides.append(Side(from: a, to: b, facesY: out.y > 0))
            }
        }
        // Whatever is behind another goes first.
        while !sides.isEmpty {
            let next = sides.firstIndex { side in !sides.contains { $0.isBehind(side) && !side.isBehind($0) } } ?? 0
            let side = sides.remove(at: next), a = side.from, b = side.to
            items.append(.init(shapes: [Shape(points: [[a.x, a.y, 0], [b.x, b.y, 0], [b.x, b.y, tall], [a.x, a.y, tall]], strength: 0.5)]))
        }
        // Their tops hide everything under them.
        items.append(.init(shapes: walls.map { wall in
            let x0 = min(wall.from.x, wall.to.x) - half, x1 = max(wall.from.x, wall.to.x) + half
            let y0 = min(wall.from.y, wall.to.y) - half, y1 = max(wall.from.y, wall.to.y) + half
            return Shape(points: [[x0, y0, tall], [x1, y0, tall], [x1, y1, tall], [x0, y1, tall]], strength: 0)
        } + loops.map { Shape(points: $0.map { [$0.x, $0.y, tall] }, isSolid: false, strength: 0.85) }))

        var scene = LineScene(size: size, deviceCount: rooms.count, items: items)
        scene.labels = rooms.enumerated().map { .init(text: $1.name, at: $1.label, device: $0) }
        return scene
    }()
}

private extension CGPath {
    /// The corners of each closed line in it, without the ones that aren't corners.
    var loops: [[SIMD2<Double>]] {
        var all: [[SIMD2<Double>]] = [], loop: [SIMD2<Double>] = []
        applyWithBlock { element in
            let point = element.pointee.points
            switch element.pointee.type {
            case .moveToPoint: loop = [[point[0].x, point[0].y]]
            case .addLineToPoint: loop.append([point[0].x, point[0].y])
            case .closeSubpath: all.append(loop); loop = []
            default: break
            }
        }
        func far(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Bool { abs(a.x - b.x) + abs(a.y - b.y) > 0.001 }
        return all.map { loop in
            var points: [SIMD2<Double>] = []
            for point in loop where points.last.map({ far($0, point) }) ?? true { points.append(point) }
            if points.count > 1, !far(points[0], points[points.count - 1]) { points.removeLast() }
            return points.indices.filter { index in
                let a = points[(index + points.count - 1) % points.count], b = points[index], c = points[(index + 1) % points.count]
                return abs((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)) > 0.0001
            }.map { points[$0] }
        }.filter { $0.count > 2 }
    }
}

#Preview {
    GeometryReader { geo in
        FloorPlan(width: geo.size.width * 0.9, middle: CGPoint(x: geo.size.width / 2, y: geo.size.height / 2))
    }
    .background(.black)
}
