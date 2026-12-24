import SwiftUI

/// One scene: its name, when it runs, and what it does to each device in the
/// room. A new one starts from how the room is right now.
struct SceneView: View {
    var room: Room
    var onClose: () -> Void

    @Environment(House.self) private var house
    @State private var draft: RoomScene
    @State private var isShown = false
    @FocusState private var isNaming: Bool
    /// How it was when this opened. A scene that's deleted is gone before this has closed.
    @State private var isNew: Bool

    init(room: Room, scene: RoomScene?, now: Int, onClose: @escaping () -> Void) {
        self.room = room
        self.onClose = onClose
        _isNew = State(initialValue: scene == nil)
        _draft = State(initialValue: scene ?? RoomScene(
            name: "", minute: (now / 60 + 1) % 24 * 60,
            settings: Dictionary(uniqueKeysWithValues: room.devices.map { ($0.id, $0.setting) })
        ))
    }

    var body: some View {
        GeometryReader { geo in
            let plan = ScreenPlan(geo)
            // On the same lines as a device's screen. The list scrolls, so even
            // the shortest iPhones have space for the title.
            let space = max(plan.space, plan.leastForBigTitle)

            VStack(spacing: 0) {
                BigHeader(title: isNew ? "New Scene" : "Scene", room: room.name, plan: plan, space: space, isShown: isShown, onBack: close) {
                    if !isNew { remove }
                }

                VStack(spacing: ScreenPlan.gap) {
                    VStack(alignment: .leading, spacing: Space.m) {
                        TextField("Name", text: $draft.name, prompt: Text(RoomScene.name(at: draft.minute)).foregroundStyle(Color.textQuiet.opacity(0.6)))
                            .font(.title)
                            .foregroundStyle(Color.text)
                            .tint(Color.glow)
                            .submitLabel(.done)
                            .focused($isNaming)
                            // The same with or without a name in it.
                            .frame(height: 42)
                            // In line with the names on the sliders.
                            .padding(.horizontal, 20)
                        DayPill(minute: $draft.minute, color: room.color)
                    }
                    .padding(.top, Space.m)
                    .padding([.horizontal, .bottom], Space.s)
                    .background(Color.card, in: .rect(cornerRadius: Radius.pills))
                    .arrives(isShown, order: 1)

                    ScrollView {
                        VStack(spacing: Space.s) {
                            ForEach(room.devices) { device in
                                SettingPill(device: device, color: room.color, setting: Binding { draft.settings[device.id] ?? device.setting } set: { draft.settings[device.id] = $0 })
                            }
                        }
                        .padding(Space.s)
                        .background(Color.card, in: .rect(cornerRadius: Radius.pills))
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.immediately)
                    .clipShape(.rect(cornerRadius: Radius.pills))
                    .arrives(isShown, order: 2)

                    Button(action: save) {
                        Text("Save")
                            .font(.item)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(.white, in: .capsule)
                            .glowing()
                    }
                    .buttonStyle(PressableStyle())
                    .arrives(isShown, order: 3)
                }
                .frame(height: plan.height - space)
            }
            .padding(.horizontal, ScreenPlan.gap)
        }
        .ignoresSafeArea(.keyboard)
        // The system's bar would lie across the button.
        .persistentSystemOverlays(.hidden)
        .onAppear { withAnimation(Motion.standard) { isShown = true } }
    }

    private var remove: some View {
        HeaderButton(symbol: "trash", label: "Delete this scene", size: 15) {
            close()
            withAnimation(Motion.standard) { house.removeScene(draft.id, in: room.id) }
        }
    }

    private func save() {
        var scene = draft
        scene.name = scene.name.trimmingCharacters(in: .whitespaces)
        if scene.name.isEmpty { scene.name = RoomScene.name(at: scene.minute) }
        close()
        withAnimation(Motion.standard) { house.save(scene, in: room.id) }
    }

    private func close() {
        isNaming = false
        withAnimation(Motion.standard) { isShown = false }
        onClose()
    }
}

/// The time of day: slide through it from midnight to midnight.
private struct DayPill: View {
    @Binding var minute: Int
    var color: RoomColor

    /// The time when the finger went down.
    @State private var start: Int?
    @GestureState private var isHeld = false

    /// It moves in quarters of an hour.
    private static let step = 15
    private static let last = 24 * 60 - step

    var body: some View {
        SlidePill(level: Double(minute) / Double(Self.last), color: color, value: RoomScene.time(at: minute),
                  symbol: RoomScene.symbol(at: minute), isHeld: isHeld, rolls: false) { room in
            DragGesture(minimumDistance: 2)
                .updating($isHeld) { _, isHeld, _ in isHeld = true }
                .onChanged { drag in
                    let from = start ?? minute
                    start = from
                    let moved = CGFloat(from) + drag.translation.width / room * CGFloat(Self.last)
                    let to = min(max(Int((moved / CGFloat(Self.step)).rounded()) * Self.step, 0), Self.last)
                    if to != minute { withAnimation(.interactiveSpring) { minute = to } }
                }
        }
        // However the touch ends, even if the system takes it away.
        .onChange(of: isHeld) { if !isHeld { start = nil } }
        .sensoryFeedback(.selection, trigger: minute / 60)
        .accessibilityElement()
        .accessibilityLabel("Time")
        .accessibilityValue(RoomScene.time(at: minute))
        .accessibilityAdjustableAction { minute = (minute + ($0 == .increment ? Self.step : -Self.step) + 1440) % 1440 }
    }
}

/// What a device is set to, in a scene or right now. Slide to set how much, all
/// the way down for off. Tap to turn it on or off.
struct SettingPill: View {
    var device: Device
    var color: RoomColor
    /// If it isn't clear from its own.
    var name: String?
    @Binding var setting: Double
    /// The finger is off it, and it has changed.
    var onSettled: () -> Void = {}

    @State private var start: Double?
    @GestureState private var isHeld = false
    @State private var flick = Flick()
    /// What it goes back to when it comes on again.
    @State private var last: Double?

    /// The device as the scene would leave it, for its words.
    private var preview: Device {
        var device = device
        device.set(to: setting)
        return device
    }

    var body: some View {
        SlidePill(level: setting, color: color, name: name ?? device.name, value: preview.status,
                  symbol: preview.glyph, isOn: preview.hasPower, isHeld: isHeld) { room in
            // Far enough that scrolling the list comes first.
            DragGesture(minimumDistance: 14)
                .updating($isHeld) { _, isHeld, _ in isHeld = true }
                .onChanged { drag in
                    guard device.level != nil else {
                        guard let isOn = flick.move(to: drag.translation.width, isOn: setting > 0) else { return }
                        withAnimation(Motion.standard) { setting = isOn ? 1 : 0 }
                        return
                    }
                    let from = start ?? setting
                    start = from
                    let to = (min(max(from + drag.translation.width / room, 0), 1) * 20).rounded() / 20
                    guard to != setting else { return }
                    if to == 0, from > 0 { last = from }
                    // Off is the same as when it's tapped: the light goes out
                    // and it turns grey.
                    withAnimation(to == 0 ? Motion.standard : .interactiveSpring) { setting = to }
                }
        }
        .onChange(of: isHeld) {
            guard !isHeld else { return }
            if let start, start != setting { onSettled() }
            (start, flick) = (nil, Flick())
        }
        .onTapGesture {
            withAnimation(Motion.standard) {
                if setting > 0 {
                    last = setting
                    setting = 0
                } else {
                    setting = last ?? device.level ?? 1
                }
                onSettled()
            }
        }
        .sensoryFeedback(.selection, trigger: setting)
        .sensoryFeedback(.impact(weight: .light), trigger: setting > 0)
        .accessibilityElement()
        .accessibilityLabel(device.name)
        .accessibilityValue(preview.status)
        .accessibilityAddTraits(.isButton)
    }
}
