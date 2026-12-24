import SwiftUI

/// One device, all on one screen: its power and what it's been doing in two
/// squares, and its slider standing next to them. The same small gap goes
/// between all three and round them.
struct DeviceView: View {
    var device: Device
    var color: RoomColor
    var onClose: () -> Void
    /// It's to be removed, once this has closed.
    var onRemove: () -> Void

    @Environment(House.self) private var house
    @State private var isShown = false
    /// Its activity fills the screen, and is on its way out again.
    @State private var isExpanded = false
    @State private var isFolding = false
    /// Counts the times it was opened again before it had gone.
    @State private var again = 0
    private var isBehind: Bool { isExpanded && !isFolding }

    var body: some View {
        GeometryReader { geo in
            let plan = ScreenPlan(geo), gap = ScreenPlan.gap, side = plan.side

            VStack(spacing: 0) {
                if plan.space >= plan.leastForBigTitle {
                    BigHeader(title: device.name, room: house.place(of: device), plan: plan, space: plan.space, isShown: isShown && !isBehind, onBack: close) { more }
                } else {
                    // The shortest iPhones only have space for a small one.
                    ScreenHeader(title: device.name, room: house.place(of: device), onBack: close) { more }
                        .opacity(isShown && !isBehind ? 1 : 0)
                        .padding(.top, plan.top)
                        .frame(height: plan.space, alignment: .top)
                }

                HStack(spacing: gap) {
                    VStack(spacing: gap) {
                        PowerCard(device: device)
                            .frame(width: side, height: side)
                            .arrives(isShown, order: 1)
                        ActivityCard(device: device, side: side, reach: min(gap, geo.safeAreaInsets.bottom), onExpand: expand)
                            .frame(width: side, height: side)
                            .arrives(isShown, order: 2)
                    }
                    LevelPill(device: device, color: color)
                        .arrives(isShown, order: 3)
                }
                .frame(height: 2 * side + gap)
                .blur(radius: isBehind ? 14 : 0)
                .opacity(isBehind ? 0.25 : 1)
            }
            .padding(.horizontal, gap)
            .environment(\.fit, .fit(width: geo.size.width))
        }
        .allowsHitTesting(!isBehind)
        .overlay {
            if isExpanded {
                ActivityPage(place: device.name, events: device.events, symbol: device.glyph, isOn: device.hasPower, isHigh: device.needsYou, view: device.view, onClose: fold)
                    .id(again)
            }
        }
        // The system's bar would lie across the edge of the activity.
        .persistentSystemOverlays(.hidden)
        .onAppear { withAnimation(Motion.standard) { isShown = true } }
    }

    private func expand() {
        if isFolding { again += 1 }
        withAnimation(Motion.standard) { (isExpanded, isFolding) = (true, false) }
    }

    private func fold() {
        withAnimation(Motion.standard) { isFolding = true } completion: {
            if isFolding { (isExpanded, isFolding) = (false, false) }
        }
    }

    /// Renames or removes it.
    private var more: some View {
        DeviceMenu(device: device) {
            withAnimation(Motion.standard) { isShown = false }
            onRemove()
        } dots: {
            HeaderSymbol(symbol: "ellipsis")
        }
        .glassEffect(.regular.interactive(), in: .circle)
    }

    private func close() {
        withAnimation(Motion.standard) { isShown = false }
        onClose()
    }
}

/// The main control. Slide to change it, all the way down for off. Things
/// without a level flick over like a switch. Tap either to turn it on or off.
private struct LevelPill: View {
    var device: Device
    var color: RoomColor

    @Environment(House.self) private var house
    /// Where the slider was when the finger went down, and what it goes back to
    /// when it comes on again.
    @State private var start: (level: Double, last: Double)?
    @State private var flick = Flick()
    @GestureState private var isHeld = false

    var body: some View {
        let level = device.setting
        SlidePill(level: level, color: color, value: device.status.replacing(" ", with: "\n"), symbol: device.symbol,
                  // Open isn't off, so the light rests on the open door instead of going out.
                  foot: device.kind.isOpening ? device.openSymbol : "power", isOn: device.hasPower,
                  isHeld: isHeld, isUpright: true) { room in
            DragGesture(minimumDistance: 6)
                .updating($isHeld) { _, isHeld, _ in isHeld = true }
                .onChanged { drag in
                    guard let last = device.level else {
                        if flick.move(to: -drag.translation.height, isOn: device.isOn) != nil {
                            withAnimation(Motion.standard) { house.toggle(device.id) }
                        }
                        return
                    }
                    let from = start ?? (level, last)
                    start = from
                    let to = (min(max(from.level - drag.translation.height / room, 0), 1) * 100).rounded() / 100
                    guard to != level else { return }
                    // Off is the same as when it's tapped: the light goes out
                    // and it turns grey.
                    withAnimation(to == 0 ? Motion.standard : .interactiveSpring) {
                        house.setLevel(to, of: device.id, last: from.level > 0 ? from.level : from.last)
                    }
                }
        }
        // However the touch ends, even if the system takes it away.
        .onChange(of: isHeld) {
            guard !isHeld else { return }
            flick = Flick()
            guard let from = start else { return }
            start = nil
            if from.level != level { withAnimation(Motion.standard) { house.finishLevel(of: device.id) } }
        }
        .onTapGesture { withAnimation(Motion.standard) { house.toggle(device.id) } }
        .sensoryFeedback(.selection, trigger: Int(level * 20))
        .sensoryFeedback(.impact(weight: .light), trigger: device.isOn)
        .accessibilityElement()
        .accessibilityLabel(device.name)
        .accessibilityValue(device.status)
        .accessibilityHint(device.action)
        .accessibilityAddTraits(.isButton)
    }
}
