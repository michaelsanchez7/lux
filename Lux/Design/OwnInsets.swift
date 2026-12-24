import SwiftUI

/// Put behind what a scroll view holds, so the page alone decides how far that
/// stays from the clock. The system likes to add the same space again, now and
/// then, which leaves a gap at the top as if a title were missing, or pushes a
/// list down inside its card.
struct OwnInsets: UIViewRepresentable {
    func makeUIView(context: Context) -> Finder {
        let view = Finder(frame: .zero)
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: Finder, context: Context) { view.settle() }

    final class Finder: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            settle()
        }

        func settle() {
            var view = superview
            while let above = view, !(above is UIScrollView) { view = above.superview }
            guard let page = view as? UIScrollView, page.contentInsetAdjustmentBehavior != .never else { return }
            page.contentInsetAdjustmentBehavior = .never
        }
    }
}
