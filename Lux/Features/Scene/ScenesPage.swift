import SwiftUI

/// A room's day of scenes on a screen of its own, each with every device it
/// sets. Tap one to change it.
struct ScenesPage: View {
    var room: Room
    var isCovered = false
    /// Opens a scene, or a new one.
    var onOpen: (RoomScene.ID?) -> Void
    var onClose: () -> Void

    var body: some View {
        FullPage(title: "Scenes", place: room.name, isCovered: isCovered, onClose: onClose) {
            Button { onOpen(nil) } label: {
                // As big as the one beside "Cameras".
                Plus().contentShape(.circle.inset(by: -8))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Add a scene")
        } content: { isShown in
            Rows(room: room, isShown: isShown, onOpen: onOpen)
        }
    }

    private struct Rows: View {
        var room: Room
        var isShown: Bool
        var onOpen: (RoomScene.ID?) -> Void

        @Environment(House.self) private var house
        @Environment(\.fit) private var fit
        /// The play button is being held down, and how often it has been pressed.
        @State private var isHeld = false
        @State private var presses = 0

        private var rowHeight: CGFloat { 72 * fit }
        private var button: CGFloat { 48 * fit }
        /// Over and under the devices.
        private static let inset: CGFloat = 6

        var body: some View {
            GeometryReader { geo in
                let scenes = room.day(at: house.now), next = scenes.firstIndex { $0.step == 0 } ?? 0
                let height = rowHeight + CGFloat(room.devices.count) * SceneDevices.height + 2 * Self.inset + Space.m
                let stops = RowStops(heights: scenes.map { _ in height }, space: geo.size.height)
                // It opens with the last one over the one coming up, if both fit.
                let first = 2 * height + RowStops.head <= geo.size.height ? max(next - 1, 0) : next

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(scenes.enumerated()), id: \.element.id) { index, stop in
                            row(stop, isFirst: index == 0)
                                .arrives(isShown, order: max(index - first, 0) + 1)
                                .transition(.opacity)
                        }
                        if scenes.isEmpty {
                            Text("None yet")
                                .font(.note)
                                .foregroundStyle(Color.textQuiet)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .arrives(isShown, order: 1)
                        }
                    }
                    .background(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            ForEach(Array(scenes.enumerated()), id: \.element.id) { index, stop in
                                line(stop, isFirst: index == 0, isLast: index == scenes.count - 1).frame(height: height).transition(.opacity)
                            }
                        }
                        .runsDown(isShown, from: stops.offset(of: first) - RowStops.head, over: geo.size.height)
                        .frame(width: button)
                    }
                    .padding(.horizontal, ScreenPlan.gap)
                    .padding(.top, RowStops.head)
                    .padding(.bottom, stops.foot)
                    .background { OwnInsets() }
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(stops)
                .defaultScrollAnchor(stops.anchor(at: stops.offset(of: first)), for: .initialOffset)
                .fadesUnderTitle()
            }
        }

        private func line(_ stop: RoomScene.Stop, isFirst: Bool, isLast: Bool) -> some View {
            let mid = Color(hex: room.color.mid)
            return RowLine(above: stop.step <= 0 ? mid : Timeline.dark, below: stop.step < 0 ? mid : Timeline.dark, next: stop.step < 0 ? mid : Timeline.dark,
                           isFirst: isFirst, isLast: isLast, middle: rowHeight / 2)
        }

        private func row(_ stop: RoomScene.Stop, isFirst: Bool) -> some View {
            let scene = stop.scene, isNext = stop.step == 0, mid = Color(hex: room.color.mid), isRunning = isNext && scene.isRunning

            return HStack(alignment: .top, spacing: 12 * fit) {
                Group {
                    if stop.step < 0 {
                        RoundMark(symbol: "checkmark", outline: mid, fit: fit)
                    } else if isNext {
                        PlayButton(scene: scene, room: room, size: button, isHeld: $isHeld, presses: $presses)
                    } else {
                        ComingMark(symbol: scene.symbol, fit: fit)
                    }
                }
                .transition(.blurReplace)
                .frame(width: button, height: rowHeight)

                Button { onOpen(scene.id) } label: {
                    VStack(spacing: 0) {
                        HStack(spacing: Space.s) {
                            Text(scene.name)
                                .font(.item(fit))
                                .foregroundStyle(Color.text)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(stop.isOn ? "On now" : scene.time)
                                .font(.note(fit))
                                .monospacedDigit()
                                .foregroundStyle(stop.isOn ? Color.text : Color.textQuiet)
                                .contentTransition(.numericText())
                                .fixedSize()
                        }
                        .frame(height: rowHeight)
                        SceneDevices(scene: scene, room: room)
                            .padding(.vertical, Self.inset)
                            .padding(.leading, 12)
                            .padding(.trailing, Space.m)
                            .background(Color.card, in: .rect(cornerRadius: Radius.row))
                            .padding(.bottom, Space.m)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
            }
            .background(alignment: .leading) {
                ZStack(alignment: .top) {
                    Color.clear
                    if isNext {
                        MarkGlow(color: room.color, size: button, hasLine: !isFirst)
                            .offset(y: (rowHeight - button) / 2)
                            .opacity(isRunning ? 1 : 0)
                        ZStack(alignment: .top) {
                            LineShade(color: room.color, size: button)
                                .offset(y: rowHeight / 2 - button / 1.2)
                            LineBurst(color: room.color, presses: presses)
                                .offset(y: (rowHeight - button) / 2)
                        }
                        .brightness(isHeld ? PlayButton.held : 0)
                        .opacity(isFirst ? 0 : 1)
                    }
                }
                .frame(width: button)
            }
        }
    }
}

/// Every device a scene sets, and to what.
struct SceneDevices: View {
    var scene: RoomScene
    var room: Room
    /// Between a circle and its name.
    var gap: CGFloat = 12
    /// When they come in, one after the other. If not, they're there already.
    var delay: Double?
    @Environment(\.fit) private var fit
    /// Of one of them.
    static let height: CGFloat = 40

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(room.devices.enumerated()), id: \.element.id) { index, device in
                let after = device.after(scene)
                let row = HStack(spacing: gap) {
                    RoundIcon(symbol: after.glyph, color: room.color, isOn: after.hasPower, size: 28)
                    Text(device.name)
                        .foregroundStyle(after.hasPower ? Color.text : Color.textQuiet)
                        .lineLimit(1)
                    Spacer(minLength: Space.s)
                    Text(after.status).foregroundStyle(Color.textQuiet)
                }
                .font(.note(fit))
                .frame(height: Self.height)
                if let delay { row.arrives(order: index, delay: delay) } else { row }
            }
        }
    }
}

private extension Device {
    /// As the scene leaves it.
    func after(_ scene: RoomScene) -> Device {
        var device = self
        device.set(to: scene.settings[id] ?? setting)
        return device
    }
}
