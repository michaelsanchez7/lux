import SwiftUI

/// What a camera looks at.
enum CameraView {
    case porch, driveway, pool, gate, garden, terrace

    var place: String {
        switch self {
        case .porch: "Front door"
        case .driveway: "Driveway"
        case .pool: "Pool"
        case .gate: "Side gate"
        case .garden: "Garden"
        case .terrace: "Terrace"
        }
    }

    var scene: LineScene {
        switch self {
        case .porch: .porch
        case .driveway: .driveway
        case .pool: .pool
        case .gate: .gate
        case .garden: .garden
        case .terrace: .terrace
        }
    }

    /// Cars on the street shine on its wall.
    fileprivate var facesStreet: Bool { self == .porch || self == .driveway }
}

/// What a camera sees, in the same white lines as setting up: a breeze in the
/// plants, ripples on the pool, headlights going by. It stands in for the picture
/// until there are real cameras.
struct CameraFeed: View {
    var view: CameraView
    var isOn: Bool
    /// Minutes back from now.
    var ago = 0
    /// Who was there then.
    var visitor: Visitor?
    /// How far into the clip of them it is, 0 to 1. Otherwise they keep still.
    var clip: Double?
    /// How wide the drawing is, as a part of the picture, and how far above the
    /// middle.
    var part: CGFloat = 0.86
    var rise: CGFloat = 8
    /// Something is in front of it.
    var isStill = false

    var body: some View {
        let moment = visitor.map { view.moment(clip ?? $0.still, of: $0) }
        GeometryReader { geo in
            ZStack {
                art(moment?.scene ?? view.scene, in: geo.size)
                if let guest = moment?.guest { art(guest, in: geo.size).opacity(moment?.strength ?? 1).transition(.opacity) }
                if view.facesStreet { Headlights(stop: moment?.car, ago: ago, isStill: isStill) }
            }
            // Off, the picture goes out like a light.
            .opacity(isOn ? 1 : 0.14)
        }
        .animation(.easeInOut(duration: 0.18), value: visitor)
        .background(.black)
        .accessibilityHidden(true)
    }

    private func art(_ scene: LineScene, in size: CGSize) -> some View {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2 - rise)
        return LineArt(scene: scene, lift: 0, orb: middle, rest: middle, middle: middle, width: size.width * part, isLit: isOn,
                       ago: Double(ago) * 60, pause: 1 / 30, isStill: isStill)
    }
}

/// Beside "Live", breathing slowly. It goes by the time, so they all do it together.
struct LiveDot: View {
    var size: CGFloat = 8
    var isStill = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
            let light = 0.625 + 0.375 * cos(timeline.date.timeIntervalSinceReferenceDate / 2.2 * 2 * .pi)
            Circle().fill(.white).opacity(light).glowing(strength: light)
        }
        .frame(width: size, height: size)
    }
}

/// The light of a car on the street, sliding along the wall every so often, or
/// staying on it when one has stopped.
private struct Headlights: View {
    /// How far along one is that has stopped, or is about to.
    var stop: CGFloat?
    var ago: Int
    var isStill: Bool

    /// Seconds between two cars, and how long one takes.
    private static let gap = 13.0, pass = 2.8

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
                let (along, strength) = place(at: timeline.date.timeIntervalSinceReferenceDate - Double(ago) * 60)
                let size = geo.size
                Ellipse()
                    .fill(.radialGradient(colors: [Color.glow.opacity(0.34), Color.glow.opacity(0.12), Color.glow.opacity(0)],
                                          center: .center, startRadius: 0, endRadius: geo.size.width * 0.34))
                    .frame(width: geo.size.width * 0.68, height: geo.size.width * 0.68)
                    // Longer up the wall than across it.
                    .scaleEffect(x: 0.62, y: 1.3)
                    .rotationEffect(.degrees(14))
                    // Along the wall, which runs down to the right.
                    .position(x: size.width * (1.4 * along - 0.2), y: size.height * (0.5 * along + 0.12))
                    .opacity(strength)
                    .blendMode(.plusLighter)
            }
        }
        .allowsHitTesting(false)
    }

    /// How far along the wall it is, and how bright.
    private func place(at time: Double) -> (along: CGFloat, strength: Double) {
        if let stop { return (stop, sqrt(sin(Double.pi * min(max(Double(stop), 0), 1))) * (0.94 + 0.06 * sin(time * 21))) }
        let along = time.truncatingRemainder(dividingBy: Self.gap) / Self.pass
        return (along, along < 1 ? sin(.pi * along) : 0)
    }
}
