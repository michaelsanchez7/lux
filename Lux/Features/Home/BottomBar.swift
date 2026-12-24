import SwiftUI

/// Where you are in the app.
enum Place: CaseIterable {
    case rooms, security, alerts, settings

    var symbol: String {
        switch self {
        case .rooms: "house.fill"
        case .security: "shield.fill"
        case .alerts: "bell.fill"
        case .settings: "person.fill"
        }
    }
    var name: String {
        switch self {
        case .rooms: "Rooms"
        case .security: "Security"
        case .alerts: "Alerts"
        case .settings: "Settings"
        }
    }
}

/// A glass bar with the app's places, and on its own at the right the orb,
/// which is Lux itself. Tap it to ask something.
struct BottomBar: View {
    @Binding var place: Place
    /// There's an alert you haven't seen.
    var hasNews = false
    /// Off while something covers the screen.
    var isShown: Bool
    /// Off while the orb is somewhere else: being swiped up, or answering.
    var hasOrb: Bool
    /// Hears how far the orb had risen under the finger, 0 to 1, so it can go on
    /// from there.
    var onAsk: (CGFloat) -> Void

    @State private var press = OrbPress()

    /// How much room to leave under a list, so its end clears the bar.
    static let space: CGFloat = 136
    private static let height: CGFloat = 60
    /// Round the places, inside the glass.
    private static let rim: CGFloat = 4
    private static let fromBottom: CGFloat = 54
    /// From the bottom of the screen up to the top of the bar.
    static let top = fromBottom + height / 2

    /// How wide each place is: as much as the orb leaves them, but not too much.
    private static func slot(in width: CGFloat) -> CGFloat {
        min(76, (width - 2 * Space.margin - height - Space.m - 2 * rim) / CGFloat(Place.allCases.count))
    }

    /// The orb's place, on the whole screen.
    static func orb(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width - Space.margin - height / 2, y: screen.height - fromBottom)
    }

    var body: some View {
        GeometryReader { geo in
            // What scrolls under it fades out.
            LinearGradient(stops: [.init(color: .background.opacity(0), location: 0), .init(color: .background.opacity(0.85), location: 0.6),
                                   .init(color: .background, location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 140)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
                .opacity(isShown ? 1 : 0)

            let slot = Self.slot(in: geo.size.width)
            places(slot: slot)
                .position(x: Space.margin + (slot * CGFloat(Place.allCases.count) + 2 * Self.rim) / 2, y: geo.size.height - Self.fromBottom)
                .opacity(isShown ? 1 : 0)
                .blur(radius: isShown ? 0 : 8)

            Button { onAsk(press.now) } label: {
                Color.clear
                    .frame(width: Self.height, height: Self.height)
                    .contentShape(.circle)
            }
            .buttonStyle(RisingOrbStyle(press: press))
            .accessibilityLabel("Ask Lux")
            .position(Self.orb(in: geo.size))
            .opacity(hasOrb ? 1 : 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(isShown && hasOrb)
        .sensoryFeedback(.selection, trigger: place)
    }

    private func places(slot: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(Place.allCases, id: \.self) { item in
                Button { go(to: item) } label: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(place == item ? Color.text : Color.textQuiet)
                        .newsDot(item == .alerts && hasNews, inset: CGSize(width: -1, height: -1))
                        .frame(width: slot, height: Self.height - 2 * Self.rim)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item == .alerts && hasNews ? "Alerts, new" : item.name)
                .accessibilityAddTraits(place == item ? .isSelected : [])
            }
        }
        .background(alignment: .leading) {
            Capsule()
                .fill(.white.opacity(0.14))
                .frame(width: slot)
                .offset(x: slot * CGFloat(Place.allCases.firstIndex(of: place) ?? 0))
        }
        .padding(Self.rim)
        .glassEffect(.regular.interactive(), in: .capsule)
        // Or slide along it.
        .simultaneousGesture(DragGesture(minimumDistance: 10).onChanged { drag in
            let index = Int((drag.location.x - Self.rim) / slot)
            go(to: Place.allCases[min(max(index, 0), Place.allCases.count - 1)])
        })
    }

    private func go(to item: Place) {
        guard item != place else { return }
        withAnimation(Motion.standard) { place = item }
    }
}

/// How far the orb has risen at this moment, partway through moving or not.
final class OrbPress {
    var now: CGFloat = 0
    /// How far up it goes, and how much bigger and brighter it gets.
    static let rise: CGFloat = 9
    static let growth: CGFloat = 1.5
    static let light: CGFloat = 0.25
}

/// The orb rises to meet the finger, and drops back if it's let go elsewhere.
private struct RisingOrbStyle: ButtonStyle {
    var press: OrbPress

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay { RisingOrb(amount: configuration.isPressed ? 1 : 0, press: press) }
            .animation(configuration.isPressed ? Motion.quick : Motion.settle(from: OrbPress.rise), value: configuration.isPressed)
    }
}

private struct RisingOrb: View, Animatable {
    var amount: CGFloat
    var press: OrbPress

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        let _ = press.now = amount
        PairingOrb(radius: OrbRest.corner.radius + OrbPress.growth * amount, morph: 1,
                   power: OrbRest.corner.power + OrbPress.light * amount, blue: OrbRest.corner.blue)
            .offset(y: -OrbPress.rise * amount)
    }
}

#Preview {
    @Previewable @State var place = Place.rooms
    BottomBar(place: $place, isShown: true, hasOrb: true) { _ in }
        .background(.black)
}
