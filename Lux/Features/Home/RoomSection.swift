import SwiftUI

/// One room under the ring: what's on, its scenes, and its devices.
struct RoomSection: View {
    var room: Room
    /// From its top down to the bar, before it's been scrolled.
    var space: CGFloat
    /// The scenes can be scrolled. Until then a swipe there moves the page.
    var isOpen: Bool
    /// The rooms are in front, not on their way in or out.
    var isHere: Bool
    /// How long the pieces wait for the cards above to come in.
    var lead: Double = 0
    var onOpen: (Device.ID) -> Void
    /// Makes a new scene.
    var onScene: () -> Void
    /// Shows all the scenes.
    var onScenes: () -> Void
    var onAdd: () -> Void

    @Environment(House.self) private var house
    @Environment(\.fit) private var fit
    @State private var hasAppeared = false
    private var isShown: Bool { isHere && hasAppeared }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnHeader(title: room.name, count: room.listed.count, on: room.onCount, color: room.color) {
                if let climate = room.climate {
                    ClimateButton(device: climate, color: room.color) { onOpen(climate.id) }
                }
            }
            .arrives(isShown, delay: lead)

            if !room.listed.isEmpty {
                ScenesCard(room: room, side: ActivityCard.height(space: space - OnHeader<EmptyView>.height - Space.l, fit: fit), isOpen: isOpen, onAdd: onScene, onExpand: onScenes)
                    // As wide as the cards on a device's screen.
                    .padding(.horizontal, Space.m - Space.margin)
                    .padding(.top, Space.l)
                    .arrives(isShown, order: 1, delay: 2 * lead)
            }

            if room.listed.isEmpty {
                Color.clear.frame(height: Space.m)
            } else {
                ListTitle("Devices")
                    .padding(.top, Space.l)
                    .arrives(isShown, order: 2, delay: 2 * lead)
            }

            ForEach(Array(room.listed.enumerated()), id: \.element.id) { index, device in
                DeviceRow(device: device, color: room.color) {
                    withAnimation(Motion.quick) { house.toggle(device.id) }
                } onOpen: {
                    onOpen(device.id)
                }
                .arrives(isShown, order: 3 + index, delay: 2 * lead)
                .transition(.arrive)
            }

            AddRow(text: "Add a device", action: onAdd)
                .arrives(isShown, order: 3 + room.listed.count, delay: 2 * lead)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.margin)
        .onAppear { hasAppeared = true }
    }
}

/// A room's name, or the cameras', with a bar for how many of them are on.
struct OnHeader<Trailing: View>: View {
    var title: String
    var count: Int
    var on: Int
    var color: RoomColor
    /// At the end of the title.
    @ViewBuilder var trailing: Trailing
    /// About how tall it is.
    static var height: CGFloat { 85 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageTitle(text: title) { trailing }
            if count > 0 {
                OnBar(count: count, on: on, color: color)
                    .padding(.top, 12)
            }
            Text(count == 0 ? "No devices yet" : on == 0 ? "Everything is off" : "\(on) of \(count) on")
                .font(.note)
                .foregroundStyle(Color.textQuiet)
                .contentTransition(.numericText(value: Double(on)))
                .padding(.top, Space.s)
        }
    }
}

extension OnHeader where Trailing == EmptyView {
    init(title: String, count: Int, on: Int, color: RoomColor) {
        self.init(title: title, count: count, on: on, color: color) { EmptyView() }
    }
}

/// Beside a room's name: how warm it is. It opens the room's climate.
struct ClimateButton: View {
    var device: Device
    var color: RoomColor
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                RoundIcon(symbol: device.symbol, color: color, isOn: device.isOn, size: 32)
                Text((device.air?.temperature ?? 0).rounded().degrees)
                    .font(.item)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(Color.text)
                if device.needsYou { Circle().fill(Color.high).frame(width: 8, height: 8) }
            }
            .padding(.leading, Space.xs)
            .padding(.trailing, 14)
            .frame(height: 40)
            .background(Color.cardRaised, in: .capsule)
            .contentShape(.capsule.inset(by: -6))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Climate, \(device.status)")
    }
}

/// What a list of devices is called.
struct ListTitle: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.heading)
            .foregroundStyle(Color.text)
            .padding(.bottom, Space.s)
    }
}

/// A short bar for each device, in the room's colour if it's on.
struct OnBar: View {
    var count: Int
    var on: Int
    var color: RoomColor
    static let height: CGFloat = 6

    var body: some View {
        HStack(spacing: Space.xs) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(Color.cardRaised)
                    .overlay {
                        // One fade runs through all of them.
                        Capsule()
                            .fill(color.sweep(from: -Double(index), to: Double(count - index)))
                            .opacity(index < on ? 1 : 0)
                    }
            }
        }
        .frame(height: Self.height)
    }
}

/// A device: its circle switches it, its name opens it.
struct DeviceRow: View {
    var device: Device
    var color: RoomColor
    /// Its room, where that isn't clear.
    var place: String?
    /// Three dots at the end, to rename or remove it.
    var hasMenu = true
    var onToggle: () -> Void
    var onOpen: () -> Void

    @Environment(House.self) private var house

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onToggle) {
                RoundIcon(symbol: device.glyph, color: color, isOn: device.hasPower)
                    .frame(width: 48, height: 64)
                    .contentShape(.rect)
            }
            .buttonStyle(PressableStyle())
            .sensoryFeedback(.impact(weight: .light), trigger: device.isOn)
            .padding(.trailing, Space.m)

            Button(action: onOpen) {
                HStack(spacing: Space.s) {
                    VStack(alignment: .leading, spacing: Space.line) {
                        Text(device.name)
                            .font(.item)
                            .lineLimit(1)
                            .foregroundStyle(device.hasPower ? Color.text : Color.textQuiet)
                        if let place { Text(place).font(.note).foregroundStyle(Color.textQuiet) }
                    }
                    if device.needsYou {
                        Circle().fill(Color.high).frame(width: 8, height: 8)
                    }
                    Spacer()
                    Text(device.status)
                        .font(.note)
                        .foregroundStyle(Color.textQuiet)
                        .contentTransition(.numericText())
                        .fixedSize()
                }
                .frame(height: 64)
                .contentShape(.rect)
            }
            .buttonStyle(PressableStyle())

            if hasMenu {
                DeviceMenu(device: device) {
                    withAnimation(Motion.standard) { house.remove(device.id) }
                } dots: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.text)
                        // The dots end where the row does. The rest is for the finger.
                        .frame(width: 34, height: 64, alignment: .trailing)
                        .padding(.trailing, Space.m)
                        .contentShape(.rect)
                }
                .padding(.trailing, -Space.m)
            }
        }
        .padding(.leading, -4)
    }
}

/// The last line of a list of devices: one more.
struct AddRow: View {
    var text: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.m) {
                // Right under the devices' circles.
                Plus()
                    .frame(width: 48)
                Text(text).font(.item)
                Spacer()
            }
            .foregroundStyle(Color.textQuiet)
            .padding(.leading, -4)
            .frame(height: 64)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Under the plus: rooms to add. Type a name, or tap one.
struct AddRoomSection: View {
    var isHere: Bool
    /// How long the pieces wait for the cards above to come in.
    var lead: Double = 0
    var onAdd: (String) -> Void

    @Environment(House.self) private var house
    @State private var hasAppeared = false
    private var isShown: Bool { isHere && hasAppeared }
    @State private var name = ""
    /// The rooms there were when this opened, so the list keeps still as it fades.
    @State private var taken: [Room]?

    private static let ideas = ["Dining room", "Guest room", "Laundry", "Garage", "Garden"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageTitle("Add a room")
                .padding(.bottom, Space.m)
                .arrives(isShown, delay: lead)

            HStack(spacing: Space.m) {
                RoundIcon(symbol: "pencil", color: .plain, isOn: false)
                    .frame(width: 48, height: 64)
                TextField("Type a name", text: $name, prompt: Text("Type a name").foregroundStyle(Color.textQuiet))
                    .font(.item)
                    .foregroundStyle(Color.text)
                    .tint(Color.glow)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
                    .onSubmit { add(name) }
                    .frame(height: 64)
            }
            .padding(.leading, -4)
            .arrives(isShown, order: 1, delay: 2 * lead)

            let ideas = Self.ideas.filter { idea in !(taken ?? house.rooms).contains { $0.name == idea } }
            ForEach(Array(ideas.enumerated()), id: \.element) { index, idea in
                Button { add(idea) } label: {
                    HStack(spacing: Space.m) {
                        RoundIcon(symbol: Room.symbol(for: idea), color: .plain, isOn: false)
                            .frame(width: 48, height: 64)
                        Text(idea).font(.item).foregroundStyle(Color.text)
                        Spacer()
                    }
                    .padding(.leading, -4)
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .arrives(isShown, order: 2 + index, delay: 2 * lead)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.margin)
        .onAppear {
            taken = house.rooms
            hasAppeared = true
        }
    }

    private func add(_ name: String) {
        let name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !house.hasRoom(named: name) else { return }
        onAdd(name)
    }
}
