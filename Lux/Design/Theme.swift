import SwiftUI

// MARK: Colours

extension Color {
    nonisolated init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// Lux is always black. There is no light version.
    static let background = Color(hex: 0x000000)
    /// Main text, and the logo.
    static let text = Color(hex: 0xFFFFFF)
    /// Supporting text.
    static let textQuiet = Color(hex: 0xB9C0CC)
    /// Cards and sheets.
    static let card = Color(hex: 0x121317)
    /// Things that sit on a card, and anything switched off.
    static let cardRaised = Color(hex: 0x202228)
    /// Normal power use.
    static let good = Color(hex: 0x3DDC84)
    /// Power use above normal.
    static let high = Color(hex: 0xFF4B3E)
    /// The faint blue in the orb's light.
    static let glow = Color(hex: 0x9CC3FF)
}

// MARK: Type

/// Urbanist, the same typeface as the logo. Every weight is in one file, and
/// all sizes follow the reader's text size setting.
extension Font {
    /// The big number or name when pairing.
    static let display = urbanist("UrbanistRoman-SemiBold", 48, relativeTo: .largeTitle)
    /// A room's name.
    static let title = urbanist("UrbanistRoman-Medium", 34, relativeTo: .title)
    /// A card's heading.
    static let heading = urbanist("UrbanistRoman-SemiBold", 22, relativeTo: .title2)
    /// Names in lists, and buttons.
    static let item = urbanist("UrbanistRoman-Medium", 18, relativeTo: .body)
    /// Supporting text.
    static let note = urbanist("UrbanistRoman-Medium", 15, relativeTo: .subheadline)

    /// The same two, drawn smaller where the screen is.
    static func item(_ fit: CGFloat) -> Font { urbanist("UrbanistRoman-Medium", 18 * fit, relativeTo: .body) }
    static func note(_ fit: CGFloat) -> Font { urbanist("UrbanistRoman-Medium", 15 * fit, relativeTo: .subheadline) }

    private static func urbanist(_ name: String, _ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .custom(name, size: size, relativeTo: style)
    }
}

// MARK: Small screens

extension EnvironmentValues {
    /// It's only being drawn to be ready for later, so it shows as it ends up.
    @Entry var isRehearsal = false
    /// How big to draw what has to fit across the screen: 1 on the widest
    /// iPhone, down to 0.85 on the narrowest.
    @Entry var fit: CGFloat = 1
}

extension CGFloat {
    static func fit(width: CGFloat) -> CGFloat { Swift.min(Swift.max(width / 440, 0.85), 1) }
}

// MARK: Spacing

/// Every gap sits on the 8 point grid, with 4 for the smallest.
enum Space {
    /// Only between a name and the line under it, which have room of their own.
    static let line: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
    /// The left and right edge of every screen.
    static let margin: CGFloat = 24
    /// The same for anything that opens over the rooms, with its button back.
    /// Any less, and the round corners of the screen would cut into a slider.
    static let edge: CGFloat = 14
}

// MARK: Motion

/// All motion comes from here so it stays consistent. Things settle, they
/// never bounce.
enum Motion {
    /// Large, slow moves, such as the rooms closing into circles.
    static let reveal = Animation.spring(duration: 0.9, bounce: 0)
    /// The orb going from one place to another. It's light, so it floats up,
    /// slows, goes a hair past its place and sinks back into it, once.
    static let travel = Animation.spring(response: 0.68, dampingFraction: 0.78)
    /// By then it's there, and whatever waited for it can come in.
    static let travelTime = 0.72
    /// The orb gliding out of the logo to its corner, when the app opens. It
    /// lets go softly and slows down for a long time, right into its place.
    static let fall = Animation.timingCurve(0.42, 0, 0.18, 1, duration: fallTime)
    static let fallTime = 1.6
    /// An animation is over when it's within a hundredth of where it's going. On
    /// its way from 0 to 1 across a whole screen, that's a jump you can see. So
    /// what goes that far counts in thousandths.
    static let fine: CGFloat = 1000
    /// The ring of rooms closing or opening. Always the same, however fast the
    /// swipe that started it, and close to one steady speed, so the spin in the
    /// middle doesn't rush.
    static let ringCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 0.05), endControlPoint: UnitPoint(x: 0.55, y: 1))
    static let ringDuration = 1.7

    /// Something let go of, dropping back to its place from this far away. It
    /// goes a little past it and settles. A long way back goes further past, but
    /// not by much, so it has weight and doesn't bounce.
    static func settle(from distance: CGFloat) -> Animation {
        let distance = max(distance, 1)
        let past = min(2 + distance * 0.04, 10, distance * 0.22)
        let amount = log(past / distance)
        return .spring(response: 0.5, dampingFraction: -amount / sqrt(.pi * .pi + amount * amount))
    }
    /// Screens and cards arriving or leaving.
    static let standard = Animation.spring(duration: 0.55, bounce: 0)
    /// Pieces of a screen loading in, see `arrives`.
    static let arrive = Animation.spring(duration: 0.75, bounce: 0)
    /// Small controls: toggles, presses.
    static let quick = Animation.spring(duration: 0.3, bounce: 0)
    /// A switch going over: quick, slowing into its place.
    static let flip = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// The rooms' balls, which are light: squeezed under a finger, then springing
    /// back a little past their size. They rise and fall once, with no second swing.
    static let squeeze = Spring(response: 0.22, dampingRatio: 1)
    static let bounce = Spring(response: 0.5, dampingRatio: 0.55)
}

// MARK: Light

extension View {
    /// The logo's glow, for anything white: tight and white, then wide and blue.
    /// Words and other `thin` shapes give off less light, so theirs is turned up.
    /// `strength` goes from 0, no glow, to 1.
    func glowing(thin: Bool = false, strength: Double = 1) -> some View {
        shadow(color: .white.opacity((thin ? 0.55 : 0.35) * strength), radius: thin ? 4 : 5)
            .shadow(color: .glow.opacity((thin ? 0.85 : 0.55) * strength), radius: thin ? 10 : 16)
            .shadow(color: .glow.opacity((thin ? 0.75 : 0.35) * strength), radius: thin ? 26 : 38)
    }
}

// MARK: Corners

enum Radius {
    static let card: CGFloat = 32
    /// On a card, or on its own and smaller.
    static let row: CGFloat = 24
    /// A card of sliders: round their ends, with the same gap all the way.
    static let pills: CGFloat = 30 + Space.s
}

/// A soft press: slightly smaller and dimmer while held.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
    }
}
