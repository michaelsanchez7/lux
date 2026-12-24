import SwiftUI

extension EnvironmentValues {
    /// Changes what Lux said, when something on the card has made it untrue.
    @Entry var say: (Answer) -> Void = { _ in }
}

/// What goes under Lux's words. Everything on it is live, and can be changed
/// right there.
struct AnswerCard: View {
    var card: Answer.Card
    var width: CGFloat
    var onOpen: (Device.ID) -> Void
    var onAsk: (String) -> Void

    @Environment(House.self) private var house

    /// It comes in once Lux has started talking.
    static let delay = Motion.travelTime

    var body: some View {
        switch card {
        case .home: HomeCard()
        case .devices(let ids, let before): DevicesCard(ids: ids, before: before)
        case .power(let room): SharesCard(room: room, onOpen: onOpen)
        case .trouble(let id, let cause):
            if let device = house[device: id] {
                VStack(spacing: Space.s) {
                    PowerCard(device: device, title: device.name, delay: Self.delay + 0.25)
                        .frame(height: 252)
                        .environment(\.fit, .fit(width: width + 2 * Space.edge))
                        .comesIn()
                    if let cause { WayRow(id: cause, onOpen: onOpen).onCard().comesIn(2) }
                }
            }
        case .ways(let ids): WaysCard(ids: ids, onOpen: onOpen)
        case .warmth: WarmthCard(onOpen: onOpen)
        case .climate(let room, let cause): ClimateCard(room: room, cause: cause, onOpen: onOpen)
        case .day(let plans): DayCard(plans: plans)
        case .scene(let plan): SceneCard(plan: plan)
        case .seen(let events): SeenCard(events: events, width: width)
        case .cameras:
            let side = (width - Space.s) / 2
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: Space.s), count: 2), spacing: Space.s) {
                ForEach(Array(house.cameras.enumerated()), id: \.element.id) { index, camera in
                    CameraTile(camera: camera, side: side, isStill: false) { onOpen(camera.id) }.comesIn(index)
                }
            }
        case .ideas: Ideas(ideas: house.ideas, onAsk: onAsk)
        }
    }
}

/// Things to ask, to tap.
struct Ideas: View {
    var ideas: [String]
    var isShown: Bool?
    var onAsk: (String) -> Void

    var body: some View {
        VStack(spacing: Space.s) {
            ForEach(Array(ideas.enumerated()), id: \.element) { index, idea in
                let pill = Button { onAsk(idea) } label: { Pill(idea) }.buttonStyle(PressableStyle())
                if let isShown { pill.arrives(isShown, order: index + 2) } else { pill.comesIn(index) }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// A few words to tap, on a dark pill.
struct Pill: View {
    var text: String
    var symbol: String?
    init(_ text: String, symbol: String? = nil) { self.text = text; self.symbol = symbol }

    var body: some View {
        HStack(spacing: Space.s) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)) }
            Text(text)
        }
        .font(.note)
        .foregroundStyle(Color.text)
        .padding(.horizontal, 20)
        .frame(height: 44)
        .background(Color.cardRaised, in: .capsule)
    }
}

private extension View {
    /// The dark grey every card is.
    func onCard(_ radius: CGFloat = Radius.card) -> some View {
        frame(maxWidth: .infinity).background(Color.card, in: .rect(cornerRadius: radius))
    }

    /// Its place in line, from the top of the answer. A card comes first, and
    /// then what's on it.
    func comesIn(_ order: Int = 0) -> some View { arrives(order: order, delay: AnswerCard.delay) }
}

// MARK: What's on

/// The whole home at once: a line for each room, and a circle for everything in
/// it, lit if it's on. Tap one to switch it.
private struct HomeCard: View {
    /// Only these, if there are any.
    var ids: [Device.ID] = []
    @Environment(House.self) private var house

    var body: some View {
        VStack(spacing: 0) {
            let rooms = house.places.map { room in (room: room, devices: ids.isEmpty ? room.listed.filter { !$0.kind.isOpening } : room.devices.filter { ids.contains($0.id) }) }
            ForEach(Array(rooms.enumerated()), id: \.element.room.id) { index, place in
                let (room, devices) = place
                if !devices.isEmpty {
                    let size: CGFloat = devices.count > 5 ? 28 : 36
                    HStack(spacing: Space.s) {
                        Text(room.name)
                            .font(.item)
                            .foregroundStyle(devices.contains(where: \.isOn) ? Color.text : Color.textQuiet)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: Space.s)
                        ForEach(devices) { device in
                            Button { withAnimation(Motion.quick) { house.toggle(device.id) } } label: {
                                RoundIcon(symbol: device.glyph, color: room.color, isOn: device.isOn, size: size)
                                    .contentShape(.circle.inset(by: -4))
                            }
                            .buttonStyle(PressableStyle())
                            .sensoryFeedback(.impact(weight: .light), trigger: device.isOn)
                            .accessibilityLabel("\(device.name), \(device.status)")
                        }
                    }
                    .frame(height: 50)
                    .comesIn(index + 1)
                }
            }
        }
        // As far from the circles on every side.
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .onCard()
        .comesIn()
    }
}

// MARK: Devices

/// A slider for each device, the same as in a scene. More than a few would be a
/// wall of them, so then it's the rooms with circles. If Lux has just changed
/// them, that can be undone.
private struct DevicesCard: View {
    var ids: [Device.ID]
    var before: [Device.ID: Double]

    @Environment(House.self) private var house
    @Environment(\.say) private var say
    private static let most = 5

    var body: some View {
        VStack(spacing: Space.m) {
            // How warm each one is set to can't be told from a circle.
            if ids.count > Self.most, !ids.allSatisfy({ house[device: $0]?.kind == .climate }) {
                HomeCard(ids: ids)
            } else {
                VStack(spacing: Space.s) {
                    ForEach(Array(ids.enumerated()), id: \.element) { index, id in LivePill(id: id).comesIn(index + 1) }
                }
                .padding(Space.s)
                .onCard(Radius.pills)
                .comesIn()
            }
            if !before.isEmpty {
                Button {
                    withAnimation(Motion.standard) { say(house.undo(before, on: ids)) }
                } label: { Pill("Undo", symbol: "arrow.uturn.backward") }
                    .buttonStyle(PressableStyle())
                    .comesIn(ids.count + 1)
                    .transition(.blurReplace)
            }
        }
    }
}

/// One device, set right now.
private struct LivePill: View {
    var id: Device.ID
    /// If its room has been said already.
    var isAtHome = false
    @Environment(House.self) private var house

    var body: some View {
        if let device = house[device: id], let room = house.room(of: id) {
            SettingPill(device: device, color: room.color, name: isAtHome ? device.name : House.sentence(house.called(device)), setting: Binding { house[device: id]?.setting ?? 0 } set: { to in
                guard let device = house[device: id] else { return }
                if let level = device.level { house.setLevel(to, of: id, last: level) } else if (to > 0) != device.isOn { house.toggle(id) }
            }) {
                if device.level != nil { house.finishLevel(of: id) }
            }
        }
    }
}

// MARK: Power

/// Where the power goes: one bar, shared out, and who has each part of it.
private struct SharesCard: View {
    var room: Room.ID?
    var onOpen: (Device.ID) -> Void

    @Environment(House.self) private var house
    @State private var isDrawn = false
    private static let most = 4

    var body: some View {
        let area = (house.rooms.first { $0.id == room }?.devices ?? house.devices).filter { $0.watts > 0 }.sorted { $0.watts > $1.watts }
        let total = max(area.reduce(0) { $0 + $1.watts }, 1), first = area.prefix(Self.most), rest = area.dropFirst(Self.most)
        let left = rest.reduce(0) { $0 + $1.watts }

        VStack(spacing: 0) {
            GeometryReader { geo in
                let gap: CGFloat = 3, count = first.count + (rest.isEmpty ? 0 : 1), space = geo.size.width - gap * CGFloat(count - 1)
                HStack(spacing: gap) {
                    ForEach(Array(first.enumerated()), id: \.element.id) { index, device in
                        let width = max(device.watts / total * space, 3)
                        // In one room they're all one colour, so a single fade
                        // runs through them, as in the bar under its name.
                        let start = first.prefix(index).reduce(0) { $0 + $1.watts } / total * space + gap * CGFloat(index)
                        part(room == nil ? color(of: device).sweep(to: 1.55) : color(of: device).sweep(from: -start / width, to: (geo.size.width - start) / width), width)
                    }
                    if !rest.isEmpty { part(Color(hex: RoomColor.plain.light), left / total * space) }
                }
            }
            .frame(height: 12)
            // It fills from the left.
            .mask(alignment: .leading) { GeometryReader { geo in Capsule().frame(width: isDrawn ? geo.size.width : 12) } }
            .padding(.top, 20)
            .padding(.bottom, Space.s)

            ForEach(Array(first.enumerated()), id: \.element.id) { index, device in
                Button { onOpen(device.id) } label: {
                    CardLine(symbol: device.glyph, color: color(of: device), name: device.name, detail: room == nil ? house.place(of: device) : nil, value: device.watts.roughWatts)
                }
                .buttonStyle(PressableStyle())
                .comesIn(index + 1)
            }
            if !rest.isEmpty { CardLine(symbol: "ellipsis", name: "Everything else", value: left.roughWatts).comesIn(first.count + 1) }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 9)
        .onCard()
        .comesIn()
        .onAppear { withAnimation(.easeInOut(duration: 0.9).delay(AnswerCard.delay + 0.2)) { isDrawn = true } }
    }

    private func part(_ fill: some ShapeStyle, _ width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(fill).frame(width: max(width, 3))
    }

    private func color(of device: Device) -> RoomColor { device.isHigh ? .high : house.room(of: device.id)?.color ?? .lux }
}

/// A line on a card: its circle, its name, and how much on the right.
private struct CardLine: View {
    var symbol: String
    var color: RoomColor?
    var name: String
    var detail: String?
    var value: String

    var body: some View {
        HStack(spacing: 14) {
            RoundIcon(symbol: symbol, color: color ?? .plain, isOn: color != nil, size: 36)
            VStack(alignment: .leading, spacing: Space.line) {
                Text(name).font(.item).foregroundStyle(Color.text)
                if let detail { Text(detail).font(.note).foregroundStyle(Color.textQuiet).contentTransition(.opacity) }
            }
            .lineLimit(1)
            Spacer(minLength: Space.s)
            Text(value)
                .font(.item)
                .monospacedDigit()
                .foregroundStyle(Color.textQuiet)
                .contentTransition(.numericText())
                .fixedSize()
        }
        .frame(height: 58)
        .contentShape(.rect)
    }
}

// MARK: Doors and windows

/// How many are locked and shut, and any that aren't, to see to right there.
private struct WaysCard: View {
    var ids: [Device.ID]
    var onOpen: (Device.ID) -> Void
    @Environment(House.self) private var house

    var body: some View {
        let windows = house.openings.filter { $0.kind == .window }, doors = house.openings.filter { $0.kind != .window }
        VStack(spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.l) {
                if !doors.isEmpty { tally("Entryways", doors, "locked") }
                if !windows.isEmpty { tally("Windows", windows, "closed") }
            }
            .padding(20)
            .onCard()
            .comesIn()
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in WayRow(id: id, onOpen: onOpen).onCard().comesIn(index + 2) }
        }
    }

    private func tally(_ title: String, _ devices: [Device], _ word: String) -> some View {
        let shut = devices.count(where: \.isOn)
        return VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.item).foregroundStyle(Color.text)
            OnBar(count: devices.count, on: shut, color: SecurityView.color).padding(.top, 12)
            Text("\(shut) of \(devices.count) \(word)")
                .font(.note)
                .foregroundStyle(Color.textQuiet)
                .contentTransition(.numericText(value: Double(shut)))
                .padding(.top, Space.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One that's open, with a button that shuts it.
private struct WayRow: View {
    var id: Device.ID
    var onOpen: (Device.ID) -> Void
    @Environment(House.self) private var house

    var body: some View {
        if let device = house[device: id] {
            HStack(spacing: 14) {
                Button { onOpen(id) } label: {
                    HStack(spacing: 14) {
                        RoundIcon(symbol: device.glyph, color: device.isOpen ? .high : SecurityView.color, isOn: true, size: 48)
                        VStack(alignment: .leading, spacing: Space.line) {
                            Text(device.name).font(.item).foregroundStyle(Color.text)
                            Text(device.isOpen ? house.since(device).map { "\(device.status) since \($0)" } ?? device.status : device.status)
                                .font(.note)
                                .foregroundStyle(Color.textQuiet)
                                .contentTransition(.opacity)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                if device.isOpen {
                    Button { withAnimation(Motion.standard) { house.toggle(id) } } label: {
                        Text(device.action)
                            .font(.note)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 18)
                            .frame(height: 40)
                            .background(.white, in: .capsule)
                            .contentShape(.capsule.inset(by: -4))
                    }
                    .buttonStyle(PressableStyle())
                    .transition(.blurReplace)
                }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: device.isOn)
            .padding(14)
        }
    }
}

// MARK: Warmth

/// Every room's temperature, a line each.
private struct WarmthCard: View {
    var onOpen: (Device.ID) -> Void
    @Environment(House.self) private var house

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(house.rooms.enumerated()), id: \.element.id) { index, room in
                if let climate = room.climate { WarmthLine(room: room, climate: climate, onOpen: onOpen).comesIn(index + 1) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .onCard()
        .comesIn()
    }
}

/// How warm a room is. Tap it for its climate.
private struct WarmthLine: View {
    var room: Room
    var climate: Device
    /// An open window is already on the card.
    var isWindowShown = false
    var onOpen: (Device.ID) -> Void

    var body: some View {
        if let air = climate.air {
            let isLosing = climate.isLosingHeat && !isWindowShown
            Button { onOpen(climate.id) } label: {
                CardLine(symbol: room.symbol, color: isLosing || climate.isHigh ? .high : climate.isOn ? room.color : nil,
                         name: room.name, detail: isLosing ? "The window is open" : news(air), value: air.temperature.rounded().degrees)
            }
            .buttonStyle(PressableStyle())
        }
    }

    /// Only if there is any: most rooms are as warm as they should be.
    private func news(_ air: Air) -> String? {
        guard climate.isOn, let target = air.target else { return "Off" }
        guard air.wait != nil else { return nil }
        return target > air.temperature ? "Warming up to \(target.degrees)" : "Cooling to \(target.degrees)"
    }
}

/// One room's: how warm it is, inside and out, what that takes, and what it's
/// set to.
private struct ClimateCard: View {
    var room: Room.ID
    var cause: Device.ID?
    var onOpen: (Device.ID) -> Void
    @Environment(House.self) private var house

    var body: some View {
        if let room = house.rooms.first(where: { $0.id == room }), let climate = room.climate {
            let warmers = [climate] + room.devices.filter { $0.kind == .floor }
            let watts = warmers.reduce(0) { $0 + $1.watts }
            VStack(spacing: Space.s) {
                VStack(spacing: 0) {
                    WarmthLine(room: room, climate: climate, isWindowShown: cause != nil, onOpen: onOpen).comesIn(1)
                    CardLine(symbol: "tree.fill", color: house.outside.color, name: house.outside.name, value: Air.outside(at: house.minute).rounded().degrees).comesIn(2)
                    CardLine(symbol: "bolt.fill", color: watts > 0 ? room.color : nil, name: "Power", value: watts.roughWatts).comesIn(3)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .onCard()
                .comesIn()
                VStack(spacing: Space.s) {
                    ForEach(Array(warmers.enumerated()), id: \.element.id) { index, device in LivePill(id: device.id, isAtHome: true).comesIn(index + 4) }
                }
                .padding(Space.s)
                .onCard(Radius.pills)
                .comesIn(3)
                if let cause { WayRow(id: cause, onOpen: onOpen).onCard().comesIn(warmers.count + 4) }
            }
        }
    }
}

// MARK: Scenes

/// What's coming up, on the same line as in a room. The first can be started now.
private struct DayCard: View {
    var plans: [Answer.Plan]
    @Environment(House.self) private var house
    @State private var isHeld = false
    @State private var presses = 0
    @State private var isDrawn = false
    private static let height: CGFloat = 64

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(plans.enumerated()), id: \.element.id) { index, plan in
                if let room = house.rooms.first(where: { $0.id == plan.room }), let scene = room.scenes.first(where: { $0.id == plan.scene }) {
                    HStack(spacing: 14) {
                        Group {
                            if index == 0 {
                                PlayButton(scene: scene, room: room, size: 48, isHeld: $isHeld, presses: $presses)
                                    .background { MarkGlow(color: room.color, size: 48, hasLine: false).opacity(scene.isRunning ? 1 : 0) }
                            } else {
                                ComingMark(symbol: scene.symbol, fit: 1)
                            }
                        }
                        .frame(width: 48)
                        VStack(alignment: .leading, spacing: Space.line) {
                            Text(scene.name).font(.item).foregroundStyle(Color.text)
                            Text(room.name).font(.note).foregroundStyle(Color.textQuiet)
                        }
                        .lineLimit(1)
                        Spacer(minLength: Space.s)
                        Text(scene.isRunning ? "On now" : scene.time)
                            .font(.note)
                            .monospacedDigit()
                            .foregroundStyle(Color.textQuiet)
                            .contentTransition(.opacity)
                    }
                    .frame(height: Self.height)
                    .comesIn(index + 1)
                }
            }
        }
        .background(alignment: .leading) {
            // It runs down from the first to the last as they come in.
            Rectangle().fill(Timeline.dark)
                .frame(width: Timeline.lineWidth)
                .scaleEffect(y: isDrawn ? 1 : 0, anchor: .top)
                .padding(.vertical, Self.height / 2)
                .padding(.leading, 24 - Timeline.lineWidth / 2)
        }
        .padding(.leading, 14)
        .padding(.trailing, 20)
        .padding(.vertical, 6)
        .onCard()
        // The light round the button stays on the card.
        .clipShape(.rect(cornerRadius: Radius.card))
        .comesIn()
        .onAppear { withAnimation(.easeInOut(duration: 0.7).delay(AnswerCard.delay + 0.25)) { isDrawn = true } }
    }
}

/// One scene, with every device it sets.
private struct SceneCard: View {
    var plan: Answer.Plan
    @Environment(House.self) private var house
    @State private var isHeld = false
    @State private var presses = 0

    var body: some View {
        if let room = house.rooms.first(where: { $0.id == plan.room }), let scene = room.scenes.first(where: { $0.id == plan.scene }) {
            VStack(spacing: Space.s) {
                HStack(spacing: 14) {
                    PlayButton(scene: scene, room: room, size: 48, isHeld: $isHeld, presses: $presses)
                        .background { MarkGlow(color: room.color, size: 48, hasLine: false).opacity(scene.isRunning ? 1 : 0) }
                    VStack(alignment: .leading, spacing: Space.line) {
                        Text(scene.name).font(.item).foregroundStyle(Color.text)
                        Text(room.name).font(.note).foregroundStyle(Color.textQuiet)
                    }
                    Spacer(minLength: Space.s)
                    Text(scene.isRunning ? "On now" : scene.time)
                        .font(.note)
                        .monospacedDigit()
                        .foregroundStyle(Color.textQuiet)
                        .contentTransition(.opacity)
                }
                // Its circles are centered under the button, and the names are
                // in line with the scene's.
                SceneDevices(scene: scene, room: room, gap: 24, delay: AnswerCard.delay + 0.1)
                    .padding(.leading, 10)
            }
            .padding(.leading, 14)
            .padding(.trailing, 20)
            .padding(.top, 14)
            .padding(.bottom, 13)
            .onCard()
            .clipShape(.rect(cornerRadius: Radius.card))
            .comesIn()
        }
    }
}

// MARK: Cameras

/// A clip of what was noticed. Tap another to see that one.
private struct SeenCard: View {
    var events: [Device.Event]
    var width: CGFloat
    @Environment(House.self) private var house
    @State private var picked = 0
    @State private var isPlaying = false

    var body: some View {
        VStack(spacing: Space.s) {
            if events.indices.contains(picked), let visitor = events[picked].visitor, let view = events[picked].camera.flatMap({ house[device: $0]?.view }) {
                ClipView(view: view, visitor: visitor, isPlaying: $isPlaying)
                    .id(picked)
                    .frame(height: (width - 2 * Space.s) * 9 / 16)
                    .transition(.opacity)
            }
            VStack(spacing: 0) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    Button {
                        isPlaying = false
                        withAnimation(Motion.standard) { picked = index }
                    } label: {
                        HStack(spacing: Space.s) {
                            VStack(alignment: .leading, spacing: Space.line) {
                                Text(event.title).font(.item).foregroundStyle(index == picked ? Color.text : Color.textQuiet)
                                Text(event.detail).font(.note).foregroundStyle(Color.textQuiet)
                            }
                            .lineLimit(1)
                            Spacer(minLength: Space.s)
                            Text(event.time).font(.note).monospacedDigit().foregroundStyle(Color.textQuiet)
                        }
                        .frame(height: 58)
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .comesIn(index + 1)
                }
            }
            // With the gap round the clip, as far in as on any card.
            .padding(.horizontal, 12)
        }
        .padding(Space.s)
        .onCard()
        .comesIn()
    }
}
