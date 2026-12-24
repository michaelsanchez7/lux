import SwiftUI

/// The light that comes in from the bottom edge, and runs round the edges.
/// The numbers are described with the shader, in `Shaders.metal`.
struct PairingLight: View, Animatable {
    var lift: CGFloat
    var floor: CGFloat
    var head: CGFloat
    var tail: CGFloat
    var edge: CGFloat
    var corner: CGFloat
    /// Where the one swell of light is on its way round. This far below 0, nowhere.
    var pulse: CGFloat = -1

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>>> {
        get { .init(.init(lift, floor), .init(.init(head, tail), .init(edge, pulse))) }
        set {
            lift = newValue.first.first
            floor = newValue.first.second
            head = newValue.second.first.first
            tail = newValue.second.first.second
            edge = newValue.second.second.first
            pulse = newValue.second.second.second
        }
    }

    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation) { timeline in
            Rectangle()
                .colorEffect(Self.shader(corner: corner, time: timeline.date.timeIntervalSince(start),
                                         lift: lift, floor: floor, head: head, tail: tail,
                                         edge: edge, pulse: pulse))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func shader(corner: CGFloat = 0, time: Double = 0, lift: CGFloat = 0, floor: CGFloat = 0,
                       head: CGFloat = 0, tail: CGFloat = 0, edge: CGFloat = 0, pulse: CGFloat = -1) -> Shader {
        ShaderLibrary.pairingLight(
            .boundingRect, .float(corner), .float(time),
            .float(lift), .float(floor), .float(head), .float(tail), .float(edge), .float(pulse),
            .color(.glow)
        )
    }
}

/// The button you lift, and the drop of light it becomes.
struct PairingOrb: View, Animatable {
    var radius: CGFloat
    var morph: CGFloat
    var power: CGFloat
    /// How much it swells and brightens, over and over. 0 is still.
    var breath: CGFloat = 0
    /// How much stronger the blue in its folds is.
    var blue: CGFloat = 0
    /// What it hears. It swells and brightens with every word.
    var sway: Sway?

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
        get { .init(.init(radius, morph), .init(power, .init(breath, blue))) }
        set {
            radius = newValue.first.first
            morph = newValue.first.second
            power = newValue.second.first
            breath = newValue.second.second.first
            blue = newValue.second.second.second
        }
    }

    /// Every orb runs on one clock, so one can take over from another mid-drift
    /// and nobody sees it. That's how the logo's orb becomes the button.
    private static let start = Date.now

    /// Seconds for one breath, in and out.
    private static let pace = 3.2

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSince(Self.start)
            let wave = breath * sin(time / Self.pace * 2 * .pi)
            let _ = sway?.move(to: timeline.date)
            let voice = sway?.level ?? 0
            Rectangle()
                .colorEffect(Self.shader(time: time, radius: (radius + 2 * wave) * (1 + 0.3 * voice), morph: morph,
                                         power: power + 0.22 * wave + 0.45 * voice, blue: blue, voice: voice, flow: sway?.flow ?? 0))
        }
        .frame(width: 440, height: 440)
        .allowsHitTesting(false)
    }

    static func shader(time: Double = 0, radius: CGFloat = 1, morph: CGFloat = 0, power: CGFloat = 0, blue: CGFloat = 0,
                       voice: Double = 0, flow: Double = 0) -> Shader {
        ShaderLibrary.pairingOrb(
            .boundingRect, .float(time),
            .float(radius), .float(morph), .float(power), .float(blue), .float(voice), .float(flow),
            .color(.glow)
        )
    }
}

/// A place the orb waits before it becomes the button you swipe, and how it
/// looks there.
struct OrbRest {
    var radius: CGFloat
    var power: CGFloat
    var blue: CGFloat
    /// Whether it lights the air around it, as it does over the u.
    var hasAir = false
    /// It's the button already.
    var isButton = false
    var place: @MainActor (CGSize) -> CGPoint

    /// In the logo.
    static let logo = OrbRest(radius: LuxLogo.openingOrbRadius, power: LuxLogo.orbPower, blue: LuxLogo.orbBlue, hasAir: true) { LuxLogo.openingOrb(in: $0) }
    /// The button that connects, where it waits to be swiped up.
    static let button = OrbRest(radius: 28, power: 0.5, blue: 0, isButton: true) { CGPoint(x: $0.width / 2, y: $0.height - 112) }
    /// At the bottom right, beside the bar.
    static let corner = OrbRest(radius: 23, power: 0.5, blue: 0.55) { BottomBar.orb(in: $0) }
}

extension PairingOrb {
    init(_ rest: OrbRest) {
        self.init(radius: rest.radius, morph: 1, power: rest.power, blue: rest.blue)
    }
}

/// Three chevrons that point the way up. Each one comes forward out of the
/// dark, brightens and sinks back, from the bottom up. Between flashes there's
/// nothing there at all.
struct LiftHint: View {
    /// The first flash waits for the screen around it to arrive.
    @State private var start = Date.now.addingTimeInterval(1.1)

    /// Seconds from one flash to the next, for one chevron, and between chevrons.
    private static let every = 2.4
    private static let flash = 1.1
    private static let apart = 0.2

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSince(start).truncatingRemainder(dividingBy: Self.every)
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { index in
                    let light = Self.light((time - Double(2 - index) * Self.apart) / Self.flash)
                    Image(systemName: "chevron.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.text)
                        .scaleEffect(0.7 + 0.3 * light)
                        .blur(radius: 5 * (1 - light))
                        .opacity(light)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Up from nothing and back to nothing. `t` is 0 to 1 through the flash.
    private static func light(_ t: Double) -> Double {
        guard t > 0, t < 1 else { return 0 }
        let wave = sin(t * .pi)
        return wave * wave
    }
}

/// Words that come up out of a blur, left to right, as everything else does.
struct RevealText: View {
    var text: String
    var delay: Double
    /// Its numbers can change later, and roll over when they do.
    var isLive: Bool
    @State private var progress: CGFloat = 0
    @State private var isDone = false

    init(_ text: String, delay: Double = 0, isLive: Bool = false) { (self.text, self.delay, self.isLive) = (text, delay, isLive) }

    var body: some View {
        if isLive, isDone {
            Text(text).contentTransition(.numericText())
        } else {
            Text(text)
                .textRenderer(RevealRenderer(progress: progress))
                .onAppear {
                    withAnimation(.easeOut(duration: 0.8).delay(delay)) { progress = 1 } completion: { isDone = true }
                }
        }
    }
}

private struct RevealRenderer: TextRenderer, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let letters = layout.flatMap { $0 }.flatMap { $0 }
        for (index, letter) in letters.enumerated() {
            let start = CGFloat(index) / CGFloat(max(letters.count, 1)) * 0.65
            let t = min(max((progress - start) / 0.35, 0), 1)
            var copy = context
            copy.opacity = t
            copy.translateBy(x: 0, y: 9 * (1 - t))
            copy.addFilter(.blur(radius: 7 * (1 - t)))
            copy.draw(letter)
        }
    }
}

/// Counts up to a number, inside a line of words.
struct CountUp: View, Animatable {
    var value: Double
    var text: (Double) -> String
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(text(value)).monospacedDigit()
    }
}
