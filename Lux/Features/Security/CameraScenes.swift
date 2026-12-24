import Foundation

/// What the cameras see, in white lines. They stand in for the picture until
/// there are real cameras.
extension LineScene {
    /// The front door from outside.
    static let porch = porch(hasPackage: true)
    /// Earlier today.
    static let porchBefore = porch(hasPackage: false)
    private static func porch(hasPackage: Bool) -> LineScene {
        let door = [
            Shape(points: rightWall(1.5, 2.7, 0.16, 2.42), strength: 0.8),
            Shape(points: rightWall(1.6, 2.6, 0.16, 2.32), strength: 0.8),
            Shape(points: rightWall(1.74, 2.46, 1.42, 2.14), strength: 0.5),
            Shape(points: rightWall(1.74, 2.46, 0.36, 1.12), strength: 0.5),
        ]
        let step = box([1.25, 0, 0], [1.7, 0.72, 0.16])
        let mat = [Shape(points: [[1.65, 0.2, 0.16], [2.55, 0.2, 0.16], [2.55, 0.58, 0.16], [1.65, 0.58, 0.16]], strength: 0.45)]
        let lock = Item(shapes: [Shape(points: upright([2.5, 0.03, 1.26], 0.06), isLamp: true, strength: 0.9),
                                 line([2.5, 0.05, 1.1], [2.34, 0.05, 1.1], 0.9)], device: 0, light: ([2.5, 0, 1.26], 0.5))
        // Not its real size, but the part to look at.
        // The package that was left today.
        let package = box([1.32, 0.16, 0.16], [0.4, 0.36, 0.24]) + [line([1.52, 0.16, 0.4], [1.52, 0.52, 0.4], 0.5), line([1.52, 0.52, 0.4], [1.52, 0.52, 0.3], 0.5)]
        return LineScene(size: [4.6, 0.9, 2.5], deviceCount: 1, items: [
            Item(shapes: outsideWall(rows: 0.29, ground: 0.46)), Item(shapes: door), Item(shapes: step + mat), lock, wallLamp(x: 3.15, z: 1.72),
            Item(shapes: hasPackage ? package : []),
            plant(x: 0.8, y: 0.42, size: 0.95, isOutside: true), plant(x: 3.5, y: 0.48, size: 0.8, isOutside: true),
        ])
    }

    /// The garage, with the car parked in front of it.
    static let driveway = LineScene(size: drivewaySize, deviceCount: 1, items: emptyDriveway.items + parkedCar)
    static let parkedCar = car(from: 1.1, to: 2.75, y: 0.95)
    static let drivewaySize = SIMD3(4.5, 3.9, 1.85)
    static let emptyDriveway: LineScene = {
        let left = 0.5, right = 3.5, top = 2.2
        var door = [Shape(points: rightWall(left - 0.12, right + 0.12, 0, top + 0.12), strength: 0.8),
                    Shape(points: rightWall(left, right, 0, top), strength: 0.8)]
        for row in 1..<4 { door.append(line([left, 0, top * Double(row) / 4], [right, 0, top * Double(row) / 4], 0.45)) }
        // Somebody left the light on inside.
        let windows = (0..<4).map { index -> Shape in
            let from = left + 0.14 + Double(index) * 0.72
            return Shape(points: rightWall(from, from + 0.56, top * 0.75 + 0.13, top - 0.13), isLamp: true, lampPower: 0.34, strength: 0.6)
        }
        let edges = [line([left - 0.1, 0, 0], [left - 0.1, 9, 0], 0.3), line([right + 0.5, 0, 0], [right + 0.5, 9, 0], 0.3)]
        return LineScene(size: drivewaySize, deviceCount: 1, items: [
            Item(shapes: outsideWall(rows: 0.36, ground: nil) + edges), Item(shapes: door), Item(shapes: windows, device: 0),
            wallLamp(x: 0.02, z: 1.6), wallLamp(x: 4.0, z: 1.6),
            plant(x: 4.55, y: 0.5, size: 0.9, isOutside: true),
        ])
    }()

    /// The pool, lit from under the water.
    static let pool: LineScene = {
        let x0 = 0.9, x1 = 4.7, y0 = 1.5, y1 = 3.4, deep = -0.16, rim = 0.2
        func flat(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ z: Double) -> [SIMD3<Double>] { [[a, c, z], [b, c, z], [b, d, z], [a, d, z]] }

        var ground: [Shape] = []
        for at in stride(from: -4.0, to: 10, by: 0.62) {
            ground.append(line([at, 0, 0], [at, 9, 0], 0.1))
            if at > 0 { ground.append(line([-4, at, 0], [10, at, 0], 0.1)) }
        }
        // A low garden wall along the back.
        let wall = box([-9, -0.2, 0], [24, 0.2, 1.05]) + stride(from: 0.26, to: 1, by: 0.26).map { line([-9, 0, $0], [15, 0, $0], 0.14) }
        let edge = [Shape(points: flat(x0 - rim, x1 + rim, y0 - rim, y1 + rim, 0), strength: 0.7), Shape(points: flat(x0, x1, y0, y1, 0), strength: 0.85)]
        let sides = [Shape(points: [[x0, y0, 0], [x1, y0, 0], [x1, y0, deep], [x0, y0, deep]], strength: 0.4),
                     Shape(points: [[x0, y0, 0], [x0, y1, 0], [x0, y1, deep], [x0, y0, deep]], strength: 0.4)]
        // The water stops where the near edge hides it.
        let water = Item(shapes: [Shape(points: flat(x0, x1 + deep, y0, y1 + deep, deep), isSolid: false, isLamp: true, lampPower: 0.07, strength: 0.25)],
                         device: 0, light: (SIMD3((x0 + x1) / 2, (y0 + y1) / 2, 0), 2.9))
        let waves: [(Double, Double, Double)] = [(1.2, 2.3, 1.85), (2.7, 4.2, 1.95), (1.5, 2.1, 2.3), (2.9, 3.7, 2.45), (1.25, 2.6, 2.75), (3.4, 4.35, 2.85), (1.9, 3.0, 3.1)]
        let ripples = waves.map { from, to, y -> Shape in
            Shape(points: (0...14).map { step -> SIMD3<Double> in
                let t = Double(step) / 14
                let x: Double = from + (to - from) * t, bend: Double = 0.035 * sin(t * 9 + y * 5)
                return SIMD3(x, y + bend, deep)
            }, isClosed: false, isSolid: false, strength: 0.55)
        }
        return LineScene(size: [5.2, 3.6, 1.5], deviceCount: 1, items: [
            Item(shapes: ground), Item(shapes: wall),
            plant(x: 0.1, y: 0.55, size: 1.05, isOutside: true), plant(x: 4.9, y: 0.45, size: 0.85, isOutside: true),
            Item(shapes: lounger(x: 1.15)), Item(shapes: parasol(x: 2.3, y: 0.7)), Item(shapes: lounger(x: 2.8)),
            Item(shapes: edge), water, Item(shapes: sides), Item(shapes: ripples, floats: true),
            groundLamp(x: 0.35, y: 3.9), groundLamp(x: 5.25, y: 1.25),
        ])
    }()

    /// The way in at the side of the house.
    static let gate: LineScene = {
        let left = 1.45, right = 2.75, top = 1.85
        var fence = [line([-4, 0, 0], [9, 0, 0], 0.5), line([-4, 0, top], [9, 0, top], 0.6)]
        for x in stride(from: -4.0, to: 9, by: 0.17) where x < left - 0.1 || x > right + 0.1 { fence.append(line([x, 0, 0], [x, 0, top], 0.2)) }
        var gate = [Shape(points: rightWall(left, right, 0.06, top + 0.1), strength: 0.85)]
        for index in 1..<8 {
            let x = left + (right - left) * Double(index) / 8
            gate.append(line([x, 0, 0.06], [x, 0, top + 0.1], 0.4))
        }
        gate += [Shape(points: rightWall(left, right, 0.3, 0.42), strength: 0.7), Shape(points: rightWall(left, right, 1.5, 1.62), strength: 0.7),
                 line([left, 0.02, 0.42], [right, 0.02, 1.5], 0.6),
                 Shape(points: upright([right - 0.14, 0.04, 0.98], 0.055), strength: 0.95)]
        // The posts, with a light on each.
        let posts = [left - 0.24, right].map { x in Item(shapes: box([x, -0.12, 0], [0.24, 0.24, top + 0.22])) }
        let lights = [left - 0.12, right + 0.12].map { x in
            Item(shapes: cylinder([x, 0, top + 0.22], height: 0.26, bottom: 0.09, top: 0.09, isLamp: true), device: 0, light: ([x, 0.1, top + 0.3], 1.5))
        }
        let stones = (0..<4).map { index -> Shape in
            let y = 0.42 + Double(index) * 0.74, shift = index % 2 == 0 ? 0.0 : 0.1
            return stone(from: [left + 0.1 + shift, y], to: [right - 0.18 + shift, y + 0.52])
        }
        return LineScene(size: [4.4, 1.9, 2.4], deviceCount: 1, items: [
            Item(shapes: fence), Item(shapes: gate), posts[0], posts[1], lights[0], lights[1], Item(shapes: stones),
            plant(x: 0.55, y: 0.5, size: 1.05, isOutside: true), plant(x: 3.75, y: 0.5, size: 0.9, isOutside: true),
            groundLamp(x: 0.95, y: 1.75), groundLamp(x: 3.4, y: 1.35),
        ])
    }()

    /// The glasshouse, lit from inside.
    static let garden: LineScene = {
        let x0 = 0.95, x1 = 2.95, y0 = 0.4, y1 = 1.75, eaves = 1.1, ridge = 1.8, half = (y0 + y1) / 2
        // Where the mower went, up to the hedge.
        let lawn = stride(from: -4.0, to: 10, by: 0.55).map { line([$0, 0, 0], [$0, 9, 0], 0.1) }
        let hedge = box([-9, -0.4, 0], [24, 0.4, 0.78])

        let side: [SIMD3<Double>] = [[x0, y1, 0], [x1, y1, 0], [x1, y1, eaves], [x0, y1, eaves]]
        let end: [SIMD3<Double>] = [[x1, y0, 0], [x1, y1, 0], [x1, y1, eaves], [x1, half, ridge], [x1, y0, eaves]]
        let roof: [SIMD3<Double>] = [[x0, y1, eaves], [x1, y1, eaves], [x1, half, ridge], [x0, half, ridge]]
        // Black behind the glass, then what's growing in it, then the glass.
        let inside = [side, end, roof].map { Shape(points: $0, strength: 0) }
        let glass = [side, end, roof].map { Shape(points: $0, isSolid: false, isLamp: true, lampPower: 0.13, strength: 0.7) }
        var bars = (1..<6).flatMap { index -> [Shape] in
            let x = x0 + (x1 - x0) * Double(index) / 6
            return [line([x, y1, 0], [x, y1, eaves], 0.4), line([x, y1, eaves], [x, half, ridge], 0.4)]
        }
        bars += [line([x0, y1, 0.34], [x1, y1, 0.34], 0.4), line([x1, y0, eaves], [x1, y1, eaves], 0.4),
                 Shape(points: [[x1, half - 0.28, 0], [x1, half + 0.28, 0], [x1, half + 0.28, eaves], [x1, half - 0.28, eaves]], isSolid: false, strength: 0.65),
                 line([x1, half + 0.2, 0.46], [x1, half + 0.2, 0.62], 0.9), line([x1, half, eaves], [x1, half, ridge], 0.4)]

        // A path to its door, and a bed with something coming up.
        let stones = (0..<3).map { index -> Shape in
            let x = x1 + 0.16 + Double(index) * 0.7, shift = index % 2 == 0 ? 0.0 : 0.08
            return stone(from: [x, half - 0.3 + shift], to: [x + 0.54, half + 0.3 + shift])
        }
        let bed = box([1.15, 2.55, 0], [1.75, 0.8, 0.2]) + [Shape(points: [[1.22, 2.62, 0.2], [2.83, 2.62, 0.2], [2.83, 3.28, 0.2], [1.22, 3.28, 0.2]], isSolid: false, strength: 0.4)]
        let rows = [2.78, 3.1].flatMap { y in (0..<5).flatMap { sprout(at: [1.42 + Double($0) * 0.3, y, 0.2], size: y > 3 ? 0.2 : 0.23) } }
        return LineScene(size: [4.35, 2.95, 1.75], deviceCount: 1, items: [
            Item(shapes: lawn), Item(shapes: hedge), tree(x: -0.2, y: 0.5, size: 1.1), tree(x: 4.35, y: 0.35, size: 0.95),
            Item(shapes: inside), plant(x: 1.45, y: 1.05, size: 0.75), plant(x: 2.35, y: 1.15, size: 0.68),
            Item(shapes: glass, device: 0, light: ([(x0 + x1) / 2, y1, 0.6], 2.3)), Item(shapes: bars), Item(shapes: stones),
            groundLamp(x: 3.55, y: 0.4), groundLamp(x: 3.95, y: 2.2), Item(shapes: bed), Item(shapes: rows, bendsAbove: 0.2), groundLamp(x: 0.6, y: 3.0),
        ])
    }()

    /// A fire to sit round, just outside the glass doors.
    static let terrace: LineScene = {
        var paving: [Shape] = []
        for at in stride(from: -4.0, to: 10, by: 0.62) {
            paving.append(line([at, 0, 0], [at, 9, 0], 0.1))
            if at > 0 { paving.append(line([-4, at, 0], [10, at, 0], 0.1)) }
        }
        let left = 0.95, right = 3.95, top = 2.05, pane = (right - left) / 3
        let frame = [Shape(points: rightWall(left - 0.08, right + 0.08, 0, top + 0.08), strength: 0.7)]
        let doors = (0..<3).map { index -> Shape in
            let from = left + Double(index) * pane
            return Shape(points: rightWall(from, from + pane, 0, top), isLamp: true, lampPower: 0.1, strength: 0.5)
        }
        let handles = [left + pane - 0.08, left + pane + 0.08].map { line([$0, 0.02, 0.85], [$0, 0.02, 1.15], 0.9) }

        // Low chairs: the back, the far arm, the seat, then the near arm.
        let sofa = box([1.75, 1.0, 0], [1.6, 0.16, 0.62]) + box([1.75, 1.16, 0], [0.13, 0.55, 0.46]) + box([1.88, 1.16, 0], [1.34, 0.55, 0.3])
            + [line([2.55, 1.16, 0.3], [2.55, 1.71, 0.3], 0.5), line([2.55, 1.71, 0.3], [2.55, 1.71, 0.14], 0.5)] + box([3.22, 1.16, 0], [0.13, 0.55, 0.46])
        let chair = box([0.75, 2.2, 0], [0.16, 0.85, 0.62]) + box([0.91, 2.2, 0], [0.55, 0.13, 0.46]) + box([0.91, 2.33, 0], [0.55, 0.59, 0.3]) + box([0.91, 2.92, 0], [0.55, 0.13, 0.46])

        let fire = SIMD3(2.62, 2.7, 0.0)
        let bowl = cylinder(fire, height: 0.32, bottom: 0.24, top: 0.44) + [Shape(points: circle(fire + [0, 0, 0.32], 0.37), isSolid: false, strength: 0.45)]
        let flames = [(-0.12, 0.62, 0.4), (0.13, 0.7, 0.45), (0.0, 1.0, 0.6)].map { across, size, power -> Shape in
            let at = facing(fire + [across * 0.577, -across * 0.577, 0.32], size: size)
            let points = smooth([[0, -0.03], [-0.12, 0.02], [-0.155, 0.13], [-0.1, 0.25], [-0.075, 0.36], [0.01, 0.52], [0.045, 0.38], [0.125, 0.25], [0.15, 0.12], [0.1, 0.01], [0, -0.03]])
            return Shape(points: points.map(at), isLamp: true, lampPower: power, strength: 0.8)
        }

        // Lights on a wire, looped along the wall over the doors.
        let hooks = stride(from: -2.05, to: 8, by: 1.5)
        func wire(from hook: Double, _ t: Double) -> SIMD3<Double> { [hook + 1.5 * t, 0.08, 2.62 - 1.1 * t * (1 - t)] }
        let string = hooks.map { hook in
            Shape(points: (0...12).map { wire(from: hook, Double($0) / 12) }, isClosed: false, isSolid: false, strength: 0.5)
        }
        let bulbs = hooks.flatMap { hook in
            (0..<4).map { index -> Shape in
                let at = facing(wire(from: hook, (Double(index) + 0.5) / 4) - [0, 0, 0.06], size: 1)
                return Shape(points: (0..<14).map { at([0.042 * cos(Double($0) / 7 * .pi), 0.05 * sin(Double($0) / 7 * .pi)]) }, isLamp: true, strength: 0.9)
            }
        }
        return LineScene(size: [4.5, 3.1, 2.25], deviceCount: 1, items: [
            Item(shapes: paving), Item(shapes: outsideWall(rows: 0.36, ground: nil)), Item(shapes: frame),
            Item(shapes: doors, device: 0, light: ([(left + right) / 2, 0.1, 0.9], 1.9)), Item(shapes: handles),
            plant(x: 0.4, y: 0.5, size: 0.95, isOutside: true), plant(x: 4.45, y: 0.5, size: 0.8, isOutside: true),
            Item(shapes: string), Item(shapes: bulbs, device: 0),
            Item(shapes: sofa), Item(shapes: chair), Item(shapes: bowl),
            Item(shapes: flames, device: 0, light: (fire + [0, 0, 0.45], 1.7), floats: true),
        ])
    }()

    // MARK: Who came by

    // They go on top of a camera's picture. `CameraClips.swift` moves them.

    /// Sitting, and looking at you.
    static func cat(at place: SIMD3<Double>, in scene: LineScene) -> LineScene {
        let at = facing(place, size: 1.45)
        // From a front paw up to an ear, and the same down the other side.
        let side = smooth([[-0.055, 0], [-0.105, 0.012], [-0.122, 0.06], [-0.112, 0.13], [-0.083, 0.195], [-0.066, 0.235], [-0.084, 0.275], [-0.084, 0.325]])
            + [SIMD2(-0.076, 0.41), SIMD2(-0.034, 0.368)]
        let outline: [SIMD2<Double>] = side + side.reversed().map { SIMD2(-$0.x, $0.y) }
        let tail = smooth([[0.105, 0.012], [0.17, 0.0], [0.215, 0.03], [0.212, 0.085], [0.185, 0.115]])
        let eyes = [-0.034, 0.034].map { eye(SIMD2($0, 0.312), 0.0135, at) }
        let shapes: [Shape] = [Shape(points: tail.map(at), isClosed: false, isSolid: false, strength: 0.9),
                               Shape(points: outline.map(at), strength: 0.9),
                               line(at([-0.022, 0]), at([-0.022, 0.1]), 0.45), line(at([0.022, 0]), at([0.022, 0.1]), 0.45)]
        return LineScene(size: scene.size, deviceCount: 1, items: [Item(shapes: shapes), Item(shapes: eyes, device: 0, light: (at([0, 0.3]), 0.32))])
    }

    /// Side on, on its way past.
    static func fox(at place: SIMD3<Double>, in scene: LineScene) -> LineScene {
        let at = facing(place, size: 1.65)
        let back = smooth([[-0.235, 0.42], [-0.17, 0.37], [-0.05, 0.352], [0.1, 0.358], [0.21, 0.35], [0.3, 0.315], [0.44, 0.27], [0.58, 0.19], [0.7, 0.085]])
        let under = smooth([[0.7, 0.085], [0.56, 0.07], [0.43, 0.13], [0.33, 0.215], [0.262, 0.215], [0.252, 0.13], [0.285, 0.055], [0.28, 0.0]])
        let belly = smooth([[0.235, 0.0], [0.232, 0.05], [0.198, 0.115], [0.165, 0.19], [0.08, 0.215], [-0.04, 0.2], [-0.09, 0.17], [-0.098, 0.08], [-0.085, 0.0]])
        let chest = smooth([[-0.132, 0.0], [-0.142, 0.08], [-0.155, 0.18], [-0.205, 0.255], [-0.29, 0.29], [-0.4, 0.3]])
        let head: [SIMD2<Double>] = [SIMD2(-0.415, 0.322), SIMD2(-0.335, 0.375), SIMD2(-0.3, 0.4), SIMD2(-0.292, 0.5), SIMD2(-0.235, 0.42)]
        // The legs on the far side, a step ahead.
        let front: [SIMD2<Double>] = [[-0.05, 0.2], [-0.02, 0.1], [-0.035, 0.0], [0.005, 0.0], [0.02, 0.1], [0.02, 0.2]]
        let hind: [SIMD2<Double>] = [[0.14, 0.2], [0.13, 0.1], [0.165, 0.0], [0.205, 0.0], [0.18, 0.1], [0.215, 0.2]]
        let whole: [SIMD2<Double>] = back + under + belly + chest + head
        let shapes = [Shape(points: front.map(at), strength: 0.45), Shape(points: hind.map(at), strength: 0.45), Shape(points: whole.map(at), strength: 0.9),
                            // Where the white of its tail starts.
                            line(at([0.53, 0.222]), at([0.545, 0.078]), 0.5)]
        return LineScene(size: scene.size, deviceCount: 1, items: [Item(shapes: shapes), Item(shapes: [eye([-0.318, 0.35], 0.012, at)], device: 0, light: (at([-0.3, 0.34]), 0.36))])
    }

    /// Swimming.
    static func duck(at place: SIMD3<Double>, in scene: LineScene) -> LineScene {
        let at = facing(place, size: 1.5)
        let body = smooth([[-0.2, 0.0], [-0.235, 0.05], [-0.2, 0.1], [-0.155, 0.135], [-0.17, 0.185], [-0.195, 0.235], [-0.17, 0.29], [-0.115, 0.295], [-0.08, 0.255], [-0.085, 0.2],
                           [-0.06, 0.155], [0.02, 0.135], [0.12, 0.135], [0.215, 0.165], [0.25, 0.17], [0.235, 0.1], [0.18, 0.03], [0.12, 0.0]])
        let beak = [SIMD2(-0.188, 0.262), SIMD2(-0.262, 0.238), SIMD2(-0.19, 0.222)]
        let wing = smooth([[-0.06, 0.105], [0.02, 0.055], [0.11, 0.055], [0.185, 0.115]])
        func wake(_ reach: Double, _ down: Double) -> Shape {
            let half = reach * 0.5, low = -down - 0.035
            let points: [SIMD2<Double>] = [SIMD2(-reach, -down), SIMD2(-half, low), SIMD2(0, low - 0.01), SIMD2(half, low), SIMD2(reach, -down)]
            return Shape(points: smooth(points).map(at), isClosed: false, isSolid: false, strength: 0.5)
        }
        let parts: [Shape] = [wake(0.34, 0), wake(0.5, 0.035), Shape(points: beak.map(at), strength: 0.9), Shape(points: body.map(at), strength: 0.9),
                              Shape(points: wing.map(at), isClosed: false, isSolid: false, strength: 0.6)]
        return LineScene(size: scene.size, deviceCount: 1, items: [
            Item(shapes: parts, floats: true),
            Item(shapes: [eye([-0.142, 0.252], 0.011, at)], device: 0, light: (at([0, 0.12]), 0.4), floats: true),
        ])
    }

    /// Flat, and turned to face you: from across and up to a place in the scene.
    static func facing(_ place: SIMD3<Double>, size k: Double) -> (SIMD2<Double>) -> SIMD3<Double> {
        { point in
            let across: Double = point.x * k * 0.577
            return SIMD3(place.x + across, place.y - across, place.z + point.y * k)
        }
    }

    private static func eye(_ middle: SIMD2<Double>, _ r: Double, _ at: (SIMD2<Double>) -> SIMD3<Double>) -> Shape {
        let ring = (0..<14).map { i -> SIMD3<Double> in
            let a: Double = Double(i) / 14 * 2 * .pi
            return at(SIMD2(middle.x + r * cos(a), middle.y + r * sin(a)))
        }
        return Shape(points: ring, isLamp: true, strength: 1)
    }

    /// A smooth line through some points.
    static func smooth(_ p: [SIMD2<Double>]) -> [SIMD2<Double>] {
        var smoothed: [SIMD2<Double>] = []
        for i in 1..<p.count {
            let a = p[max(i - 2, 0)], b = p[i - 1], c = p[i], d = p[min(i + 1, p.count - 1)]
            for step in 0..<6 {
                let t = Double(step) / 6
                let x = bend(a.x, b.x, c.x, d.x, t), y = bend(a.y, b.y, c.y, d.y, t)
                smoothed.append(SIMD2(x, y))
            }
        }
        smoothed.append(p[p.count - 1])
        return smoothed
    }

    /// From b to c, leaning toward a and d.
    private static func bend(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ t: Double) -> Double {
        let first: Double = 2 * b + (c - a) * t
        let second: Double = 2 * a - 5 * b + 4 * c - d
        let third: Double = 3 * b - a - 3 * c + d
        return 0.5 * (first + (second + third * t) * t * t)
    }

    // MARK: Things outside

    /// Boards up the wall, and gaps in the ground. Both carry on past the edges
    /// of the picture.
    private static func outsideWall(rows: Double, ground: Double?) -> [Shape] {
        let from = -4.0, to = 9.0
        var shapes = [line([from, 0, 0], [to, 0, 0], 0.5)]
        for z in stride(from: rows, to: 6, by: rows) { shapes.append(line([from, 0, z], [to, 0, z], 0.12)) }
        if let ground {
            for y in stride(from: ground, to: 6, by: ground) { shapes.append(line([from, y, 0], [to, y, 0], 0.12)) }
        }
        return shapes
    }

    private static func wallLamp(x: Double, z: Double) -> Item {
        Item(shapes: [line([x, 0, z + 0.3], [x, 0.16, z + 0.3], 0.7)] + cylinder([x, 0.18, z], height: 0.32, bottom: 0.13, top: 0.09, isLamp: true),
             device: 0, light: ([x, 0.1, z + 0.08], 2.1))
    }

    /// A short post with a light on top.
    private static func groundLamp(x: Double, y: Double) -> Item {
        Item(shapes: cylinder([x, y, 0], height: 0.36, bottom: 0.07, top: 0.07) + cylinder([x, y, 0.36], height: 0.12, bottom: 0.08, top: 0.08, isLamp: true),
             device: 0, light: ([x, y, 0.3], 0.9))
    }

    /// Clipped round, on a bare trunk.
    private static func tree(x: Double, y: Double, size k: Double) -> Item {
        let trunk = 0.85 * k, r = 0.5 * k, at = facing([x, y, trunk + 0.82 * r], size: 1)
        func leaves(_ from: Double, _ to: Double, _ part: Double) -> [SIMD3<Double>] {
            (0...72).map { step -> SIMD3<Double> in
                let a = (from + (to - from) * Double(step) / 72) * 2 * .pi, out = part * r * (1 + 0.03 * sin(a * 9))
                return at([out * cos(a), out * sin(a)])
            }
        }
        return Item(shapes: cylinder([x, y, 0], height: trunk, bottom: 0.05 * k, top: 0.04 * k) + [
            Shape(points: leaves(0, 1, 1), strength: 0.7),
            Shape(points: leaves(0.06, 0.3, 0.66), isClosed: false, isSolid: false, strength: 0.35),
            Shape(points: leaves(0.55, 0.72, 0.6), isClosed: false, isSolid: false, strength: 0.35),
            Shape(points: leaves(0.8, 0.95, 0.68), isClosed: false, isSolid: false, strength: 0.35),
        ], bendsAbove: trunk)
    }

    /// A few leaves, just out of the ground.
    private static func sprout(at place: SIMD3<Double>, size k: Double) -> [Shape] {
        let at = facing(place, size: k)
        return [-0.62, 0.0, 0.62].map { lean -> Shape in
            let tip = SIMD2(lean, 1 - 0.3 * abs(lean)), wide = SIMD2(0.13, 0.05 * lean)
            return Shape(points: smooth([[0, 0], tip * 0.55 - wide, tip, tip * 0.55 + wide, [0, 0]]).map(at), strength: 0.7)
        }
    }

    private static func stone(from a: SIMD2<Double>, to b: SIMD2<Double>) -> Shape {
        let r = 0.12
        var points: [SIMD3<Double>] = []
        let corners: [(Double, Double, Double)] = [(b.x - r, b.y - r, 0), (a.x + r, b.y - r, 0.5), (a.x + r, a.y + r, 1), (b.x - r, a.y + r, 1.5)]
        for (x, y, start) in corners {
            for step in 0...4 {
                let angle = (start + Double(step) / 8) * .pi
                points.append(SIMD3(x + r * cos(angle), y + r * sin(angle), 0))
            }
        }
        return Shape(points: points, strength: 0.6)
    }

    /// Lying along the pool, with its back up at the wall end.
    private static func lounger(x left: Double) -> [Shape] {
        let right = left + 0.62, seat = 0.26, under = 0.19
        let head = 0.35, bend = 0.72, foot = 1.22, leg = 1.14
        /// Straight across it, from one side to the other.
        func strip(_ y0: Double, _ z0: Double, _ y1: Double, _ z1: Double) -> Shape {
            let points: [SIMD3<Double>] = [SIMD3(left, y0, z0), SIMD3(right, y0, z0), SIMD3(right, y1, z1), SIMD3(left, y1, z1)]
            return Shape(points: points, strength: 0.75)
        }
        func stand(_ x: Double, _ y: Double) -> Shape { line(SIMD3(x, y, 0), SIMD3(x, y, seat), 0.6) }
        let rail: [SIMD3<Double>] = [SIMD3(right, bend, seat), SIMD3(right, foot, seat), SIMD3(right, foot, under), SIMD3(right, bend, under)]
        return [stand(left, leg), stand(right, leg), stand(right, bend),
                strip(head, seat + 0.36, bend, seat), strip(bend, seat, foot, seat), strip(foot, seat, foot, under),
                Shape(points: rail, strength: 0.75)]
    }

    private static func parasol(x: Double, y: Double) -> [Shape] {
        let sides = 8, r = 0.95, low = 1.72, tip = SIMD3(x, y, 2.12)
        let rim = (0..<sides).map { i -> SIMD3<Double> in
            let a = (Double(i) + 0.5) / Double(sides) * 2 * .pi
            return SIMD3(x + r * cos(a), y + r * sin(a), low)
        }
        // From the back to the front.
        func near(_ side: Int) -> Double {
            let a = rim[side], b = rim[(side + 1) % sides]
            return a.x + a.y + b.x + b.y
        }
        let faces = (0..<sides).sorted { near($0) < near($1) }.map { side -> Shape in
            Shape(points: [tip, rim[side], rim[(side + 1) % sides]], strength: 0.6)
        }
        return [line(SIMD3(x, y, 0), SIMD3(x, y, low), 0.7)] + faces
    }

    /// Facing out, away from the garage: its side pushed out into its width.
    static func car(from x0: Double, to x1: Double, y: Double) -> [Item] {
        // From the back bumper, over the roof, to the front one.
        let over = smooth([[0.1, 0.2], [0.02, 0.34], [0, 0.56], [0.06, 0.75], [0.3, 0.82], [0.6, 0.88], [1.08, 1.17], [1.45, 1.24], [1.92, 1.21], [2.26, 1.07],
                           [2.7, 0.82], [3.12, 0.76], [3.5, 0.65], [3.67, 0.52], [3.7, 0.35], [3.62, 0.2]])
        func at(_ x: Double, _ p: SIMD2<Double>) -> SIMD3<Double> { [x, y + p.x, p.y] }
        func ring(_ middle: SIMD2<Double>, _ r: Double) -> [SIMD3<Double>] {
            (0..<28).map { i in
                let a = Double(i) / 28 * 2 * .pi
                return at(x1, SIMD2(middle.x + r * cos(a), middle.y + r * sin(a)))
            }
        }
        /// A line across it, where the shape turns.
        func across(_ index: Int, _ strength: Double, inset: Double = 0) -> Shape { line(at(x0 + inset, over[index]), at(x1 - inset, over[index]), strength) }

        // Only what faces you: the top and the front.
        let seen = (1..<over.count).filter { over[$0].x - over[$0 - 1].x > over[$0].y - over[$0 - 1].y }
        var body = seen.map { Shape(points: [at(x0, over[$0 - 1]), at(x1, over[$0 - 1]), at(x1, over[$0]), at(x0, over[$0])], strength: 0) }
        body.append(Shape(points: ([seen[0] - 1] + seen).map { at(x0, over[$0]) }, isClosed: false, isSolid: false, strength: 0.75))
        // The back window, the windscreen, the bonnet and the bumper.
        body += [across(seen[0] - 1, 0.75), across(30, 0.5), across(36, 0.5), across(48, 0.55), across(60, 0.65), across(72, 0.6), across(seen[seen.count - 1], 0.75)]
        let screen = (49...59).map { over[$0] }
        body.append(Shape(points: screen.map { at(x0 + 0.13, $0) } + screen.reversed().map { at(x1 - 0.13, $0) }, isSolid: false, strength: 0.5))
        let above = SIMD2(3.53, 0.64), below = SIMD2(3.665, 0.54)
        for from in [x0 + 0.1, x1 - 0.5] {
            let to = from + 0.4
            body.append(Shape(points: [at(from, above), at(to, above), at(to, below), at(from, below)], isSolid: false, strength: 0.85))
        }
        body.append(line(at(x0 + 0.3, [3.7, 0.36]), at(x1 - 0.3, [3.7, 0.36]), 0.5))

        let windows = smooth([[0.82, 0.89], [1.16, 1.09], [1.5, 1.15], [1.9, 1.125], [2.18, 1.01], [2.46, 0.86]])
        let side: [Shape] = [Shape(points: over.map { at(x1, $0) }, strength: 0.85),
                    Shape(points: windows.map { at(x1, $0) }, isSolid: false, strength: 0.6),
                    line(at(x1, [1.58, 0.88]), at(x1, [1.55, 1.15]), 0.6), line(at(x1, [1.58, 0.88]), at(x1, [1.56, 0.26]), 0.35),
                    line(at(x1, [2.46, 0.86]), at(x1, [2.4, 0.26]), 0.35), line(at(x1, [1.3, 0.75]), at(x1, [1.46, 0.75]), 0.7), line(at(x1, [2.12, 0.74]), at(x1, [2.28, 0.74]), 0.7)]
        let wheels = [0.74, 2.98].flatMap { place -> [Shape] in
            [Shape(points: ring([place, 0.31], 0.31), strength: 0.85), Shape(points: ring([place, 0.31], 0.2), strength: 0.55), Shape(points: ring([place, 0.31], 0.05), strength: 0.5)]
        }
        return [Item(shapes: body), Item(shapes: side), Item(shapes: wheels)]
    }
}
