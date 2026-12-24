import SwiftUI

/// How everything loads in, the way Siri writes: each piece comes up from just
/// below, out of a blur, one after the other from the top down.
private struct Arrive: ViewModifier {
    var isShown: Bool
    var order: Int
    var delay: Double
    @Environment(\.isRehearsal) private var isRehearsal

    /// Between one piece and the next.
    private static let step = 0.06
    /// After this many the rest come together, so a long list isn't a wait.
    private static let last = 9

    func body(content: Content) -> some View {
        // They come one by one, and leave together.
        let motion = isShown ? Motion.arrive.delay(delay + Double(min(order, Self.last)) * Self.step) : Motion.standard
        // Only the haze moves like this. What's inside keeps its own motion.
        content.animation(isRehearsal ? nil : motion) { $0.modifier(Haze(isShown: isShown)) }
    }
}

/// The same, for a piece that brings itself in as soon as it's there.
private struct ArriveAlone: ViewModifier {
    var order: Int
    var delay: Double
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .modifier(Arrive(isShown: isShown, order: order, delay: delay))
            .onAppear { isShown = true }
    }
}

/// Out of focus, a little low, and not there yet.
private struct Haze: ViewModifier {
    var isShown: Bool

    func body(content: Content) -> some View {
        content
            // Its shapes stay put inside it. Without this the ends of a slider
            // were left stretched once the blur had gone.
            .geometryGroup()
            .blur(radius: isShown ? 0 : 14)
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown ? 0 : 34)
    }
}

extension View {
    /// `order` is its place in line, from the top of the screen.
    func arrives(_ isShown: Bool, order: Int = 0, delay: Double = 0) -> some View {
        modifier(Arrive(isShown: isShown, order: order, delay: delay))
    }

    func arrives(order: Int = 0, delay: Double = 0) -> some View {
        modifier(ArriveAlone(order: order, delay: delay))
    }
}

extension AnyTransition {
    /// For one that's added to, or taken from, what's already there.
    static var arrive: AnyTransition { .modifier(active: Haze(isShown: false), identity: Haze(isShown: true)) }

    /// For a page whose pieces arrive by themselves. It goes quickly, so they
    /// don't come up through the last one.
    static var makeWay: AnyTransition {
        let gone = AnyTransition.modifier(active: Blurred(amount: 1), identity: Blurred(amount: 0))
        return .asymmetric(insertion: .identity, removal: gone.animation(.easeOut(duration: 0.25)))
    }
}

/// Out of focus, where it is, and gone.
private struct Blurred: ViewModifier {
    var amount: Double

    func body(content: Content) -> some View {
        content.blur(radius: 10 * amount).opacity(1 - amount)
    }
}
