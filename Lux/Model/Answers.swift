import Foundation

/// What Lux says back, in a sentence, and the card that shows the rest.
struct Answer {
    enum Card {
        /// Every room, with a circle for each of its devices.
        case home
        /// Devices, to set right there. After Lux has changed some, how they
        /// were before.
        case devices([Device.ID], before: [Device.ID: Double] = [:])
        /// Where the power goes, in a room or the whole home.
        case power(Room.ID?)
        /// Something that's using too much, and the window that's why.
        case trouble(Device.ID, cause: Device.ID?)
        /// Everything that locks or shuts, and the ones that weren't.
        case ways([Device.ID])
        /// How warm every room is.
        case warmth
        /// The same for one, and what's letting the heat out.
        case climate(Room.ID, cause: Device.ID?)
        /// What's coming up, soonest first.
        case day([Plan])
        /// One scene, with all it does.
        case scene(Plan)
        /// What the cameras noticed, latest first.
        case seen([Device.Event])
        case cameras
        /// Things to ask instead.
        case ideas
    }

    /// A scene, and the room it's in.
    struct Plan: Identifiable {
        var room: Room.ID
        var scene: RoomScene.ID
        var id: String { room + scene }
    }

    var text: String
    var card: Card?
    /// The same words, true to how the home is by now. What it did or saw can't
    /// change, so then there's only the text.
    var now: ((House) -> String)?
}

/// Answers questions about the home by looking for words it knows and reading
/// the answer off the house. It isn't a language model: a real one would take
/// the place of `answer(to:)`, with the house as what it knows.
extension House {
    /// A few things worth asking right now.
    var ideas: [String] {
        let hour = minute / 60
        var ideas = ["What’s on right now?", hour < 11 ? "How warm is it?" : "Is everything locked?"]
        if let high = devices.first(where: \.isHigh) {
            ideas.append("Why is the \(place(of: high).lowercased()) using so much power?")
        } else {
            ideas.append(hour >= 17 ? "What’s next tonight?" : "What happened today?")
        }
        return ideas
    }

    /// Names it should know when it hears them.
    var names: [String] {
        rooms.map(\.name) + devices.map(\.name) + rooms.flatMap(\.scenes).map(\.name) + ["Lux"]
    }

    /// `last` is what it said before, so "turn it off" is about the same thing.
    func answer(to question: String, after last: Answer? = nil) -> Answer {
        let subjects = subjects(of: last?.card), asked = Asked(question, in: self, after: subjects)

        if asked.starts("undo"), case .devices(let ids, let before)? = last?.card, !before.isEmpty {
            return undo(before, on: ids)
        }
        if asked.isOnly("", "hello", "hi", "good morning", "good afternoon", "good evening") { return Answer(text: "Hello. What would you like to know?", card: .ideas) }
        if asked.isOnly("thanks", "thank you") { return Answer(text: "Any time.") }
        if asked.has("what can you", "help") { return Answer(text: "Ask me about your home, or tell me what to change.", card: .ideas) }
        if let answer = act(on: asked) { return answer }

        var answer = lookUp(asked)
        switch answer.card {
        case nil, .seen, .ideas: break
        default: answer.now = { house in house.lookUp(Asked(question, in: house, after: subjects)).text }
        }
        return answer
    }

    /// Reads the answer off the house, and leaves everything as it is.
    private func lookUp(_ asked: Asked) -> Answer {
        if asked.has("why") || asked.has("wrong", "problem", "issue", "alert"), let high = asked.devices.first(where: \.isHigh) ?? devices.first(where: \.isHigh) {
            return explain(high)
        }
        if asked.has("package", "parcel", "delivery"), !asked.has("who") {
            guard let latest = sightings.last(where: { $0.title.contains("Package") }) else { return Answer(text: "No package today.") }
            return Answer(text: "Yes. A package was left at the front door at \(latest.time).", card: .seen([latest]))
        }
        if (asked.has("visitor", "visitors", "happened", "happen", "today", "see", "saw") && !asked.has("power", "energy")) || (asked.isWho && asked.has("door", "outside", "came", "come", "there")) { return seen(asked) }
        if asked.has("blind", "blinds", "shades") { return blinds(asked) }
        if asked.has("camera", "cameras", "footage") {
            if asked.has("on", "off"), asked.devices.count == 1 { return status(of: asked.devices[0]) }
            guard !cameras.isEmpty else { return Answer(text: "There are no cameras.") }
            let on = cameras.count(where: \.isOn)
            return Answer(text: on == cameras.count ? "All \(on) cameras are watching." : "\(on) of \(cameras.count) cameras are watching.", card: .cameras)
        }
        if asked.devices.count == 1, let one = asked.devices.first, one.kind.isOpening { return status(of: one) }
        if asked.has("locked", "lock", "unlocked", "secure", "safe", "security", "door", "doors", "window", "windows", "garage", "gate") { return security(asked) }
        if asked.has("power", "energy", "electricity", "using", "watts", "usage", "expensive") { return power(asked) }
        if asked.has("warm", "cold", "hot", "temperature", "heating", "heat", "climate", "degrees") { return warmth(asked) }
        if asked.has("scene", "scenes", "next", "tonight", "schedule", "evening", "morning", "later", "when") { return scenes(asked) }
        if asked.has("running", "started"), asked.scene(in: rooms) != nil { return scenes(asked) }
        if asked.has("okay", "ok", "alright", "fine", "status") || (asked.has("how") && asked.has("house", "home")) { return summary }
        if asked.has("on", "off", "running", "lights", "light", "lamp", "lamps", "dark", "bright") || asked.room != nil || !asked.devices.isEmpty { return running(asked) }
        return Answer(text: "I can’t answer that yet. Try one of these.", card: .ideas)
    }

    /// What an answer was about.
    private func subjects(of card: Answer.Card?) -> [Device.ID] {
        switch card {
        case .devices(let ids, _), .ways(let ids): ids
        case .trouble(let id, let cause): [id, cause].compactMap(\.self)
        case .climate(let room, let cause): [rooms.first { $0.id == room }?.climate?.id, cause].compactMap(\.self)
        default: []
        }
    }

    // MARK: Doing things

    /// "Turn off the kitchen", "dim the lights to 30%", "lock the front door".
    private func act(on asked: Asked) -> Answer? {
        if asked.starts("unlock") {
            let named = asked.devices.filter { $0.kind == .lock }.map(\.id)
            return Answer(text: "I don’t unlock doors from a message. You can do it here.", card: .devices(named.isEmpty ? ids { $0.kind == .lock } : named))
        }
        if asked.starts("lock") {
            // The ones it names, or all of them.
            let named = asked.devices.filter { $0.kind == .lock }
            let doors = named.isEmpty ? unlocked : named.filter(\.isOpen)
            guard !doors.isEmpty else {
                let all = named.isEmpty ? devices.filter { $0.kind == .lock } : named
                return already(all, "locked")
            }
            return change(doors, to: { _ in 1 }, saying: "locked")
        }
        if let answer = moveBlinds(asked) { return answer }
        if asked.starts("close", "shut", "open") {
            var chosen = asked.devices.filter { $0.kind.isOpening }
            if chosen.isEmpty, asked.has("window", "windows") { chosen = openings.filter { $0.kind == .window } }
            if chosen.isEmpty, asked.has("garage") { chosen = openings.filter { $0.kind == .garage } }
            if !chosen.isEmpty {
                if asked.starts("open") { return Answer(text: "I don’t open doors or windows from a message. You can do it here.", card: .devices(chosen.map(\.id))) }
                let changing = chosen.filter(\.isOpen)
                guard !changing.isEmpty else { return already(chosen, "closed") }
                return change(changing, to: { _ in 1 }, saying: "closed")
            }
        }
        if let (room, scene) = asked.scene(in: rooms),
           asked.starts("start", "run", "play") || asked.isOnly(scene.name.lowercased(), "\(scene.name.lowercased()) time")
            || (asked.starts("turn", "switch", "end", "stop") && asked.has("scene")) {
            let runs = !asked.has("off", "end", "stop"), place = room.name.lowercased(), card = Answer.Card.scene(.init(room: room.id, scene: scene.id))
            guard scene.isRunning != runs else { return Answer(text: "\(scene.name) \(runs ? "is already" : "isn’t") running in the \(place).", card: card) }
            toggleScene(scene.id, in: room.id)
            func words(_ isRunning: Bool) -> String { "\(scene.name) \(isRunning ? "is on" : "has ended") in the \(place)." }
            return Answer(text: words(runs), card: card) { house in
                words(house.rooms.first { $0.id == room.id }?.scenes.first { $0.id == scene.id }?.isRunning ?? runs)
            }
        }
        if let answer = adjust(asked) { return answer }
        guard asked.starts("turn", "switch"), asked.has("on", "off") else { return nil }
        let isOn = !asked.has("off")
        var chosen = asked.devices, kept: Device?
        if chosen.isEmpty, asked.has("lights", "light", "lamps") || asked.room != nil || (!isOn && asked.has("everything", "all")) {
            chosen = asked.has("lights", "light", "lamps") ? asked.area.filter { $0.kind == .light } : asked.area
            // Not the fridge, unless you name it.
            if !isOn {
                kept = chosen.first { $0.isKeptOn && $0.isOn }
                chosen.removeAll(where: \.isKeptOn)
            }
        }
        let heating = asked.has("heating", "heat", "climate")
        if heating { chosen = asked.area.filter { $0.kind == .climate } }
        // Doors and windows aren't on or off, and cameras and the heating only
        // change when you name them.
        chosen = chosen.filter { !($0.kind.isOpening || (($0.kind == .camera || $0.kind == .climate) && asked.devices.isEmpty && !heating)) }
        guard !chosen.isEmpty else { return Answer(text: "I couldn’t tell which one you mean. Try its name, or its room.") }
        let changing = chosen.filter { $0.isOn != isOn }
        guard !changing.isEmpty else { return already(chosen, isOn ? "on" : "off") }
        var answer = change(changing, to: { isOn ? $0.level ?? 1 : 0 }, saying: isOn ? "on" : "off")
        if let kept {
            let ending = " The \(kept.name.lowercased()) stays on.", now = answer.now
            answer.text += ending
            answer.now = { (now?($0) ?? "") + ending }
        }
        return answer
    }

    /// Who it's about: "The pendants are", "7 devices are".
    private func subject(_ devices: [Device]) -> String {
        guard devices.count > 3 else {
            return "The \(Self.list(devices.map { called($0) })) \(devices.count > 1 || devices[0].isMany ? "are" : "is")"
        }
        if devices.allSatisfy({ $0.kind == .climate }) { return "Every room’s climate is" }
        return "\(devices.count) \(devices.allSatisfy { $0.kind == .light } ? "lights" : "devices") are"
    }

    private func already(_ devices: [Device], _ what: String) -> Answer {
        let ids = devices.map(\.id), text = "\(subject(devices)) already \(what).", settings = settings(of: ids)
        return Answer(text: text, card: .devices(ids)) { $0.left(settings, of: ids, text, what) }
    }

    private func settings(of ids: [Device.ID]) -> [Device.ID: Double] {
        Dictionary(uniqueKeysWithValues: ids.compactMap { id in self[device: id].map { (id, $0.setting) } })
    }

    /// What Lux said it did, less any that have been changed by hand since.
    private func left(_ settings: [Device.ID: Double], of ids: [Device.ID], _ text: String, _ what: String) -> String {
        let all = ids.compactMap { self[device: $0] }, still = all.filter { abs($0.setting - (settings[$0.id] ?? 0)) < 0.001 }
        guard still.count < all.count else { return text }
        if all.count == 1 { return isNow(all[0]) }
        return still.isEmpty ? "None of them are \(what) any more." : "\(subject(still)) \(what)."
    }

    /// "The bathroom window is closed", "The pendants are set to 40%".
    private func isNow(_ device: Device) -> String {
        "\(subject([device])) \(device.isOn && device.level != nil && device.kind != .blinds ? "set to \(device.status)" : device.status.lowercased())."
    }

    /// Changes them, and remembers how they were.
    private func change(_ devices: [Device], to setting: (Device) -> Double, saying what: String) -> Answer {
        let before = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0.setting) })
        put(Dictionary(uniqueKeysWithValues: devices.map { ($0.id, setting($0)) }))
        let ids = devices.map(\.id), text = "\(subject(devices)) \(what).", after = settings(of: ids)
        return Answer(text: text, card: .devices(ids, before: before)) { $0.left(after, of: ids, text, what) }
    }

    /// Sets several devices at once.
    func put(_ settings: [Device.ID: Double]) {
        for (id, setting) in settings {
            guard var device = self[device: id] else { continue }
            device.set(to: setting)
            device.noteChange()
            self[device: id] = device
        }
        feelDraughts()
    }

    private func moveBlinds(_ asked: Asked) -> Answer? {
        guard asked.has("blind", "blinds", "shades"), asked.starts("close", "open", "raise", "lower", "shut") else { return nil }
        let chosen = asked.area.filter { $0.kind == .blinds }, isDown = !asked.starts("open", "raise")
        guard !chosen.isEmpty else { return blinds(asked) }
        let changing = chosen.filter { $0.setting != (isDown ? 1 : 0) }
        guard !changing.isEmpty else { return already(chosen, isDown ? "closed" : "open") }
        return change(changing, to: { _ in isDown ? 1 : 0 }, saying: isDown ? "closed" : "open")
    }

    /// Something set to an amount, or a bit up or down.
    private func adjust(_ asked: Asked) -> Answer? {
        let step: Double? = asked.has("up", "warmer", "louder", "brighter", "higher") ? 1 : asked.has("down", "cooler", "colder", "quieter", "darker", "lower") ? -1 : nil
        guard !asked.has("off"), asked.starts("set", "dim", "brighten", "turn", "make", "put", "lower", "raise"), asked.number != nil || step != nil || asked.starts("dim", "brighten") else { return nil }

        let isWarmth = asked.has("heating", "heat", "climate", "temperature", "degrees", "warmer", "cooler", "colder")
            || (asked.number.map { (16...28).contains($0) } == true && !asked.isPercent && asked.devices.isEmpty && !asked.has("lights", "light", "lamps"))
        let area = asked.area
        var chosen = asked.devices.filter { $0.level != nil }
        if isWarmth, chosen.isEmpty { chosen = area.filter { $0.kind == .climate } }
        if chosen.isEmpty {
            let kind: Device.Kind = asked.has("speaker", "speakers", "music", "volume", "louder", "quieter") ? .speaker : .light
            chosen = area.filter { $0.kind == kind }
            // Only the ones that are on, unless none are.
            if asked.room == nil, asked.devices.isEmpty, chosen.contains(where: \.isOn) { chosen = chosen.filter(\.isOn) }
        }
        guard !chosen.isEmpty else { return nil }

        func setting(_ device: Device) -> Double {
            let isWarmed = device.kind == .climate || device.kind == .floor
            if let number = asked.number, step == nil || asked.has("to") {
                return isWarmed && !asked.isPercent ? min(max(Air.level(for: number), 0), 1) : min(max(number / 100, 0), 1)
            }
            if asked.starts("dim") { return 0.3 }
            if asked.starts("brighten") { return 1 }
            let by = isWarmed ? Air.level(for: Air.lowest + 1) : 0.2
            return min(max((device.level ?? 0) + (step ?? 1) * by, 0.05), 1)
        }
        var first = chosen[0]
        first.set(to: setting(first))
        let isSame = Set(chosen.map(setting)).count == 1
        return change(chosen, to: setting, saying: isSame ? "set to \(first.status.replacing(" down", with: ""))" : "turned \(step == 1 ? "up" : "down")\(isWarmth ? " by 1°" : "")")
    }

    // MARK: Looking things up

    /// "The front door is locked, since 5:45 PM."
    private func status(of device: Device) -> Answer {
        var text = "The \(device.name.lowercased()) \(device.isMany ? "are" : "is") "
        text += device.kind.isOpening ? device.status.lowercased() : device.isOn ? "on" : "off"
        if let time = since(device) { text += ", since \(time)" }
        return Answer(text: text + ".", card: .devices([device.id]))
    }

    /// When it was last set to what it is now, if that was today.
    func since(_ device: Device) -> String? {
        let title = device.title(at: device.setting)
        guard let event = device.events.last(where: { $0.title == title }), Calendar.current.isDate(event.date, inSameDayAs: now), event.minutesAgo(at: now) > 1 else { return nil }
        return event.time
    }

    /// Puts back what Lux has just changed.
    func undo(_ before: [Device.ID: Double], on ids: [Device.ID]) -> Answer {
        put(before)
        return Answer(text: "Everything is back to how it was.", card: .devices(ids))
    }

    private func explain(_ device: Device) -> Answer {
        let room = place(of: device)
        let text = "The \(device.name.lowercased()) is using \(device.watts.watts). "
        if device.kind == .floor || device.kind == .climate, let window = open.first(where: { $0.room == room }) {
            return Answer(text: text + "The \(window.name.lowercased()) is open, so the heat is getting out.", card: .trouble(device.id, cause: window.id))
        }
        if device.kind == .floor || device.kind == .climate, let window = openings.first(where: { $0.kind == .window && $0.room == room && $0.isOn }),
           let last = window.events.last, last.title == window.title(at: 1), last.minutesAgo(at: now) < 15 {
            return Answer(text: text + "The \(window.name.lowercased()) was open, so it’s still warming the room back up.", card: .trouble(device.id, cause: nil))
        }
        return Answer(text: text + "It’s usually under \(device.usual.upperBound.watts).", card: .trouble(device.id, cause: nil))
    }

    /// How the home is, in a line.
    private var summary: Answer {
        if let high = devices.first(where: \.isHigh) {
            var answer = explain(high)
            if case .trouble(_, let cause?) = answer.card, let window = self[device: cause] {
                answer.text = "The \(window.name.lowercased()) is open, so the \(high.name.lowercased()) is working hard."
            }
            answer.text = "One thing needs you. " + answer.text
            return answer
        }
        guard unlocked.isEmpty, open.isEmpty else { return security(nil) }
        let area = devices.filter { !$0.kind.isOpening && $0.kind != .climate }
        return Answer(text: "All is well. \(area.count(where: \.isOn)) of \(area.count) devices are on.", card: .home)
    }

    private func security(_ asked: Asked?) -> Answer {
        guard !openings.isEmpty else { return Answer(text: "There are no doors or windows to watch.") }
        let problems = unlocked.map { "the \($0.name.lowercased()) is unlocked" } + open.map { "the \($0.name.lowercased()) is open" }
        // "Is anything open?" is a yes when something is, "is it all shut?" a no.
        let isQuestion = asked?.starts("is", "are", "did", "do", "have", "has") == true, isWhetherOpen = asked?.has("open", "unlocked") == true
        guard !problems.isEmpty else { return Answer(text: (isQuestion ? isWhetherOpen ? "No. " : "Yes. " : "") + "Everything is locked and closed.", card: .ways([])) }
        let which = problems.count > 2 ? "\(problems.count) are open" : Self.list(problems)
        return Answer(text: "\(isQuestion ? isWhetherOpen ? "Yes. " : "Not quite. " : "")\(Self.sentence(which)).", card: .ways((unlocked + open).map(\.id)))
    }

    private func power(_ asked: Asked) -> Answer {
        let area = asked.area
        guard let first = area.max(by: { $0.watts < $1.watts }), first.watts > 0 else { return Answer(text: "Nothing is using power there.") }
        let total = area.reduce(0) { $0 + $1.watts }
        let what = first.kind == .climate && asked.room != nil ? "heating" : "the \(called(first))"
        let text = "\(asked.room.map { "The \($0.name.lowercased())" } ?? "Your home") is using \(total.roughWatts)"
        return Answer(text: text + (first.watts > total / 2 ? ", most of it for \(what)." : ". \(Self.sentence(what)) uses the most."), card: .power(asked.room?.id))
    }

    private func warmth(_ asked: Asked) -> Answer {
        if let room = asked.room, let climate = room.climate, let air = climate.air {
            let window = climate.isLosingHeat ? open.first { $0.room == room.name } : nil
            let text = "It’s \(air.temperature.rounded().degrees) in the \(room.name.lowercased())."
            return Answer(text: text + (window.map { " The \($0.name.lowercased()) is open, so it’s losing heat." } ?? ""), card: .climate(room.id, cause: window?.id))
        }
        let all = rooms.compactMap { $0.climate?.air?.temperature.rounded() }
        guard let low = all.min(), let high = all.max() else { return Answer(text: "Nothing here knows how warm it is.") }
        let inside = "\(low == high ? low.degrees : "\(low.degrees) to \(high.degrees)") inside", outside = "\(Air.outside(at: minute).rounded().degrees) outside"
        return Answer(text: asked.has("outside") ? "It’s \(outside), and \(inside)." : "It’s \(inside), and \(outside).", card: .warmth)
    }

    private func blinds(_ asked: Asked) -> Answer {
        let blinds = asked.area.filter { $0.kind == .blinds }
        guard !blinds.isEmpty else { return Answer(text: "There are no blinds in the \(asked.room?.name.lowercased() ?? "home").") }
        let down = blinds.count(where: \.isOn), all = blinds.count == 2 ? "both" : "all"
        let words = blinds.map { "\($0.isOn ? "down" : "up") in the \(room(of: $0.id)?.name.lowercased() ?? "home")" }
        let what = blinds.count > 1 && (down == 0 || down == blinds.count) ? "\(all) \(down == 0 ? "up" : "down")" : Self.list(words)
        return Answer(text: "The blinds are \(what).", card: .devices(blinds.map(\.id)))
    }

    private func seen(_ asked: Asked) -> Answer {
        let today = sightings.filter { $0.title != Device.Event.allNormal && Calendar.current.isDate($0.date, inSameDayAs: now) }
        guard let latest = today.last else { return Answer(text: "Nothing on the cameras today.", card: .cameras) }
        // Only people, if that's what was asked.
        let isWho = asked.isWho || asked.has("visitor", "visitors")
        let these = isWho ? today.filter { [.caller, .package, .home, .leaving, .passerby, .gardener].contains($0.visitor) } : today
        guard let last = these.last else { return Answer(text: "Nobody today.", card: .cameras) }
        return Answer(text: isWho ? "\(last.title) at \(last.time)." : "The cameras saw \(today.count == 1 ? "one thing" : "\(today.count) things") today. \(latest.title) at \(latest.time).",
                      card: .seen(Array(these.suffix(3).reversed())))
    }

    private func scenes(_ asked: Asked) -> Answer {
        // One it names, or the next in the room it names, or whatever is next.
        if let (room, scene) = asked.scene(in: rooms) { return answer(scene, in: room) }
        if let room = asked.room {
            guard let scene = room.nextScene(at: minute) else { return Answer(text: "Nothing is planned in the \(room.name.lowercased()).") }
            return answer(scene, in: room)
        }
        var coming = comingScenes
        if asked.has("tonight", "evening", "later") {
            // From five, or from now if it's already later than that.
            let from = max(minute, 17 * 60 - 1)
            coming = coming.filter { $0.scene.minute > from }.sorted { $0.scene.minute < $1.scene.minute }
            guard !coming.isEmpty else { return Answer(text: "Nothing else is planned tonight.") }
        }
        guard let next = coming.first else { return Answer(text: "Nothing is planned.") }
        let place = "in the \(next.room.name.lowercased())"
        return Answer(text: next.scene.isRunning ? "\(next.scene.name) is on \(place)." : "\(next.scene.name) is next, \(place) at \(next.scene.time).",
                      card: .day(coming.prefix(5).map { .init(room: $0.room.id, scene: $0.scene.id) }))
    }

    /// Every room's scenes, soonest first.
    private var comingScenes: [(room: Room, scene: RoomScene)] {
        var all: [(room: Room, scene: RoomScene)] = []
        for room in rooms {
            for scene in room.scenes { all.append((room, scene)) }
        }
        let now = minute
        /// Minutes from now until it runs, today or tomorrow.
        func wait(_ scene: RoomScene) -> Int { (scene.minute - now - 1 + 1440) % 1440 }
        return all.sorted { wait($0.scene) < wait($1.scene) }
    }

    private func answer(_ scene: RoomScene, in room: Room) -> Answer {
        Answer(text: "\(scene.name) \(scene.isRunning ? "is running" : "starts") in the \(room.name.lowercased())\(scene.isRunning ? "" : " at \(scene.time)").",
               card: .scene(.init(room: room.id, scene: scene.id)))
    }

    private func running(_ asked: Asked) -> Answer {
        if asked.devices.count == 1, let one = asked.devices.first { return status(of: one) }
        var area = asked.devices.isEmpty ? asked.area : asked.devices
        let isLights = asked.has("lights", "light", "lamp", "lamps", "dark", "bright")
        if asked.devices.isEmpty {
            // A shut window isn't something that's on.
            // Every room has its climate, so that isn't worth counting.
            area = area.filter { !$0.kind.isOpening && $0.kind != .climate && (!isLights || $0.kind == .light) }
        }
        if area.count == 1, let one = area.first { return status(of: one) }
        let on = area.count(where: \.isOn)
        let place = asked.rooms.isEmpty ? "" : " in the \(Self.list(asked.rooms.map { $0.name.lowercased() }))"
        let kind = isLights ? "lights" : "devices"
        // The ones that are on first.
        let these = area.filter(\.isOn) + area.filter { !$0.isOn }
        let card: Answer.Card = asked.room == nil && !isLights && asked.devices.isEmpty ? .home : .devices(these.map(\.id))
        guard on > 0 else { return Answer(text: "\(isLights ? "All the lights are off" : "Nothing is on")\(place).", card: card) }
        return Answer(text: on == area.count ? "All \(on) \(kind) are on\(place)." : "\(on) of \(area.count) \(kind) \(on == 1 ? "is" : "are") on\(place).", card: card)
    }

    /// Its name, with its room if there's another one called that.
    func called(_ device: Device) -> String {
        if device.kind == .climate { return "\(place(of: device).lowercased()) climate" }
        let isOnlyOne = devices.count { $0.name == device.name } == 1
        return isOnlyOne ? device.name.lowercased() : "\(place(of: device).lowercased()) \(device.name.lowercased())"
    }

    private func ids(_ isIncluded: (Device) -> Bool) -> [Device.ID] { devices.filter(isIncluded).map(\.id) }
    private static func list(_ words: [String]) -> String { words.formatted(.list(type: .and).locale(Locale(identifier: "en_US"))) }
    static func sentence(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }
}

private extension Device {
    /// Lights are on, a lamp is on.
    var isMany: Bool { name.hasSuffix("s") && !name.hasSuffix("ss") }
    /// It's never meant by "everything".
    var isKeptOn: Bool { name.lowercased().contains("fridge") || name.lowercased().contains("freezer") }
}

/// A question, taken apart into words, and the room and devices it names.
private struct Asked {
    private var words: [String]
    var rooms: [Room]
    var room: Room? { rooms.first }
    var devices: [Device]
    /// Everything in the rooms it names, or in the whole home.
    let area: [Device]
    /// An amount, such as the 30 in "30%".
    var number: Double?
    var isPercent: Bool

    init(_ question: String, in house: House, after last: [Device.ID]) {
        // "what's" becomes "what".
        let plain = question.lowercased().replacing("’", with: "'").replacing("'s", with: "").replacing("goodnight", with: "good night")
        let words = plain.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        self.words = words
        number = words.lazy.compactMap(Double.init).first
        isPercent = plain.contains("%") || words.contains("percent")
        let text = " " + words.joined(separator: " ") + " "

        let also = ["living": "lounge", "bathroom": "bath", "entry": "hallway"]
        rooms = house.rooms.filter { room in
            [room.name.lowercased(), room.id, also[room.id] ?? room.id].contains { text.contains(" \($0) ") }
        }
        let nicknames = ["tv": ["tv", "telly"], "fridge": ["fridge"], "floor": ["floor"], "pendants": ["pendant"],
                         "bedlamps": ["bedside lamp"], "ceiling": ["ceiling light"], "camera": ["camera"], "hall": ["hall lights"]]
        // Its windows and doors go by their full names, whatever room is named.
        area = rooms.isEmpty ? house.devices : rooms.flatMap(\.devices)
        let near = rooms.isEmpty ? area : area + house.outside.devices
        // The cameras go by less than their whole names too.
        let short = ["camera": "door camera", "gatecam": "gate camera"]
        let called = near.filter { device in [device.name.lowercased(), short[device.id]].contains { $0.map { text.contains(" \($0) ") } ?? false } }
        // "The front door camera" isn't the front door.
        let named = called.filter { device in !called.contains { $0.name.count > device.name.count && $0.name.lowercased().hasPrefix(device.name.lowercased()) } }
        // "Camera" on its own is the one at the door, and in "pool camera" it isn't.
        devices = !named.isEmpty ? named : near.filter { device in
            (nicknames[device.id] ?? []).contains { text.contains(" \($0) ") }
        }
        // "Turn it off", "is it locked".
        if devices.isEmpty, rooms.isEmpty, !Set(words).isDisjoint(with: ["it", "them", "that", "those", "these"]),
           starts("turn", "switch", "lock", "unlock", "close", "shut", "open", "dim", "brighten", "set", "make", "put", "lower", "raise")
            || (starts("is", "are") && has("on", "off", "locked", "closed", "open")) {
            devices = last.compactMap { house[device: $0] }
        }
    }

    /// The scene it names, and the room that has it.
    func scene(in rooms: [Room]) -> (Room, RoomScene)? {
        for room in rooms where self.rooms.isEmpty || self.rooms.contains(where: { $0.id == room.id }) {
            if let scene = room.scenes.first(where: { names($0.name) }) { return (room, scene) }
        }
        return nil
    }

    /// Whether these words are in the question, side by side.
    func names(_ name: String) -> Bool { " \(words.joined(separator: " ")) ".contains(" \(name.lowercased()) ") }

    /// Whether it's just this, and politeness.
    func isOnly(_ any: String...) -> Bool {
        any.contains(words.filter { !Self.polite.contains($0) }.joined(separator: " ")) || any.contains(words.joined(separator: " "))
    }

    private static let polite = ["please", "can", "could", "you", "hey", "lux"]

    /// It's about people.
    var isWho: Bool { has("who", "anyone", "someone", "anybody", "somebody") }

    func has(_ any: String...) -> Bool { any.contains { word in words.contains(word) || (word.contains(" ") && words.joined(separator: " ").contains(word)) } }

    /// The first word that isn't politeness.
    func starts(_ any: String...) -> Bool {
        guard let first = words.first(where: { !Self.polite.contains($0) }) else { return false }
        return any.contains(first)
    }
}
