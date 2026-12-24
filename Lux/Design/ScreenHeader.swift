import SwiftUI

/// Where things go on a screen that opens over the rooms. A device's has two
/// squares, one above the other, as big as fit. What's left over them is for the
/// title. A scene's screen starts on the same line.
struct ScreenPlan {
    /// Between the cards, and round them.
    static let gap = Space.edge
    /// From under the clock to as far from the bottom of the screen as from its sides.
    var height: CGFloat
    /// How big the squares are.
    var side: CGFloat
    /// From under the clock to the first card.
    var space: CGFloat
    /// From under the clock to the button back, the same on every screen.
    var top: CGFloat

    init(_ geo: GeometryProxy) {
        let gap = Self.gap, header = ScreenHeader<EmptyView>.height
        height = geo.size.height + geo.safeAreaInsets.bottom - gap
        // As wide as the slider beside them leaves room for, if two of them fit.
        side = min(geo.size.width - 3 * gap - SlidePill<DragGesture>.thickness, (height - header - 2 * gap) / 2)
        space = height - 2 * side - gap
        top = min(Space.m, (space - header) / 2)
    }

    /// The least there can be over the cards for a big title.
    var leastForBigTitle: CGFloat { top + ScreenHeader<EmptyView>.height + BigTitle.height + 2 * Space.l - Space.s }
}

/// The top of a screen that opens over the rooms: the button back, any other
/// button across from it, and the name halfway between those and the first card.
struct BigHeader<Trailing: View, Beside: View>: View {
    var title: String
    var room: String
    var plan: ScreenPlan
    /// From under the clock to the first card.
    var space: CGFloat
    var isShown: Bool
    var onBack: () -> Void
    @ViewBuilder var trailing: Trailing
    /// Level with the title, across from it.
    @ViewBuilder var beside: Beside

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                HeaderButton(symbol: "chevron.left", label: "Back", action: onBack)
                Spacer()
                trailing
            }
            // Glass can't be blurred, so these only fade.
            .opacity(isShown ? 1 : 0)
            BigTitle(title: title, room: room)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Its middle is level with the middle of the name's capitals,
                // and it doesn't move the name.
                .overlay(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) {
                    beside.alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + BigTitle.capital / 2 }
                }
                .arrives(isShown)
                .frame(maxHeight: .infinity)
        }
        .padding(.top, plan.top)
        .frame(height: space)
    }
}

extension BigHeader where Beside == EmptyView {
    init(title: String, room: String, plan: ScreenPlan, space: CGFloat, isShown: Bool, onBack: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, room: room, plan: plan, space: space, isShown: isShown, onBack: onBack, trailing: trailing) { EmptyView() }
    }
}

/// What it is and where, as big as a room's name on its page.
struct BigTitle: View {
    var title: String
    var room: String
    /// About how tall it is.
    static var height: CGFloat { 50 }
    /// How tall a capital of the name is.
    static var capital: CGFloat { 24 }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).font(.title).foregroundStyle(Color.text)
            Text(room).font(.note).foregroundStyle(Color.textQuiet)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        // From the tops of its capitals to the line its last words stand on.
        // Lines of text have more room over them than that, which isn't seen.
        .padding(.top, -8.5)
        .padding(.bottom, -4)
    }
}

/// The same for the shortest iPhones: small and in the middle, between the
/// button back and any other.
struct ScreenHeader<Trailing: View>: View {
    var title: String
    var room: String
    var onBack: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            VStack(spacing: Space.line) {
                Text(title).font(.item).foregroundStyle(Color.text)
                Text(room).font(.note).foregroundStyle(Color.textQuiet)
            }
            .lineLimit(1)
            .padding(.horizontal, 52)
            HStack {
                HeaderButton(symbol: "chevron.left", label: "Back", action: onBack)
                Spacer()
                trailing
            }
        }
        .frame(height: Self.height)
    }

    static var height: CGFloat { 44 }
}

/// What's on a round button up there.
struct HeaderSymbol: View {
    var symbol: String
    var size: CGFloat = 17

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(Color.text)
            .frame(width: 44, height: 44)
            .contentShape(.circle)
    }
}

/// The one plus there is, wherever something can be added, always in its dark
/// circle. The one at the end of the rooms is drawn in `Shaders.metal` with the
/// same shape.
struct Plus: View {
    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.text)
            // As big as the devices' circles.
            .frame(width: 40, height: 40)
            .background(Color.cardRaised, in: .circle)
    }
}

struct HeaderButton: View {
    var symbol: String
    var label: String
    var size: CGFloat = 17
    var action: () -> Void

    var body: some View {
        Button(action: action) { HeaderSymbol(symbol: symbol, size: size) }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(label)
    }
}
