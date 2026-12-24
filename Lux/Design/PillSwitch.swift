import SwiftUI

/// A switch, as on any iPhone: a white pill in a wider one. The orb's colours
/// come in behind the white as it goes over, and drain away with it, the way a
/// slider fills.
struct PillSwitch: View {
    var isOn: Bool
    /// A finger is pushing it.
    var isHeld = false

    var body: some View {
        Pill(level: isOn ? 1 : 0, hold: isHeld ? 1 : 0)
            .animation(Motion.flip, value: isOn)
            .animation(Motion.quick, value: isHeld)
    }

    private struct Pill: View, Animatable {
        /// 0 is off and 1 is on.
        var level: Double
        var hold: Double

        static let size = CGSize(width: 64, height: 32)
        private static let knob = CGSize(width: 36, height: 26)
        private static let inset: CGFloat = 3

        var animatableData: AnimatablePair<Double, Double> {
            get { .init(level, hold) }
            set { (level, hold) = (newValue.first, newValue.second) }
        }

        var body: some View {
            let inside = min(max(level, 0), 1)
            // A little longer on its way over, like a drop, and while it's held.
            let width = Self.knob.width + 14 * inside * (1 - inside) + 4 * hold
            let place = Self.inset + (Self.size.width - 2 * Self.inset - width) * level
            ZStack(alignment: .leading) {
                Capsule().fill(Color.cardRaised)
                Rectangle()
                    // From the top down, as on the circles. It stops short of
                    // the palest shade, so the white stands out.
                    .fill(LinearGradient(colors: [Color(hex: RoomColor.lux.deep), Color(hex: RoomColor.lux.mid), Color(hex: RoomColor.lux.light)],
                                         startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 1.5)))
                    .mask(alignment: .leading) { Capsule().frame(width: max(place + width + Self.inset, 0)) }
                    .opacity(min(inside * 2.5, 1))
                Capsule()
                    .fill(Color.textQuiet.mix(with: .white, by: inside, in: .device))
                    .frame(width: width, height: Self.knob.height)
                    .shadow(color: Color(hex: RoomColor.blue.deep, opacity: 0.35 * inside), radius: 5)
                    .offset(x: place)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .clipShape(.capsule)
        }
    }
}

/// Something that's only on or off, on a line of a card: tap the line, or flick
/// the switch over.
struct SwitchRow: View {
    var name: String
    var symbol: String
    @Binding var isOn: Bool

    @GestureState private var isHeld = false
    @State private var flick = Flick()

    var body: some View {
        HStack(spacing: Space.s) {
            RoundIcon(symbol: symbol, color: .lux, isOn: isOn, size: 48)
                .padding(.trailing, 14 - Space.s)
            Text(name)
                .font(.item)
                .foregroundStyle(isOn ? Color.text : Color.textQuiet)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            PillSwitch(isOn: isOn, isHeld: isHeld)
        }
        .contentShape(.rect)
        // Far enough that scrolling the page comes first.
        .gesture(DragGesture(minimumDistance: 14)
            .updating($isHeld) { _, isHeld, _ in isHeld = true }
            .onChanged { drag in
                guard let to = flick.move(to: drag.translation.width, isOn: isOn) else { return }
                withAnimation(Motion.quick) { isOn = to }
            })
        .onChange(of: isHeld) { if !isHeld { flick = Flick() } }
        .onTapGesture { withAnimation(Motion.quick) { isOn.toggle() } }
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
        .accessibilityRepresentation { Toggle(name, isOn: $isOn) }
    }
}
