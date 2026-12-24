import SwiftUI

/// The name at the top of a page behind the bar, with a button across from it
/// if there is one. The middle of its capitals is level with the middle of the
/// button.
struct PageTitle<Trailing: View>: View {
    var text: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        Color.clear
            .frame(height: PageTitle.height)
            .overlay(alignment: .leading) {
                Text(text)
                    .font(.title)
                    .foregroundStyle(Color.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .alignmentGuide(VerticalAlignment.center) { $0[.lastTextBaseline] - BigTitle.capital / 2 }
                    .padding(.trailing, Trailing.self == EmptyView.self ? 0 : 104)
            }
            .overlay(alignment: .trailing) { trailing.fixedSize() }
    }

    static var height: CGFloat { 40 }
}

extension PageTitle where Trailing == EmptyView {
    init(_ text: String) { self.init(text: text) { EmptyView() } }
}

/// A page behind the bar: it scrolls, keeps clear of the clock, and fades out
/// before it gets there.
struct BarPage<Content: View>: View {
    var spacing = Space.s
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: spacing) { content }
                    .padding(.horizontal, Space.m)
                    .padding(.top, geo.safeAreaInsets.top + Space.m)
                    .padding(.bottom, geo.safeAreaInsets.bottom + BottomBar.space - 34)
                    .background { OwnInsets() }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .ignoresSafeArea()
            .environment(\.fit, .fit(width: geo.size.width))
        }
        .fadesUnderClock()
    }
}

extension View {
    /// What scrolls up fades out before it reaches the clock.
    func fadesUnderClock() -> some View {
        overlay(alignment: .top) {
            LinearGradient(stops: [.init(color: .background, location: 0), .init(color: .background, location: 0.15), .init(color: .background.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                // Down to where the title begins, so a button there isn't shaded.
                .frame(height: Space.m)
                .background(alignment: .bottom) { Color.background.frame(height: 100).offset(y: -Space.m) }
                .allowsHitTesting(false)
        }
    }
}
