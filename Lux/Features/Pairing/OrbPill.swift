import SwiftUI

/// The wide white button at the bottom that the orb becomes: it opens out from
/// the orb, and can close into it again. Put it where the orb is.
struct OrbPill: View {
    var title: String
    var width: CGFloat
    /// It's over the orb, and just like it.
    var isThere: Bool
    /// It has opened out.
    var isWide: Bool
    var action: () -> Void

    static let height: CGFloat = 60

    /// Where it is on the screen, and where the orb comes down to.
    static func place(in size: CGSize) -> CGPoint { CGPoint(x: size.width / 2, y: size.height - Space.xl - height / 2) }

    var body: some View {
        Button(action: action) {
            Capsule()
                .fill(.white)
                .frame(width: isWide ? width : 2 * OrbRest.button.radius, height: isWide ? Self.height : 2 * OrbRest.button.radius)
                .glowing(strength: isWide ? 1 : 0)
                // Always the same size round it, so it opens from the middle.
                .frame(width: width, height: Self.height)
                .overlay {
                    Text(title).font(.item).foregroundStyle(.black).opacity(isWide ? 1 : 0)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(PressableStyle())
        .opacity(isThere ? 1 : 0)
        .allowsHitTesting(isWide)
    }
}
