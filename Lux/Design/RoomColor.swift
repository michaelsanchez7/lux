import SwiftUI

/// A room's colour: three shades that fade into each other. They're all calm
/// and sit close together, from sea to violet, with blue in the middle.
struct RoomColor: Equatable {
    var deep: UInt32
    var mid: UInt32
    var light: UInt32

    static let sky = RoomColor(deep: 0x1C5C96, mid: 0x5B9FD6, light: 0xC4DFF2)
    static let periwinkle = RoomColor(deep: 0x36409A, mid: 0x7A86D6, light: 0xCDD3F5)
    static let blue = RoomColor(deep: 0x1B45A4, mid: 0x4E86E0, light: 0xBCD3F7)
    static let slate = RoomColor(deep: 0x35445E, mid: 0x7389A9, light: 0xCBD6E4)
    static let sea = RoomColor(deep: 0x115F74, mid: 0x4FA3B5, light: 0xBFE2E6)
    static let lavender = RoomColor(deep: 0x51488C, mid: 0x9389C4, light: 0xDAD6EF)
    // For rooms added later.
    static let dusk = RoomColor(deep: 0x2B4778, mid: 0x6C8DC2, light: 0xC9D8EE)
    static let glacier = RoomColor(deep: 0x24708C, mid: 0x74B8D0, light: 0xD3ECF3)
    static let violet = RoomColor(deep: 0x573E86, mid: 0x9A7FC6, light: 0xDFD4F1)
    static let mist = RoomColor(deep: 0x46607A, mid: 0x8DACC3, light: 0xDAE6EE)
    static let all = [sky, periwinkle, blue, slate, sea, lavender, dusk, glacier, violet, mist]
    /// Not a room: the card that adds one.
    static let plain = RoomColor(deep: 0x15171C, mid: 0x23262E, light: 0x3B404C)
    /// Not rooms either: how a device's power is doing. Their middles are
    /// `Color.good` and `Color.high`.
    static let good = RoomColor(deep: 0x0E7443, mid: 0x3DDC84, light: 0xC6F6DB)
    static let high = RoomColor(deep: 0xA01F18, mid: 0xFF4B3E, light: 0xFFCDC8)

    /// Not a room, but the whole home: the orb's own colours, sky blue to white.
    /// The settings, the alerts, and the bars, circles and sliders of cameras,
    /// doors and windows have it.
    static let lux = RoomColor(deep: 0x5B9BF0, mid: 0xA3C8FF, light: 0xFFFFFF)

    /// What's drawn on it. The orb's colours are so light that it's black, like
    /// whatever is in a slider's light.
    var ink: Color { self == .lux ? .background : .text }

    /// Red, green and blue of each shade, as the ring's shader takes them.
    var floats: [Float] {
        [deep, mid, light].flatMap { hex in
            [16, 8, 0].map { Float((hex >> UInt32($0)) & 0xFF) / 255 }
        }
    }

    /// Brighter from left to right, for bars and sliders. `from` and `to` are
    /// where it starts and ends, in widths of what it fills. Upright, it's
    /// brighter from the bottom to the top.
    func sweep(from: Double = 0, to: Double = 1, isUpright: Bool = false) -> LinearGradient {
        LinearGradient(colors: [Color(hex: deep), Color(hex: mid), Color(hex: light)],
                       startPoint: isUpright ? UnitPoint(x: 0.5, y: 1 - from) : UnitPoint(x: from, y: 0.5),
                       endPoint: isUpright ? UnitPoint(x: 0.5, y: 1 - to) : UnitPoint(x: to, y: 0.5))
    }

    /// The same fade as the cards, for something round this wide. `dark` is how
    /// far the deep shade has spread down from the top, 0 to 1.
    func fade(width: CGFloat, dark: Double = 0) -> RadialGradient {
        RadialGradient(stops: [.init(color: Color(hex: deep), location: 0), .init(color: Color(hex: deep), location: 0.36 * dark),
                               .init(color: Color(hex: mid), location: 0.62), .init(color: Color(hex: light), location: 1)],
                       center: UnitPoint(x: 0.5, y: -0.1), startRadius: 0, endRadius: width * (1.2 + 0.5 * dark))
    }

    /// The shade at the very top of something round with that fade.
    var top: Color { Color(hex: deep).mix(with: Color(hex: mid), by: 0.13, in: .device) }
}

/// A device's or scene's round icon: the room's colour when on, grey when off.
struct RoundIcon: View {
    var symbol: String
    var color: RoomColor
    var isOn: Bool
    var size: CGFloat = 40
    /// How far its deep shade has spread, 0 to 1.
    var dark = 0.0

    var body: some View {
        ZStack {
            Circle().fill(Color.cardRaised)
            Circle().fill(color.fade(width: size, dark: dark)).opacity(isOn ? 1 : 0)
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(isOn ? color.ink : Color.textQuiet)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: size, height: size)
    }
}
