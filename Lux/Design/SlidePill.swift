import SwiftUI

/// The look of every slider, lying down or standing up. It fills with colour,
/// and at the tip is a soft white light to take hold of. What it's set to and
/// its picture are at the far end. Whatever the light passes over goes black,
/// so it can still be read, and on the orb's pale colours all of it does. Things
/// that are only on or off look the same, and flick over like a switch.
struct SlidePill<Slide: Gesture>: View {
    /// 0 to 1.
    var level: Double
    var color: RoomColor
    var name = ""
    var value: String
    var symbol: String
    /// A small picture where it starts. Only when it stands up.
    var foot: String?
    var isOn = true
    var isHeld = false
    /// Rolling digits can't keep up with some sliders. Those just change.
    var rolls = true
    /// It fills from the bottom, and is as big as the space it's given.
    var isUpright = false
    /// Given how far the tip can go.
    var slide: (CGFloat) -> Slide

    var body: some View {
        GeometryReader { geo in
            let thick = isUpright ? geo.size.width : geo.size.height
            let room = (isUpright ? geo.size.height : geo.size.width) - thick
            let tip = room * level
            ZStack(alignment: edge) {
                Capsule().fill(Color.cardRaised)
                Rectangle()
                    // Stops short of the palest shade, so the words stay clear.
                    .fill(color.sweep(to: 1.55, isUpright: isUpright))
                    .mask(alignment: edge) { bar(thick + tip) }
                    .opacity(isOn ? 1 : 0)
                light(thick)
                    .scaleEffect(isHeld ? 1.14 : 1)
                    .opacity(isOn ? 1 : 0)
                    .offset(along(tip))
                    .animation(Motion.quick, value: isHeld)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
                    // It stays in the colour.
                    .mask(alignment: edge) { bar(thick + tip) }
                words(thick)
                    .foregroundStyle(isOn ? Color.text : Color.textQuiet)
                if color.ink != .text {
                    words(thick)
                        .foregroundStyle(color.ink)
                        .mask(alignment: edge) { bar(thick + tip) }
                        .opacity(isOn ? 1 : 0)
                        .accessibilityHidden(true)
                }
                // White on white can't be read, so what's in the light is black.
                words(thick)
                    .foregroundStyle(Color.background)
                    .mask(alignment: edge) {
                        Circle().frame(width: thick * 0.7, height: thick * 0.7).blur(radius: 1.5)
                            .frame(width: thick, height: thick)
                            .offset(along(tip))
                    }
                    .opacity(isOn ? 1 : 0)
                    .accessibilityHidden(true)
            }
            // Held by what's round it too.
            .contentShape(.capsule.inset(by: isUpright ? -Self.surround : 0))
            .gesture(slide(room))
        }
        .padding(isUpright ? Self.surround : 0)
        .background { if isUpright { Capsule().fill(Color.card) } }
        .frame(height: isUpright ? nil : Self.thickness)
    }

    /// Where it fills from.
    private var edge: Alignment { isUpright ? .bottom : .leading }
    private func along(_ length: CGFloat) -> CGSize {
        isUpright ? CGSize(width: 0, height: -length) : CGSize(width: length, height: 0)
    }
    private func bar(_ length: CGFloat) -> some View {
        Capsule().frame(width: isUpright ? nil : length, height: isUpright ? length : nil)
    }

    /// White in the middle, fading out to nothing. White wouldn't show on the
    /// orb's colours, so there it melts into their deepest blue.
    private func light(_ size: CGFloat) -> some View {
        let isPale = color == .lux, round = isPale ? Color(hex: color.deep) : .white
        return Circle()
            .fill(RadialGradient(stops: [.init(color: .white, location: 0), .init(color: .white.opacity(0.95), location: isPale ? 0.44 : 0.5),
                                         .init(color: round.opacity(isPale ? 0.42 : 0.28), location: 0.74), .init(color: round.opacity(0), location: 1)],
                                 center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
    }

    @ViewBuilder private func words(_ thick: CGFloat) -> some View {
        if isUpright {
            VStack(spacing: 0) {
                picture(symbol, 19).frame(width: thick, height: thick)
                amount
                    .multilineTextAlignment(.center)
                    // Shrinks to fit rather than breaking a word.
                    .lineLimit(value.contains("\n") ? 2 : 1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 5)
                Spacer(minLength: 0)
                if let foot { picture(foot, 16).frame(width: thick, height: thick) }
            }
            .frame(width: thick)
        } else {
            HStack(spacing: 0) {
                Text(name).font(.item).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: Space.s)
                amount.fixedSize()
                // Its middle is where the light is at full.
                picture(symbol, 17).frame(width: thick, height: thick)
            }
            .padding(.leading, 20)
        }
    }

    private var amount: some View {
        Text(value)
            .font(.note)
            .monospacedDigit()
            .contentTransition(rolls ? .numericText(value: level) : .identity)
    }

    private func picture(_ symbol: String, _ size: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: size, weight: .semibold))
            .contentTransition(.symbolEffect(.replace))
    }

    /// How tall one is lying down, and how wide standing up with its card.
    static var thickness: CGFloat { 60 }
    /// Standing up, it has a card of its own. This much of it shows all the way
    /// round, as much as round the ones in a scene.
    private static var surround: CGFloat { Space.s }
}

/// Dragging something that's only on or off. It doesn't follow the finger: once
/// it's been pulled far enough it goes over, like a switch, and it can be pushed
/// back again before letting go.
struct Flick {
    private static let far: CGFloat = 18
    /// The furthest the finger has been the other way.
    private var from: CGFloat = 0

    /// Whether it goes on or off now, or nil if it stays as it is. `isOn` is nil
    /// for something that hasn't been set to either.
    mutating func move(to place: CGFloat, isOn: Bool?) -> Bool? {
        if isOn == true { from = max(from, place) } else if isOn == false { from = min(from, place) }
        guard abs(place - from) > Self.far else { return nil }
        let goesOn = place > from
        guard goesOn != isOn else { return nil }
        from = place
        return goesOn
    }
}
