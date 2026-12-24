import SwiftUI

/// The orb's way round the screen while it looks for a new device: from its
/// corner, over to one side, up to the other, and in to what it found.
struct OrbPath: ViewModifier, Animatable {
    /// The places it stops at.
    var stops: [CGPoint]
    /// How far along it is. A whole number is a stop.
    var along: CGFloat
    /// How far from there down to the button, 0 to 1.
    var fall: CGFloat
    /// Where the button is.
    var button: CGPoint
    /// How far back to where it started, when it's called off.
    var home: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
        get { .init(.init(along, fall), .init(home, .init(button.x, button.y))) }
        set {
            along = newValue.first.first
            fall = newValue.first.second
            home = newValue.second.first
            button = CGPoint(x: newValue.second.second.first, y: newValue.second.second.second)
        }
    }

    func body(content: Content) -> some View {
        content.position(Self.mix(Self.mix(Self.point(along, on: stops), button, fall), stops[0], home))
    }

    /// Bends through the stops instead of turning at them.
    static func point(_ along: CGFloat, on stops: [CGPoint]) -> CGPoint {
        guard stops.count > 1 else { return stops[0] }
        let index = min(max(Int(along), 0), stops.count - 2)
        let t = min(max(along - CGFloat(index), 0), 1)
        let from = stops[index], to = stops[index + 1]
        let before = stops[max(index - 1, 0)], after = stops[min(index + 2, stops.count - 1)]
        func bend(_ value: KeyPath<CGPoint, CGFloat>) -> CGFloat {
            let a = before[keyPath: value], b = from[keyPath: value], c = to[keyPath: value], d = after[keyPath: value]
            return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
        }
        return CGPoint(x: bend(\.x), y: bend(\.y))
    }

    private static func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

/// One ring of light sent out from the orb.
struct Wave: Identifiable {
    let id = UUID()
    var start = Date.now
    var from: CGPoint
    /// How far it gets before it's gone.
    var reach: CGFloat
    var seconds: Double
}

extension Wave {
    /// How far out the ring is by then. Quick to leave, slower the further it gets.
    func front(at t: Double) -> CGFloat { reach * (1 - pow(1 - t, 1.8)) }
}

/// Shows only what this ring has passed over, and all of it once it's gone by.
/// Nothing at all before then.
struct Reveal: ViewModifier {
    var wave: Wave?

    func body(content: Content) -> some View {
        content.mask {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    guard let wave else { return }
                    let t = timeline.date.timeIntervalSince(wave.start) / wave.seconds
                    guard t > 0 else { return }
                    guard t < 1 else { return context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black)) }
                    let front = wave.front(at: t)
                    context.fill(Path(ellipseIn: CGRect(x: wave.from.x - front, y: wave.from.y - front, width: front * 2, height: front * 2)),
                                 with: .radialGradient(Gradient(stops: [.init(color: .black, location: max(front - 60, 0) / max(front, 1)), .init(color: .clear, location: 1)]),
                                                       center: wave.from, startRadius: 0, endRadius: front))
                }
            }
        }
    }
}

/// The rings, as light on the dark.
struct Waves: View {
    var waves: [Wave]

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                // Too faint to see. The first ring drawn is slow, so this one
                // gets that over with before anything is moving.
                draw(Wave(from: CGPoint(x: size.width / 2, y: size.height / 2), reach: 60, seconds: 1), at: 0.5, in: context, strength: 0.004)
                for wave in waves {
                    let t = timeline.date.timeIntervalSince(wave.start) / wave.seconds
                    guard t > 0, t < 1 else { continue }
                    draw(wave, at: t, in: context)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ wave: Wave, at t: Double, in context: GraphicsContext, strength: Double = 1) {
        let front = wave.front(at: t)
        // Fainter all the way.
        let light = strength * min(t / 0.12, 1) * pow(1 - t, 1.3)
        let trail: CGFloat = 46, lead: CGFloat = 12
        let edge = front + lead
        let stops: [Gradient.Stop] = [
            .init(color: .white.opacity(0), location: max(front - trail, 0) / edge),
            .init(color: .glow.opacity(light * 0.1), location: max(front - trail * 0.4, 0) / edge),
            .init(color: .glow.opacity(light * 0.42), location: front / edge),
            .init(color: .white.opacity(0), location: 1),
        ]
        context.fill(Path(ellipseIn: CGRect(x: wave.from.x - edge, y: wave.from.y - edge, width: edge * 2, height: edge * 2)),
                     with: .radialGradient(Gradient(stops: stops), center: wave.from, startRadius: 0, endRadius: edge))
    }
}
