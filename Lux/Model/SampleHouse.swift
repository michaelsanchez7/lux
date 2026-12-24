import Foundation

extension House {
    /// A made-up home, until the app talks to a real one.
    static var sample: House {
        let house = House(
            rooms: [
                Room(id: "kitchen", name: "Kitchen", color: .sky,
                     scenes: [
                        .at(6, 45, "Coffee", "cup.and.saucer.fill", ["pendants": 0.5, "kspeaker": 0.2]),
                        .at(12, 30, "Lunch", "fork.knife", ["pendants": 0.9]),
                        .at(18, 45, "Dinner", "wineglass.fill", ["pendants": 0.6, "kspeaker": 0.25]),
                        .at(22, 0, "Clean up", "moon.fill", ["pendants": 0, "oven": 0, "kspeaker": 0, "kclimate": .at(18)]),
                     ],
                     devices: [
                        .light("pendants", "Pendants", level: 0.8, watts: 42),
                        .make("oven", "Oven", .appliance, "oven.fill", isOn: false, watts: 1850),
                        .make("fridge", "Wine fridge", .appliance, "wineglass.fill", watts: 64),
                        .make("kspeaker", "Speaker", .speaker, "hifispeaker.fill", isOn: false, level: 0.3, watts: 9),
                        .climate("kclimate", hold: 340),
                     ]),
                Room(id: "bedroom", name: "Bedroom", color: .periwinkle,
                     scenes: [
                        .at(7, 0, "Wake up", "sunrise.fill", ["bedlamps": 0.4, "bblinds": 0, "bclimate": .at(21)]),
                        .at(21, 30, "Reading", "book.fill", ["bedlamps": 0.35, "bblinds": 1]),
                        .at(22, 30, "Wind down", "wind", ["bedlamps": 0.15, "bblinds": 1, "bclimate": .at(18.5)]),
                        .at(23, 15, "Sleep", "bed.double.fill", ["bedlamps": 0, "bblinds": 1, "bclimate": .at(18)]),
                     ],
                     devices: [
                        .light("bedlamps", "Bedside lamps", isOn: false, level: 0.3, watts: 12),
                        .make("bblinds", "Blinds", .blinds, "blinds.vertical.closed", isOn: false, level: 1, watts: 2),
                        .climate("bclimate", hold: 300),
                     ]),
                Room(id: "living", name: "Living room", color: .blue,
                     scenes: [
                        .at(7, 30, "Morning", "sunrise.fill", ["ceiling": 0, "lblinds": 0, "lclimate": .at(21)]),
                        .at(15, 0, "Afternoon", "sun.max.fill", ["lblinds": 0.5, "lspeaker": 0.2]),
                        .at(19, 30, "Evening", "sofa.fill", ["ceiling": 0.4, "lblinds": 1, "lclimate": .at(21)]),
                        .at(21, 0, "Movie", "popcorn.fill", ["ceiling": 0.1, "lblinds": 1, "tv": 1, "lspeaker": 0.5]),
                        .at(23, 30, "Good night", "moon.fill", ["ceiling": 0, "lblinds": 1, "lclimate": .at(19), "tv": 0, "lspeaker": 0]),
                     ],
                     devices: [
                        .light("ceiling", "Ceiling lights", level: 0.7, watts: 58),
                        .make("lblinds", "Blinds", .blinds, "blinds.vertical.closed", isOn: false, level: 1, watts: 2),
                        .make("tv", "Television", .tv, "tv.fill", isOn: false, watts: 94),
                        .make("lspeaker", "Speakers", .speaker, "hifispeaker.2.fill", level: 0.35, watts: 24),
                        .climate("lclimate", hold: 420),
                     ]),
                Room(id: "office", name: "Office", color: .slate,
                     scenes: [
                        .at(9, 0, "Focus", "scope", ["desk": 1, "plug": 1, "oclimate": .at(21)]),
                        .at(12, 30, "Break", "cup.and.saucer.fill", ["desk": 0.3]),
                        .at(17, 30, "Wrap up", "sunset.fill", ["desk": 0, "plug": 0, "oclimate": .at(17)]),
                     ],
                     devices: [
                        .light("desk", "Desk lamp", isOn: false, level: 1, watts: 11),
                        .make("plug", "Desk outlet", .plug, "powerplug.fill", watts: 86),
                        .climate("oclimate", hold: 260),
                     ]),
                Room(id: "bathroom", name: "Bathroom", color: .sea,
                     scenes: [
                        .at(7, 10, "Shower", "shower.fill", ["mirror": 1, "floor": 0.67]),
                        .at(21, 15, "Long bath", "bathtub.fill", ["mirror": 0.25, "floor": 0.83]),
                        .at(23, 0, "Night light", "moon.fill", ["mirror": 0.05, "floor": 0, "bathclimate": .at(19)]),
                     ],
                     devices: [
                        .light("mirror", "Mirror light", level: 0.5, watts: 14),
                        .heatedFloor,
                        .climate("bathclimate", hold: 180),
                     ]),
                Room(id: "entry", name: "Entry", color: .lavender,
                     scenes: [
                        .at(8, 10, "Leaving", "figure.walk", ["hall": 0, "door": 1]),
                        .at(17, 45, "Welcome home", "house.fill", ["hall": 0.6]),
                        .at(23, 0, "Lock up", "lock.fill", ["door": 1, "hall": 0, "eclimate": .at(17)]),
                     ],
                     devices: [
                        .make("door", "Front door", .lock, "door.left.hand.closed", watts: 3),
                        .light("hall", "Hall light", isOn: false, level: 0.6, watts: 16),
                        .climate("eclimate", hold: 220),
                     ]),
            ].map(\.withHistory),
            outside: Room(id: "outside", name: "Outside", color: .lux,
                          devices: [
                            .make("camera", "Front door camera", .camera, "video.fill", watts: 7, view: .porch),
                            .make("drivecam", "Driveway camera", .camera, "video.fill", watts: 9, view: .driveway),
                            .make("poolcam", "Pool camera", .camera, "video.fill", watts: 8, view: .pool),
                            .make("gatecam", "Side gate camera", .camera, "video.fill", watts: 6, view: .gate),
                            .make("kitchendoor", "Back door", .lock, "door.left.hand.closed", watts: 3, room: "Kitchen"),
                            .make("sidegate", "Side gate", .lock, "pedestrian.gate.closed", watts: 3),
                            .make("garage", "Garage door", .garage, "door.garage.closed", watts: 4),
                            // Why the heated floor is working so hard.
                            .make("bathwindow", "Bathroom window", .window, "window.vertical.closed", isOn: false, watts: 2, room: "Bathroom"),
                            .make("bedwindow", "Bedroom window", .window, "window.vertical.closed", watts: 2, room: "Bedroom"),
                            .make("kitchenwindow", "Kitchen window", .window, "window.vertical.closed", watts: 2, room: "Kitchen"),
                          ]).withHistory,
            nearby: [
                .light("reading", "Reading lamp", level: 0.5, watts: 9),
                .make("purifier", "Air purifier", .appliance, "air.purifier.fill", watts: 31),
                .make("shelf", "Shelf speaker", .speaker, "hifispeaker.fill", level: 0.3, watts: 8),
                .light("floorlamp", "Floor lamp", level: 0.6, watts: 18),
                .make("gardencam", "Garden camera", .camera, "video.fill", watts: 7, view: .garden),
                .make("terracecam", "Terrace camera", .camera, "video.fill", watts: 8, view: .terrace),
                .make("terracedoors", "Terrace doors", .lock, "door.french.closed", watts: 3, room: "Living room"),
                .make("officewindow", "Office window", .window, "window.vertical.closed", watts: 2, room: "Office"),
            ]
        )
        house.feelDraughts()
        return house
    }
}

private extension RoomScene {
    static func at(_ hour: Int, _ minute: Int, _ name: String, _ picture: String, _ settings: [Device.ID: Double]) -> RoomScene {
        RoomScene(name: name, minute: hour * 60 + minute, settings: settings, picture: picture)
    }
}

private extension Double {
    /// Where a climate goes for this many degrees.
    static func at(_ degrees: Double) -> Double { Air.level(for: degrees) }
}

extension Device {
    /// A room's climate. It has been at 20° all day, until it's given a past.
    static func climate(_ id: String, hold: Double) -> Device {
        let air = Air(hold: hold, minute: House.minute(of: House.clock)) { _ in 20 } isDraughty: { _ in false }
        return Device(id: id, name: "Climate", kind: .climate, symbol: "thermometer.medium", isOn: true, level: Air.level(for: 20),
                      power: Array(repeating: air.watts, count: 60), usual: 0...(air.most * 1.08 / 50).rounded(.up) * 50,
                      events: [Event(title: "All set", detail: "Lux is keeping it at 20°", kind: .lux)], draw: air.watts, air: air)
    }
}

private extension Device {
    static func light(_ id: String, _ name: String, isOn: Bool = true, level: Double, watts: Double) -> Device {
        make(id, name, .light, "lightbulb.fill", isOn: isOn, level: level, watts: watts)
    }

    /// `watts` is what it uses when it's on, at this level.
    static func make(_ id: String, _ name: String, _ kind: Kind, _ symbol: String, isOn: Bool = true,
                     level: Double? = nil, watts: Double, view: CameraView? = nil, room: String? = nil) -> Device {
        let fullPower = kind == .blinds ? nil : level.map { watts / $0 }
        // A door or a window has a motor, which only runs while it moves.
        let swing = 1 + 2 * restless(kind), peak = kind == .camera ? 2 : kind.isOpening ? 1.6 : swing
        // Turning something up isn't a problem, so its usual goes up to full.
        let usual = fullPower.map { 0...round($0 * swing) } ?? (kind == .appliance ? 0 : watts / swing)...max(watts * peak, 4)
        /// To the nearest 10 for the big ones, so it reads as a rough limit.
        func round(_ watts: Double) -> Double { watts > 200 ? (watts / 10).rounded() * 10 : watts }
        return Device(id: id, name: name, kind: kind, symbol: symbol, isOn: isOn, view: view, room: room, level: level,
                      power: Array(repeating: isOn || kind.isOpening ? watts : 0, count: 60), usual: usual, draw: watts, fullPower: fullPower)
    }

    /// The one with a problem: someone left the window open, so it works harder.
    static var heatedFloor: Device {
        let power = (0..<60).map { minute -> Double in
            let t = Double(minute)
            let calm = 150 + 9 * sin(t / 4) + 5 * sin(t / 1.7)
            let rise = max(0, min(1, (t - 41) / 12))
            return calm + 470 * rise * rise * (3 - 2 * rise)
        }
        return Device(id: "floor", name: "Heated floor", kind: .floor, symbol: "heater.vertical.fill", isOn: true, level: 0.67,
                      power: power, usual: 110...190, draw: power[59], fullPower: power[59] / 0.67)
    }

    /// How much its power goes up and down by itself, as a part of it.
    static func restless(_ kind: Kind) -> Double {
        switch kind {
        case .appliance: 0.2
        case .speaker, .tv, .plug: 0.09
        case .camera, .lock, .garage, .window: 0.05
        default: 0.012
        }
    }
}

// MARK: What's happened

/// Something that happened to a device at a time of day.
private struct Past {
    /// Minutes since midnight.
    var minute: Int
    var title: String?
    var detail: String
    var kind = Device.Event.Kind.normal
    /// What it went to, if that changed.
    var setting: Double?
    var visitor: Visitor?

    /// It was set to something, which is also what it's called.
    static func set(_ hour: Int, _ minute: Int, _ setting: Double, _ detail: String, _ kind: Device.Event.Kind = .normal) -> Past {
        Past(minute: hour * 60 + minute, detail: detail, kind: kind, setting: setting)
    }
    static func saw(_ hour: Int, _ minute: Int, _ title: String, _ detail: String, _ kind: Device.Event.Kind = .normal) -> Past {
        Past(minute: hour * 60 + minute, title: title, detail: detail, kind: kind)
    }

    /// Lux turned the heating up or down by itself.
    static func warms(_ hour: Int, _ minute: Int, to degrees: Double, _ detail: String) -> Past {
        Past(minute: hour * 60 + minute, title: "Warming up to \(degrees.degrees)", detail: detail, kind: .lux, setting: .at(degrees))
    }
    static func eases(_ hour: Int, _ minute: Int, to degrees: Double, _ detail: String) -> Past {
        Past(minute: hour * 60 + minute, title: "Eased off to \(degrees.degrees)", detail: detail, kind: .lux, setting: .at(degrees))
    }

    private static let you = "By you, from this phone", wall = "By you, at the switch", empty = "Nobody was in the room"

    static func visit(_ title: String, _ detail: String, _ visitor: Visitor) -> Past {
        Past(minute: 0, title: title, detail: detail, kind: .notice, visitor: visitor)
    }

    /// The same, earlier in the day.
    static func saw(_ hour: Int, _ minute: Int, _ title: String, _ detail: String, _ visitor: Visitor) -> Past {
        Past(minute: hour * 60 + minute, title: title, detail: detail, kind: .notice, visitor: visitor)
    }

    /// What the cameras saw lately, by how many minutes ago. The last hour can be
    /// played back.
    static let lately: [Device.ID: [(ago: Int, was: Past)]] = [
        "camera": [(128, .visit("Package left", "Seen at the front door", .package)), (39, .visit("A car stopped", "Left after 2 minutes", .car)),
                   (13, .visit("A cat came by", "Sat on the doormat", .cat))],
        "drivecam": [(130, .visit("A van stopped", "Left after 3 minutes", .car)), (52, .visit("A car turned around", "In and out in a minute", .car)),
                     (26, .visit("A fox crossed", "Went toward the street", .fox))],
        "poolcam": [(33, .visit("A duck landed", "Swam for 4 minutes", .duck))],
        "gatecam": [(16, .visit("A cat came in", "Under the gate", .cat))],
        // The same minute the heated floor noticed.
        "bathwindow": [(19, .set(0, 0, 0, "At the window")), (9, .saw(0, 0, "Left open", "The heat is getting out", .alert))],
        "bathclimate": [(19, .saw(0, 0, "Window opened", "In the bathroom", .notice)), (9, .saw(0, 0, "Losing heat", "The window is still open", .alert))],
    ]

    /// Between the scenes, on an ordinary day.
    static let day: [Device.ID: [Past]] = [
        "pendants": [.set(8, 25, 0, wall), .set(13, 40, 0, empty, .lux), .set(16, 10, 0.8, wall), .set(16, 50, 0, empty, .lux)],
        "oven": [.set(12, 5, 1, you), .set(12, 50, 0, "By you, at the oven"), .set(17, 55, 1, you), .saw(18, 4, "Preheated", "To 200° in 9 minutes", .notice),
                 .set(18, 50, 0, "By you, at the oven")],
        "fridge": [.saw(2, 10, "Cooled to 12°", "Took 6 minutes"), .saw(9, 30, "Checked in", "Strong signal"), .saw(12, 40, "Door opened", "For 20 seconds", .notice),
                   .saw(18, 52, "Door opened", "For 40 seconds", .notice), .saw(18, 59, "Back to 12°", "Took 7 minutes")],
        "kspeaker": [.set(9, 15, 0, you), .set(13, 5, 0.3, you), .set(13, 50, 0, "Nobody was listening", .lux), .set(19, 40, 0, "Nobody was listening", .lux)],
        "bedlamps": [.set(7, 45, 0, wall), .set(18, 20, 0.3, wall), .set(18, 40, 0, empty, .lux)],
        "bblinds": [.set(13, 15, 0.5, "To keep the sun out", .lux), .set(16, 30, 0, "The sun had moved on", .lux)],
        "bclimate": [.eases(9, 5, to: 17, empty), .saw(14, 20, "Filter checked", "Good for 4 months"), .warms(17, 20, to: 20, "Ready for tonight")],
        "kclimate": [.warms(6, 15, to: 20, "Before your coffee"), .eases(8, 45, to: 18, empty), .warms(17, 30, to: 20, "Before dinner")],
        "oclimate": [.warms(8, 20, to: 21, "Before you start work"), .saw(11, 20, "Filter checked", "Good for 5 months"),
                     .eases(12, 35, to: 19, empty), .warms(13, 25, to: 21, "After lunch")],
        "bathclimate": [.warms(6, 30, to: 23, "Before your shower"), .eases(8, 15, to: 19, empty), .warms(17, 10, to: 22, "Ready for this evening")],
        "eclimate": [.warms(6, 50, to: 19, "Before you’re up"), .eases(8, 20, to: 17, "Everyone had left"), .warms(16, 50, to: 19, "Before you got home")],
        "ceiling": [.set(12, 15, 0.8, wall), .set(13, 30, 0, empty, .lux), .set(17, 50, 0.7, wall)],
        "lblinds": [.set(10, 40, 0.3, "To cut the glare", .lux), .set(17, 10, 0, "The sun had moved on", .lux)],
        "lclimate": [.eases(10, 0, to: 19, "The sun was doing the work"), .saw(14, 20, "Filter checked", "Good for 4 months"), .warms(16, 45, to: 21, "Ready for this evening")],
        "tv": [.set(12, 20, 1, "With the remote"), .set(13, 0, 0, "With the remote"), .set(18, 0, 1, "With the remote"), .set(18, 55, 0, "With the remote")],
        "lspeaker": [.set(10, 20, 0.3, you), .set(11, 5, 0, you), .set(18, 10, 0.4, you)],
        "desk": [.set(13, 30, 1, wall), .set(15, 10, 0.7, you)],
        "plug": [.saw(12, 35, "On standby", "Your computer fell asleep", .lux), .saw(13, 28, "Back in use", "Your computer woke up"), .saw(15, 0, "Checked in", "Strong signal")],
        "mirror": [.set(7, 35, 0, empty, .lux), .set(12, 55, 0.5, wall), .set(13, 5, 0, empty, .lux), .set(18, 30, 0.5, wall)],
        "floor": [.set(8, 0, 0, empty, .lux), .set(12, 40, 0.5, you), .set(14, 0, 0, empty, .lux), .set(17, 30, 0.5, "Ready for this evening", .lux)],
        "door": [.set(8, 11, 0, "From the inside"), .set(8, 13, 1, "By itself, after 2 minutes", .lux), .set(17, 43, 0, "With your phone"), .saw(17, 44, "Door opened", "For 15 seconds", .notice), .set(17, 45, 1, "By itself, after 2 minutes", .lux)],
        "camera": [.saw(8, 12, "You left", "Seen at the front door", .leaving), .saw(11, 5, "Someone called", "Rang once, then left", .caller),
                   .saw(17, 43, "You got home", "Seen at the front door", .home)],
        "drivecam": [.saw(8, 14, "Your car left", "Turned right", .carOut), .saw(12, 20, "A van stopped", "Left after 3 minutes", .van),
                     .saw(17, 41, "Your car came back", "Parked by the garage", .carIn)],
        "poolcam": [.saw(7, 30, "Cover opened", "Took 2 minutes", .cover), .saw(10, 25, "Gardener arrived", "Stayed for 40 minutes", .gardener),
                    .saw(16, 40, "Leaves on the water", "The cleaner took care of it", .leaves)],
        "gatecam": [.saw(10, 22, "Gardener came in", "Closed the gate after", .gardener), .saw(11, 8, "Gardener left", "Closed the gate after", .gardenerOut),
                    .saw(16, 20, "Someone walked past", "They didn’t stop", .passerby)],
        "garage": [.set(8, 12, 0, "From your car"), .set(8, 15, 1, "By itself, after 3 minutes", .lux), .saw(12, 30, "Checked in", "Strong signal"),
                   .set(17, 40, 0, "From your car"), .set(17, 44, 1, "By itself, after 4 minutes", .lux)],
        "kitchendoor": [.set(7, 5, 0, "From the inside"), .set(7, 9, 1, "By itself, after 2 minutes", .lux), .set(12, 50, 0, "From the inside"),
                        .saw(12, 51, "Door opened", "For 5 minutes", .notice), .set(12, 58, 1, "By itself, after 2 minutes", .lux), .saw(18, 0, "Checked in", "Strong signal")],
        // With the gardener, whom the camera saw at the same time.
        "sidegate": [.set(10, 22, 0, "With the gardener’s code"), .saw(10, 23, "Gate opened", "For 10 seconds", .notice), .set(10, 25, 1, "By itself, after 2 minutes", .lux),
                     .set(11, 7, 0, "From the inside"), .saw(11, 8, "Gate opened", "For 15 seconds", .notice), .set(11, 10, 1, "By itself, after 2 minutes", .lux)],
        "bathwindow": [.set(7, 28, 0, "To let the steam out", .lux), .set(8, 5, 1, "The air was clear again", .lux), .saw(12, 30, "Checked in", "Strong signal"),
                       .set(13, 6, 0, "At the window"), .set(13, 40, 1, "Nobody was in the room", .lux)],
        "bedwindow": [.set(8, 5, 0, "To let fresh air in", .lux), .set(9, 0, 1, "Before the room got cold", .lux), .saw(12, 30, "Checked in", "Strong signal"),
                      .set(16, 20, 0, you), .set(17, 15, 1, "Before the heating came on", .lux)],
        "kitchenwindow": [.set(8, 5, 0, "At the window"), .set(8, 40, 1, "Rain was on its way", .lux), .set(12, 15, 0, "At the window"), .set(12, 55, 1, you),
                          .set(18, 50, 0, "To let the steam out", .lux), .set(19, 32, 1, "The air was clear again", .lux)],
        "hall": [.set(7, 20, 0.6, wall), .set(17, 20, 0.6, wall), .set(18, 30, 0, "Nobody was there", .lux)],
    ]

    /// Whether a window was open this many minutes ago.
    static func wasOpen(_ window: Device.ID, _ ago: Int, now: Int) -> Bool {
        var sets = (day[window] ?? []).compactMap { was in was.setting.map { (ago: (now - was.minute + 1440) % 1440, to: $0) } }
        sets += (lately[window] ?? []).compactMap { entry in entry.was.setting.map { (entry.ago, $0) } }
        // The latest before then, or else what it was before the first of them.
        if let last = sets.filter({ $0.ago >= ago }).min(by: { $0.ago < $1.ago }) { return last.to == 0 }
        return sets.max { $0.ago < $1.ago }?.to == 1
    }
}

private extension Room {
    /// The same room, with the last day of each device filled in: what its scenes
    /// did, and what happened between them. The power goes with it, and what the
    /// scenes don't mention stays as it is.
    var withHistory: Room {
        var room = self
        let now = House.minute(of: House.clock)
        for index in devices.indices {
            let device = devices[index]
            // Oldest first, each this many minutes ago.
            var past: [(ago: Int, was: Past)] = (Past.day[device.id] ?? []).map { ((now - $0.minute + 1440) % 1440, $0) }
            past += scenes.compactMap { scene in
                scene.settings[device.id].map { ((now - scene.minute + 1440) % 1440, .set(0, scene.minute, $0, "By the \(scene.name) scene")) }
            }
            past += Past.lately[device.id] ?? []
            if device.kind == .floor {
                past.removeAll { $0.ago < 50 }
                past += [(31, .set(0, 0, 0.67, "By you, from this phone")), (19, .saw(0, 0, "Window opened", "In the bathroom", .notice)),
                         (14, .saw(0, 0, "Using extra power", "Past its usual 190 W", .alert)), (2, .saw(0, 0, "Window left open", "Lux is holding it at 24°", .lux))]
            }
            past.sort { $0.ago > $1.ago }
            if device.air != nil {
                room.devices[index].live(through: past, window: ["bathroom": "bathwindow", "bedroom": "bedwindow", "kitchen": "kitchenwindow"][id], now: now)
                continue
            }

            // Anything that left it as it was didn't happen.
            var setting = past.last { $0.was.setting != nil }?.was.setting ?? device.setting
            past = past.filter { entry in
                guard let to = entry.was.setting else { return true }
                defer { setting = to }
                return to != setting
            }
            // You set it to what it is now.
            if setting != device.setting {
                let last = past.last?.ago ?? 60
                past.append((max(1, min(24, last / 2)), .set(0, 0, device.setting, "By you, from this phone")))
            }
            if device.isOn, !device.isHigh, let last = past.last?.ago, last > 3 {
                let how = switch device.kind {
                case .lock: ["kitchendoor": "Battery at 91%", "sidegate": "Battery at 67%"][device.id] ?? "Battery at 84%"
                case .garage, .window, .camera: "Strong signal"
                default: "Using its usual power"
                }
                past.append((min(6, last / 2), .saw(0, 0, Device.Event.allNormal, how, .lux)))
            }

            room.devices[index].events = past.suffix(Device.remembered).map { ago, was in
                Device.Event(minutesAgo: ago, title: was.title ?? device.title(at: was.setting ?? 0), detail: was.detail, kind: was.kind, visitor: was.visitor)
            }
            guard device.kind != .floor else { continue }

            // The last hour, a reading a minute.
            let sets = past.compactMap { entry in entry.was.setting.map { (ago: entry.ago, to: $0) } }
            let restless = Device.restless(device.kind)
            // Doors and windows use so little that they'd all look the same.
            let shift = device.kind.isOpening ? Double(index) * 5.3 : Double(device.id.count) * 3
            let visits = past.filter { $0.was.visitor != nil }.map(\.ago)
            let moves = device.kind.isOpening ? sets.map(\.ago) : []
            var power = (0..<60).map { minute -> Double in
                let to = sets.last { $0.ago >= 59 - minute }?.to ?? sets.first?.to ?? device.setting
                let t = Double(minute) + shift
                let wave = 1 + restless * (sin(t / 4.6) + 0.45 * sin(t / 1.9) + 0.3 * sin(t / 0.83))
                guard to > 0 || device.kind.isOpening else { return 0 }
                let steady = device.fullPower.map { $0 * to } ?? device.draw
                // A camera works harder while there's something to see.
                var busy = 0.0
                for ago in visits {
                    let off = Double(59 - minute - ago) / 1.5
                    busy += 5.5 * exp(-off * off)
                }
                for ago in moves {
                    let off = Double(59 - minute - ago) / 1.5
                    busy += 1.2 * exp(-off * off)
                }
                return steady * wave + busy
            }
            // Nothing jumps from one reading to the next.
            for _ in 0..<2 {
                power = power.indices.map { (power[max($0 - 1, 0)] + 2 * power[$0] + power[min($0 + 1, 59)]) / 4 }
            }
            room.devices[index].power = power
            room.devices[index].settlePower()
        }
        room.fillScenes()
        return room
    }
}

private extension Device {
    /// A climate's last day: the room getting warmer and colder as it was told
    /// to, and through an open window.
    mutating func live(through past: [(ago: Int, was: Past)], window: Device.ID?, now: Int) {
        guard let old = air else { return }
        let sets = past.compactMap { entry in entry.was.setting.map { (ago: entry.ago, to: $0) } }
        guard let latest = sets.last?.to else { return }
        // Before the first of them it was the same as it is after the last.
        func target(_ ago: Int) -> Double? {
            let to = sets.last { $0.ago >= ago }?.to ?? latest
            return to > 0 ? Air.degrees(at: to) : nil
        }
        var arrivals: [(ago: Int, was: Air.Arrival)] = [], power = power
        let air = Air(hold: old.hold, minute: now, target: target) { ago in
            window.map { Past.wasOpen($0, min(ago, 24 * 60), now: now) } ?? false
        } onMinute: { ago, watts in
            // The last hour. It goes up and down a little, like everything else.
            guard ago < power.count else { return }
            let t = Double(power.count - ago)
            power[power.count - 1 - ago] = watts * (1 + 0.05 * (sin(t / 4.6) + 0.45 * sin(t / 1.9)))
        } onArrival: { arrivals.append(($0, $1)) }
        self.air = air
        isOn = latest > 0
        level = latest > 0 ? latest : level

        var setting = latest
        var all: [(ago: Int, event: Event)] = past.compactMap { ago, was in
            // Anything that left it as it was didn't happen.
            if let to = was.setting {
                defer { setting = to }
                guard to != setting else { return nil }
            }
            return (ago, Event(minutesAgo: ago, title: was.title ?? title(at: was.setting ?? 0), detail: was.detail, kind: was.kind))
        }
        all += arrivals.filter { $0.ago < 24 * 60 }.map { ($0.ago, Event($0.was, minutesAgo: $0.ago)) }
        all.sort { $0.ago > $1.ago }
        if !air.isDraughty, air.wait == nil, let last = all.last?.ago, last > 3 {
            let ago = min(6, last / 2)
            all.append((ago, Event(minutesAgo: ago, title: Event.allNormal, detail: "Using its usual power", kind: .lux)))
        }
        events = all.suffix(Self.remembered).map(\.event)
        self.power = power
        settlePower()
    }
}
