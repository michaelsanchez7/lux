import SwiftUI

/// The logo. The orb over the u is the one that connects the home, and its
/// light falls on the letters: white beside it, cooler and dimmer further away.
struct LuxLogo: View, Animatable {
    /// How big the letters are, as a type size.
    var size: CGFloat
    /// How far the orb is on. At 0 everything is there, but dark. On the way up
    /// the orb fills with light, which then spreads out across the letters.
    var light = 1.0
    /// Off once the orb has been handed to the screen behind, which drops it.
    var hasOrb = true

    /// In the middle of the screen when the app opens.
    static let openingSize: CGFloat = 160
    /// How the orb looks in the logo.
    static let orbPower: CGFloat = 1.1
    static let orbBlue: CGFloat = 0.6

    /// Where the opening logo's orb is, on a screen with the logo in the middle.
    static func openingOrb(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width / 2 + (LogoShape.orb.x - LogoShape.size.width / 2) * openingSize / 1000,
                y: screen.height / 2 + (LogoShape.orb.y - LogoShape.size.height / 2) * openingSize / 1000)
    }
    static let openingOrbRadius = LogoShape.orbRadius * openingSize / 1000

    var animatableData: AnimatablePair<CGFloat, Double> {
        get { .init(size, light) }
        set { size = newValue.first; light = newValue.second }
    }

    var body: some View {
        // The orb lights first. The rest follows as the light gets there.
        let lit = min(light * 3, 1)
        ZStack {
            // Its glow is behind the letters, so they stay crisp and white.
            if hasOrb {
                OrbAir(radius: LogoShape.orbRadius * scale)
                    .position(orb)
                    .opacity(light)
                LogoShape(part: .orb).fill(Color.dark)
                PairingOrb(radius: LogoShape.orbRadius * scale, morph: 1, power: Self.orbPower * lit, blue: Self.orbBlue)
                    .position(orb)
                    .opacity(lit)
            }

            LogoShape(part: .letters).fill(Color.dark)
            LogoShape(part: .letters)
                .fill(.radialGradient(
                    stops: [.init(color: .white, location: 0.38), .init(color: .cool, location: 0.64), .init(color: .far, location: 1)],
                    center: UnitPoint(x: LogoShape.orb.x / LogoShape.size.width, y: LogoShape.orb.y / LogoShape.size.height),
                    startRadius: 0, endRadius: 1080 * scale))
                .mask { spread }
        }
        .frame(width: LogoShape.size.width * scale, height: LogoShape.size.height * scale)
        .accessibilityElement()
        .accessibilityLabel("Lux")
    }

    /// How far from the orb the light has got.
    private var spread: some View {
        let reach = max(2300 * scale * (light - 0.12) / 0.88, 0.01)
        return Circle()
            .fill(.radialGradient(stops: [.init(color: .white, location: 0.5), .init(color: .clear, location: 1)],
                                  center: .center, startRadius: 0, endRadius: reach))
            .frame(width: reach * 2, height: reach * 2)
            .position(orb)
    }

    private var scale: CGFloat { size / 1000 }
    private var orb: CGPoint { CGPoint(x: LogoShape.orb.x * scale, y: LogoShape.orb.y * scale) }
}

/// The faint light an orb throws into the air around it, well past its own glow.
struct OrbAir: View {
    var radius: CGFloat

    var body: some View {
        Circle()
            .fill(.radialGradient(colors: [.glow.opacity(0.16), .glow.opacity(0)], center: .center, startRadius: 0, endRadius: radius * 7.7))
            .frame(width: radius * 15.4, height: radius * 15.4)
    }
}

private extension Color {
    /// The logo with the orb off.
    static let dark = Color(hex: 0x2A2D34)
    /// Lit, some way from the orb, and at the far ends of the word.
    static let cool = Color(hex: 0xDDE6F8)
    static let far = Color(hex: 0x9FAECD)
}

#Preview {
    VStack(spacing: Space.xxl) {
        LuxLogo(size: LuxLogo.openingSize)
        LuxLogo(size: LuxLogo.openingSize, light: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.background)
}
