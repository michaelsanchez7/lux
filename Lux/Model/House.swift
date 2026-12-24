import SwiftUI

/// Everything the app knows about the home. Made-up values for now, see
/// `SampleHouse.swift`.
@Observable
final class House {
    var rooms: [Room]
    /// The way in from outside: its cameras, doors and windows. It isn't a
    /// room, so these are only on Security.
    var outside: Room
    /// Switched on nearby, but not paired yet.
    var nearby: [Device]
    /// When you last looked at the alerts. The made-up ones start with a few new.
    var alertsSeen = House.clock.addingTimeInterval(-20 * 60)
    /// The ones you've opened. They're done with, and only in the device's own
    /// activity from then on.
    var alertsOpened: Set<Alert.ID> = []
    /// What you don't want to hear about.
    var muted = Set((UserDefaults.standard.stringArray(forKey: "muted") ?? []).compactMap(Alert.Topic.init)) {
        didSet { UserDefaults.standard.set(muted.map(\.rawValue), forKey: "muted") }
    }
    /// The time, kept to the minute, so the next scene is always the right one.
    var now = House.clock

    init(rooms: [Room], outside: Room, nearby: [Device]) {
        self.rooms = rooms
        self.outside = outside
        self.nearby = nearby
    }

    /// Everywhere a device can be.
    var places: [Room] { rooms + [outside] }

    /// Reads or changes one device, wherever it is.
    subscript(device id: Device.ID) -> Device? {
        get { devices.first { $0.id == id } }
        set {
            guard let newValue else { return }
            if let index = outside.devices.firstIndex(where: { $0.id == id }) { outside.devices[index] = newValue }
            for room in rooms.indices {
                if let index = rooms[room].devices.firstIndex(where: { $0.id == id }) {
                    rooms[room].devices[index] = newValue
                }
            }
        }
    }

    var devices: [Device] { places.flatMap(\.devices) }

    var cameras: [Device] { devices.filter { $0.kind == .camera } }

    /// What the next search finds. Nil if there's nothing left to find.
    func next(_ sought: Sought) -> Device? { nearby.first { Sought($0.kind) == sought } }
    /// The room something was removed from, which is where it goes back to.
    private var homes: [Device.ID: Room.ID] = [:]

    /// The latest of what all the cameras have seen.
    var sightings: [Device.Event] { allSightings.suffix(12) }

    /// What all the cameras have seen, oldest first, each with where it was.
    var allSightings: [Device.Event] {
        let cameras = cameras
        var seen = cameras.flatMap { camera in
            camera.events.filter { $0.title != Device.Event.allNormal }.map { event -> Device.Event in
                var event = event
                event.detail = camera.placeName
                event.camera = camera.id
                return event
            }
        }.sorted { $0.date < $1.date }
        // Nothing since, on any of them.
        let latest = cameras.compactMap(\.events.last)
        if !latest.isEmpty, latest.allSatisfy({ $0.title == Device.Event.allNormal }), var normal = latest.max(by: { $0.date < $1.date }) {
            normal.detail = "\(cameras.count) cameras watching"
            seen.append(normal)
        }
        return seen
    }

    /// Every door and window, and the garage.
    var openings: [Device] { devices.filter(\.kind.isOpening) }
    /// Doors that aren't locked.
    var unlocked: [Device] { openings.filter { $0.isOpen && $0.kind == .lock } }
    /// Windows, or the garage, standing open.
    var open: [Device] { openings.filter { $0.isOpen && $0.kind != .lock } }

    func room(of id: Device.ID) -> Room? {
        places.first { $0.devices.contains { $0.id == id } }
    }
    /// The name of where it is.
    func place(of device: Device) -> String { device.room ?? room(of: device.id)?.name ?? "" }

    func toggle(_ id: Device.ID) {
        guard var device = self[device: id] else { return }
        device.isOn.toggle()
        device.settlePower()
        device.noteChange()
        self[device: id] = device
        if device.kind == .window { feelDraughts() }
    }

    func rename(_ id: Device.ID, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != self[device: id]?.name else { return }
        self[device: id]?.name = name
        self[device: id]?.isRenamed = true
    }

    /// Out of its room, and out of every scene that sets it. What's on Security
    /// can be found again.
    func remove(_ id: Device.ID) {
        if var device = self[device: id], Sought(device.kind) != .device {
            device.isOn = true
            homes[id] = room(of: id)?.id
            nearby.append(device)
        }
        outside.devices.removeAll { $0.id == id }
        for room in rooms.indices {
            rooms[room].devices.removeAll { $0.id == id }
            for scene in rooms[room].scenes.indices { rooms[room].scenes[scene].settings[id] = nil }
        }
        // If it was an open window, nothing says it's open any more.
        feelDraughts(isNoted: false)
    }

    /// An open window lets the heat out of its room, so the climate there knows
    /// about it, and says so in its activity.
    func feelDraughts(isNoted: Bool = true) {
        for room in rooms.indices {
            guard let index = rooms[room].devices.firstIndex(where: { $0.kind == .climate }) else { continue }
            let isDraughty = open.contains { $0.kind == .window && $0.room == rooms[room].name }
            guard let air = rooms[room].devices[index].air, air.isDraughty != isDraughty else { continue }
            rooms[room].devices[index].air?.isDraughty = isDraughty
            rooms[room].devices[index].settlePower()
            guard isNoted else { continue }
            rooms[room].devices[index].note(Device.Event(title: isDraughty ? "Window opened" : "Window closed",
                                                         detail: isDraughty ? "The heat is getting out" : "The heat stays in again", kind: isDraughty ? .alert : .normal))
        }
    }

    /// Dims, opens or turns something up. Setting a level also turns it on, and
    /// all the way down turns it off. Then it keeps `last`, to come back to.
    func setLevel(_ level: Double, of id: Device.ID, last: Double) {
        guard var device = self[device: id] else { return }
        device.isOn = level > 0
        device.level = level > 0 ? level : last
        device.settlePower()
        self[device: id] = device
    }

    func finishLevel(of id: Device.ID) {
        self[device: id]?.noteChange()
    }

    func hasRoom(named name: String) -> Bool {
        rooms.contains { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// A new room, in a colour the others haven't used. All it has is its climate.
    func addRoom(named name: String) {
        let color = RoomColor.all.first { color in !rooms.contains { $0.color == color } } ?? RoomColor.all[rooms.count % RoomColor.all.count]
        let id = UUID().uuidString
        rooms.append(Room(id: id, name: name, color: color, devices: [.climate("\(id) climate", hold: 300)]))
    }

    /// Minutes since midnight.
    var minute: Int { Self.minute(of: now) }
    static func minute(of date: Date) -> Int {
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        return time.hour! * 60 + time.minute!
    }

    /// The real time. While building, `-clock 1190` starts it that many minutes
    /// past midnight, and `-clockRate 60` runs it that much faster.
    static var clock: Date {
        #if DEBUG
        let pretend = UserDefaults.standard.integer(forKey: "clock")
        if pretend > 0 {
            return Calendar.current.startOfDay(for: launch).addingTimeInterval(Double(pretend) * 60 + Date.now.timeIntervalSince(launch) * clockRate)
        }
        #endif
        return .now
    }
    #if DEBUG
    private static let launch = Date.now
    #endif
    static var clockRate: Double {
        #if DEBUG
        return max(UserDefaults.standard.double(forKey: "clockRate"), 1)
        #else
        return 1
        #endif
    }

    /// Moves the time on, and starts any scene whose time has come.
    func keepTime() {
        let before = minute
        now = Self.clock
        let passed = (minute - before + 1440) % 1440
        guard passed > 0 else { return }
        for room in rooms.indices {
            for device in rooms[room].devices.indices { rooms[room].devices[device].read(for: passed) }
        }
        for device in outside.devices.indices { outside.devices[device].read(for: passed) }
        for room in rooms {
            /// Minutes after the last look that it was due.
            func due(_ scene: RoomScene) -> Int { (scene.minute - before - 1 + 1440) % 1440 }
            // If the app has been asleep through several, only the latest counts.
            guard let scene = room.scenes.filter({ due($0) < passed }).max(by: { due($0) < due($1) }) else { continue }
            if !scene.isRunning {
                toggleScene(scene.id, in: room.id, isEarly: false)
            } else if let place = rooms.firstIndex(where: { $0.id == room.id }), let index = rooms[place].scenes.firstIndex(where: { $0.id == scene.id }) {
                // Started early, and now it's time anyway.
                rooms[place].scenes[index].isEarly = false
            }
        }
    }

    /// Moves a nearby device into a room, or outside, where Security's are.
    func pair(_ device: Device, into placeID: Room.ID) {
        let placeID = homes[device.id] ?? placeID
        guard let place = places.first(where: { $0.id == placeID }) else { return }
        nearby.removeAll { $0.id == device.id }
        // It has no past here yet.
        var device = device
        device.power = Array(repeating: 0, count: device.power.count)
        device.settlePower()
        device.events = [Device.Event(title: "Paired", detail: placeID == outside.id ? "Added to Security" : "Added to the \(place.name.lowercased())", kind: .lux)]
        if let room = rooms.firstIndex(where: { $0.id == placeID }) {
            rooms[room].devices.append(device)
            rooms[room].fillScenes()
        } else {
            outside.devices.append(device)
        }
    }

    /// Runs one of a room's scenes, or ends it. Only one runs at a time.
    func toggleScene(_ id: RoomScene.ID, in roomID: Room.ID, isEarly: Bool = true) {
        guard let room = rooms.firstIndex(where: { $0.id == roomID }),
              let index = rooms[room].scenes.firstIndex(where: { $0.id == id }) else { return }
        let runs = !rooms[room].scenes[index].isRunning
        for other in rooms[room].scenes.indices { rooms[room].scenes[other].isRunning = runs && other == index }
        guard runs else { return }
        rooms[room].scenes[index].isEarly = isEarly
        for index in rooms[room].devices.indices {
            guard let scene = rooms[room].scenes.first(where: \.isRunning), let level = scene.settings[rooms[room].devices[index].id] else { continue }
            let before = rooms[room].devices[index].setting
            rooms[room].devices[index].set(to: level)
            if rooms[room].devices[index].setting != before { rooms[room].devices[index].noteChange(by: "By the \(scene.name) scene") }
        }
    }

    /// Adds a scene, or puts a changed one in its place.
    func save(_ scene: RoomScene, in roomID: Room.ID) {
        guard let room = rooms.firstIndex(where: { $0.id == roomID }) else { return }
        if let index = rooms[room].scenes.firstIndex(where: { $0.id == scene.id }) {
            rooms[room].scenes[index] = scene
        } else {
            rooms[room].scenes.append(scene)
        }
    }

    func removeScene(_ id: RoomScene.ID, in roomID: Room.ID) {
        guard let room = rooms.firstIndex(where: { $0.id == roomID }) else { return }
        rooms[room].scenes.removeAll { $0.id == id }
    }
}

struct Room: Identifiable {
    let id: String
    var name: String
    var color: RoomColor
    /// In any order. A new room has none.
    var scenes: [RoomScene] = []
    var devices: [Device]

    /// Every room has one. It's beside the room's name, not on its list.
    var climate: Device? { devices.first { $0.kind == .climate } }
    var listed: [Device] { devices.filter { $0.kind != .climate } }
    var onCount: Int { listed.count { $0.isOn } }
    /// What everything in it uses, the climate too.
    var watts: Double { devices.reduce(0) { $0 + $1.watts } }

    var symbol: String { Self.symbol(for: name) }

    /// A room's picture goes by its name, so one added later gets one too. The
    /// usual rooms all have different ones.
    static func symbol(for name: String) -> String {
        let known: [(words: [String], symbol: String)] = [
            (["dining"], "wineglass.fill"),
            (["kitchen", "pantry"], "fork.knife"),
            (["bath", "shower", "powder", "toilet"], "bathtub.fill"),
            (["kid", "nursery", "play"], "teddybear.fill"),
            (["guest", "spare"], "suitcase.rolling.fill"),
            (["bed"], "bed.double.fill"),
            (["living", "lounge", "family", "den"], "sofa.fill"),
            (["office", "study", "work"], "lamp.desk.fill"),
            (["entry", "hall", "foyer", "door"], "door.left.hand.closed"),
            (["garage"], "car.fill"),
            (["garden", "yard", "patio", "terrace", "balcony"], "leaf.fill"),
            (["gym", "fitness"], "dumbbell.fill"),
            (["laundry", "utility"], "washer.fill"),
            (["cinema", "theater", "theatre", "movie", "media", "tv"], "popcorn.fill"),
            (["library"], "books.vertical.fill"),
            (["wine", "bar", "cellar"], "wineglass.fill"),
            (["music", "studio"], "music.note"),
            (["closet", "dressing", "wardrobe"], "hanger"),
            (["pool", "spa", "sauna"], "drop.fill"),
        ]
        // By how each word starts, so "Bathroom" counts and "Garden" isn't a den.
        let words = name.lowercased().split(separator: " ")
        return known.first { $0.words.contains { start in words.contains { $0.hasPrefix(start) } } }?.symbol ?? "chair.lounge.fill"
    }

    /// The next scene to come up, today or tomorrow.
    func nextScene(at minute: Int) -> RoomScene? {
        scenes.filter { $0.minute > minute }.min { $0.minute < $1.minute } ?? scenes.min { $0.minute < $1.minute }
    }

    /// The scenes around now, day after day without an end: some that have run,
    /// the next one, and some still to come. A scene comes round again each day.
    func stops(at now: Date, back: Int = 3, ahead: Int = 4) -> [RoomScene.Stop] {
        let minute = House.minute(of: now), day = scenes.sorted { $0.minute < $1.minute }, count = day.count
        guard let next = nextScene(at: minute), let index = day.firstIndex(where: { $0.id == next.id }) else { return [] }
        let today = Int(Calendar.current.startOfDay(for: now).timeIntervalSinceReferenceDate / 3600 + 12) / 24
        let first = (next.minute > minute ? today : today + 1) * count + index
        var stops = (-back...ahead).map { step in
            RoomScene.Stop(scene: day[(first + step) % count], day: (first + step) / count, step: step)
        }
        // The one that's running: the last to come round, or the one coming up
        // if it was started early.
        if let running = scenes.first(where: \.isRunning) {
            let order = running.isEarly ? [0, -1] + Array(1...ahead) : (1...back).map { -$0 }
            if let step = order.first(where: { stops[$0 + back].scene.id == running.id }) { stops[step + back].isOn = true }
        }
        return stops
    }

    /// Every scene sets every device in the room. One that a scene doesn't know
    /// yet goes in as it's set now. If the scene turns off everything else like
    /// it, it's off there too, so a new lamp doesn't come on at bedtime.
    mutating func fillScenes() {
        for scene in scenes.indices {
            let known = scenes[scene].settings
            for device in devices where known[device.id] == nil {
                let alike = [.light, .speaker, .tv].contains(device.kind) ? devices.filter { $0.kind == device.kind }.compactMap { known[$0.id] } : []
                scenes[scene].settings[device.id] = !alike.isEmpty && alike.allSatisfy { $0 == 0 } ? 0 : device.setting
            }
        }
    }

    /// One day of scenes: today's, and the next if that's tomorrow.
    func day(at now: Date) -> [RoomScene.Stop] {
        let stops = stops(at: now, back: max(scenes.count, 3), ahead: max(scenes.count, 4))
        guard let next = stops.first(where: { $0.step == 0 }) else { return [] }
        let today = next.scene.minute > House.minute(of: now) ? next.day : next.day - 1
        return stops.filter { $0.day == today || $0.step == 0 || $0.isOn }
    }

    /// What a scene does, in a few words. If that's too long, the first of
    /// them and how many more there are.
    func words(for scene: RoomScene, atMost length: Int = .max) -> String {
        let all = devices.compactMap { device in scene.settings[device.id].map { device.words(at: $0) } }
        guard !all.isEmpty else { return "Nothing set yet" }
        for count in stride(from: all.count, to: 0, by: -1) {
            let words = all.prefix(count).joined(separator: ", ") + (count < all.count ? " and \(all.count - count) more" : "")
            if words.count <= length || count == 1 { return words.prefix(1).uppercased() + words.dropFirst() }
        }
        return ""
    }
}

/// Several devices set at once, at a time of day, such as "Evening".
struct RoomScene: Identifiable {
    var id = UUID().uuidString
    var name: String
    /// Minutes since midnight.
    var minute: Int
    /// What each device in the room goes to, from 0 (off) to 1.
    var settings: [Device.ID: Double]
    /// Its own picture. Otherwise it goes by the time of day.
    var picture: String?
    var isRunning = false
    /// It was started by hand, not by the time.
    var isEarly = false

    var symbol: String { picture ?? Self.symbol(at: minute) }
    var time: String { Self.time(at: minute) }

    /// One turn of a scene: yesterday's, today's, tomorrow's.
    struct Stop: Identifiable {
        var scene: RoomScene
        var day: Int
        /// How many from the next one. Below 0 it has already run.
        var step: Int
        /// It's running now.
        var isOn = false
        var id: String { "\(scene.id) \(day)" }
    }

    static func time(at minute: Int) -> String {
        "\((minute / 60 + 11) % 12 + 1):\(minute % 60 < 10 ? "0" : "")\(minute % 60) \(minute < 720 ? "AM" : "PM")"
    }

    static func symbol(at minute: Int) -> String {
        switch minute / 60 {
        case 5..<9: "sunrise.fill"
        case 9..<17: "sun.max.fill"
        case 17..<21: "sunset.fill"
        default: "moon.fill"
        }
    }

    /// A name for one that hasn't been given any.
    static func name(at minute: Int) -> String {
        switch minute / 60 {
        case 5..<12: "Morning"
        case 12..<17: "Afternoon"
        case 17..<21: "Evening"
        default: "Night"
        }
    }
}

/// What a search is for: a camera or a way in from Security, anything else from
/// a room.
enum Sought {
    case device, camera, entryway

    init(_ kind: Device.Kind) { self = kind == .camera ? .camera : kind.isOpening ? .entryway : .device }

    var plural: String {
        switch self {
        case .device: "devices"
        case .camera: "cameras"
        case .entryway: "entryways"
        }
    }
}

struct Device: Identifiable {
    enum Kind {
        case light, climate, blinds, speaker, tv, lock, garage, window, camera, appliance, floor, plug, charger, sprinkler

        /// A way in. It's shut or open, not on or off, and `isOn` means shut.
        var isOpening: Bool { self == .lock || self == .garage || self == .window }
    }

    let id: String
    var name: String
    /// You named it, so that's what it's called everywhere.
    var isRenamed = false
    var kind: Kind
    var symbol: String
    var isOn: Bool
    /// What it looks at, if it's a camera.
    var view: CameraView?
    /// Where it looks, or the name you gave it.
    var placeName: String { isRenamed ? name : view?.place ?? name }
    /// The room a window or a door is in, where that isn't the list it's on.
    var room: String?
    /// 0 to 1, for things that dim, open or get louder. Nil if it's only on or off.
    var level: Double?
    /// The last hour of power, a reading a minute, in watts. The last is now.
    var power: [Double]
    /// What it normally uses.
    var usual: ClosedRange<Double>
    /// What it's been doing, oldest first.
    var events: [Event] = []
    /// Watts while it's on.
    var draw: Double
    /// Watts at full, for things that use less when they're turned down.
    var fullPower: Double?
    /// The air it looks after, if it's a room's climate.
    var air: Air?

    struct Event: Identifiable {
        enum Kind {
            /// Something it did, or was told to.
            case normal
            /// Something it noticed, such as a cat at the door.
            case notice
            /// Something wrong.
            case alert
            /// Something Lux did itself.
            case lux
        }
        static let allNormal = "All normal"

        let id = UUID()
        var date: Date
        var title: String
        var detail: String
        var kind: Kind
        /// Something you just did here.
        var isYours: Bool
        /// Who a camera saw, if that can be shown again.
        var visitor: Visitor?
        /// The camera that saw it, where that isn't clear.
        var camera: Device.ID?

        init(minutesAgo: Int = 0, title: String, detail: String, kind: Kind = .normal, isYours: Bool = false, visitor: Visitor? = nil) {
            date = House.clock.addingTimeInterval(-60 * Double(minutesAgo))
            self.title = title
            self.detail = detail
            self.kind = kind
            self.isYours = isYours
            self.visitor = visitor
        }

        /// The room is as warm as it was set to.
        init(_ arrival: Air.Arrival, minutesAgo: Int = 0) {
            self.init(minutesAgo: minutesAgo, title: "\(arrival.wasCooling ? "Cooled to" : "Reached") \(arrival.target.degrees)", detail: "Took \(Air.length(arrival.minutes))")
        }

        func minutesAgo(at now: Date) -> Int { max(0, Int((now.timeIntervalSince(date) / 60).rounded(.down))) }
        var time: String { RoomScene.time(at: House.minute(of: date)) }
    }

    /// Brings the latest reading in line with how it's set.
    mutating func settlePower() {
        if air != nil {
            let target = isOn ? degrees : nil
            air?.aim(at: target, minute: House.minute(of: House.clock))
            draw = air?.watts ?? 0
        } else if let fullPower, let level { draw = fullPower * level }
        let last = power.count - 1
        power[last] = watts
        power[last - 1] = (power[last - 2] + watts) / 2
    }

    /// Takes the readings for the minutes that have gone by.
    mutating func read(for minutes: Int) {
        if let arrival = air?.pass(minutes, until: House.minute(of: House.clock)) { note(Event(arrival)) }
        if let air { draw = air.watts }
        for minute in 0..<min(minutes, power.count) {
            power.removeFirst()
            power.append(watts * (1 + 0.012 * sin(Double(minute) * 0.9)))
        }
        power[power.count - 1] = watts
    }

    /// What a scene would set it to now.
    var setting: Double { isOn ? level ?? 1 : 0 }

    mutating func set(to setting: Double) {
        isOn = setting > 0
        if isOn, level != nil { level = setting }
        settlePower()
    }

    /// In the middle of a sentence, such as "blinds closed".
    func words(at setting: Double) -> String {
        var device = self
        device.set(to: setting)
        let name = name.lowercased()
        return switch kind {
        case .blinds: setting == 0 ? "blinds open" : setting > 0.95 ? "blinds closed" : "blinds \(device.status)"
        case .lock: "\(name) \(setting == 0 ? "unlocked" : "locked")"
        case .garage, .window: "\(name) \(setting == 0 ? "open" : "closed")"
        case .climate, .floor: setting == 0 ? "\(name) off" : "\(name) at \(device.degrees.degrees)"
        default: setting == 0 ? "\(name) off" : level == nil ? "\(name) on" : "\(name) at \(device.status)"
        }
    }

    /// What setting it to this is called afterwards, such as "Set to 40%".
    func title(at setting: Double) -> String {
        var device = self
        device.set(to: setting)
        return switch kind {
        case .lock: device.isOn ? "Locked" : "Unlocked"
        case .garage, .window: device.isOn ? "Closed" : "Opened"
        case .blinds: !device.isOn ? "Raised" : setting > 0.99 ? "Lowered" : "Set to \(device.status)"
        default: !device.isOn ? "Turned off" : level == nil ? "Turned on" : "Set to \(device.status)"
        }
    }

    /// How many things its activity goes back.
    static let remembered = 9

    /// Adds what was just done to its activity. If you change it again right
    /// after, that takes the first one's place, so the list doesn't fill up.
    mutating func noteChange(by who: String? = nil) {
        if who == nil, events.last?.isYours == true { events.removeLast() }
        note(Event(title: title(at: setting), detail: who ?? "By you, from this phone", isYours: who == nil))
    }

    mutating func note(_ event: Event) {
        events.append(event)
        events = events.suffix(Self.remembered)
    }

    /// Unlocked, or standing open.
    var isOpen: Bool { !isOn && kind.isOpening }
    /// Open isn't the same as off: it keeps its power.
    var hasPower: Bool { isOn || isOpen }
    var watts: Double { hasPower ? draw : 0 }
    var isHigh: Bool { hasPower && watts > usual.upperBound }
    /// It's red wherever it's shown.
    var needsYou: Bool { isHigh || isOpen || isLosingHeat }
    /// Heating a room with a window open.
    var isLosingHeat: Bool { isOn && air?.isDraughty == true }

    /// Its picture as it is now: a door or a window can be seen to be open.
    var glyph: String { isOpen ? openSymbol : symbol }
    /// The same door or window, open.
    var openSymbol: String { symbol.replacing("closed", with: "open") }

    /// The few words at the end of its row.
    var status: String {
        switch kind {
        case .lock: isOn ? "Locked" : "Unlocked"
        case .garage, .window: isOn ? "Closed" : "Open"
        case .blinds: isOn ? "\(percent) down" : "Up"
        case .climate, .floor: isOn ? degrees.degrees : "Off"
        case .camera: isOn ? "Live" : "Off"
        default: isOn ? (level == nil ? "On" : percent) : "Off"
        }
    }

    /// The label on its main button.
    var action: String {
        switch kind {
        case .lock: isOn ? "Unlock" : "Lock"
        case .garage, .window: isOn ? "Open" : "Close"
        case .blinds: isOn ? "Raise" : "Lower"
        default: isOn ? "Turn off" : "Turn on"
        }
    }

    /// What a climate or a heated floor is set to.
    var degrees: Double { Air.degrees(at: level ?? 0.5) }
    private var percent: String { (level ?? 1).formatted(.percent.precision(.fractionLength(0))) }
}
