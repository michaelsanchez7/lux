import SwiftUI

/// A card that has been tapped, with all there is of it. It comes in like a
/// device's screen: over the page it was on, which stays there, out of focus.
struct FullPage<Beside: View, Content: View>: View {
    var title: String
    var place: String
    /// Something has been opened from it, and is in front.
    var isCovered = false
    /// On its way out, so what's behind it can come back.
    var onClose: () -> Void
    /// At the end of the title's line.
    @ViewBuilder var beside: Beside
    /// Told whether its pieces can come in.
    @ViewBuilder var content: (Bool) -> Content

    @State private var isShown = false
    @State private var isLeaving = false

    var body: some View {
        GeometryReader { geo in
            let plan = ScreenPlan(geo), space = max(plan.space, plan.leastForBigTitle)

            VStack(spacing: 0) {
                BigHeader(title: title, room: place, plan: plan, space: space, isShown: isShown && !isLeaving && !isCovered, onBack: close) {} beside: { beside }
                    .padding(.horizontal, ScreenPlan.gap)
                content(isShown)
                    .environment(\.fit, .fit(width: geo.size.width))
                    .blur(radius: isLeaving ? 10 : isCovered ? 14 : 0)
                    .opacity(isLeaving ? 0 : isCovered ? 0.25 : 1)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .allowsHitTesting(!isLeaving && !isCovered)
        .onAppear { withAnimation(Motion.standard) { isShown = true } }
    }

    private func close() {
        onClose()
        withAnimation(Motion.standard) { isLeaving = true }
    }
}

extension View {
    /// Opens a card that can fill the screen.
    @ViewBuilder func expands(_ action: (() -> Void)?) -> some View {
        if let action {
            contentShape(.rect(cornerRadius: Radius.card))
                .onTapGesture(perform: action)
                .accessibilityAddTraits(.isButton)
        } else {
            self
        }
    }

    /// What scrolls up fades out before it reaches the title.
    func fadesUnderTitle() -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
                Color.black
            }
        }
    }
}
