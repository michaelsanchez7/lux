import SwiftUI

/// The outlines of the Lux logo. The letters are Urbanist Bold, untouched. An
/// orb of light floats over the u, exactly as wide as the opening inside it.
/// They are the same numbers as `logo/lux-logo-white.svg`, so if the logo
/// changes there, change it here too. Keep the frame at `size`'s proportions.
nonisolated struct LogoShape: Shape {
    enum Part { case letters, orb }
    var part: Part

    /// The drawing's own size, in its own units, 1000 to the type size. It runs
    /// from the L to the x, and from the top of the orb to the foot of the u.
    static let size = CGSize(width: 1516, height: 783)
    /// The middle of the orb, and how far it is from there to its edge.
    static let orb = CGPoint(x: 690.2, y: 110)
    static let orbRadius: CGFloat = 106.6

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / Self.size.width
        let outline = switch part {
        case .letters: Self.letters
        case .orb: Path(ellipseIn: CGRect(x: Self.orb.x, y: Self.orb.y, width: 0, height: 0).insetBy(dx: -Self.orbRadius, dy: -Self.orbRadius))
        }
        return outline.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }

    private static let letters = Path { path in
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        path.addLines([at(0, 770), at(0, 70), at(122, 70), at(122, 648), at(413.3, 648), at(413.3, 770)])
        path.closeSubpath()

        path.move(to: at(461.6, 585))
        path.addLine(to: at(461.6, 270))
        path.addLine(to: at(583.6, 270))
        path.addLine(to: at(583.6, 552.8))
        path.addQuadCurve(to: at(598, 606.7), control: at(583.6, 582.4))
        path.addQuadCurve(to: at(636.8, 645.2), control: at(612.5, 630.9))
        path.addQuadCurve(to: at(690.3, 659.5), control: at(661.2, 659.5))
        path.addQuadCurve(to: at(744.1, 645.2), control: at(719.9, 659.5))
        path.addQuadCurve(to: at(782.5, 606.7), control: at(768.2, 630.9))
        path.addQuadCurve(to: at(796.8, 552.8), control: at(796.8, 582.4))
        path.addLine(to: at(796.8, 270))
        path.addLine(to: at(918.8, 270))
        path.addLine(to: at(919.3, 770))
        path.addLine(to: at(797.3, 770))
        path.addLine(to: at(796.8, 724.4))
        path.addQuadCurve(to: at(735.7, 767.3), control: at(771.3, 751.6))
        path.addQuadCurve(to: at(659.6, 783), control: at(700.1, 783))
        path.addQuadCurve(to: at(560, 756.3), control: at(605, 783))
        path.addQuadCurve(to: at(488.2, 684.7), control: at(514.9, 729.6))
        path.addQuadCurve(to: at(461.6, 585), control: at(461.6, 639.9))
        path.closeSubpath()

        path.addLines([
            at(999.3, 770), at(1182.3, 519), at(1000.8, 269.5), at(1151.3, 269.5), at(1257.4, 414.8), at(1363.9, 269.5),
            at(1514.2, 269.5), at(1332.9, 519), at(1515.9, 770), at(1365.3, 770), at(1257.4, 622.2), at(1149.9, 770),
        ])
        path.closeSubpath()
    }
}
