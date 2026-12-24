import SwiftUI

/// Everything worth knowing about, in one place: what's red, and what the
/// cameras have seen. One pile of cards for each device, the latest first. Tap
/// one for the rest of its pile, or for the device if it's the only one. Once
/// it's been opened it's gone from here.
struct AlertsView: View {
    /// The whole home is out of the way.
    var isAway = false
    var onOpen: (Device.ID) -> Void

    @Environment(House.self) private var house
    @State private var isHere = false
    /// What was new when this page came up. It keeps its dot until you leave.
    @State private var news: Set<Alert.ID> = []
    /// The piles that have been opened out.
    @State private var open: Set<Device.ID> = []
    private var isShown: Bool { isHere && !isAway }

    var body: some View {
        let alerts = house.alerts, piles = house.alertPiles
        let new = alerts.count { news.contains($0.id) }, all = "\(alerts.count) alert\(alerts.count == 1 ? "" : "s")"

        BarPage {
            VStack(alignment: .leading, spacing: Space.xs) {
                PageTitle("Alerts")
                Text(alerts.isEmpty ? "No alerts" : new == 0 ? all : "\(new) new · \(all)")
                    .font(.note)
                    .foregroundStyle(Color.textQuiet)
                    .contentTransition(.numericText(value: Double(alerts.count)))
            }
            .padding(.horizontal, Space.margin - Space.m)
            .padding(.bottom, Space.m)
            .arrives(isShown)

            VStack(spacing: Space.s) {
                ForEach(Array(piles.enumerated()), id: \.element.id) { index, pile in
                    AlertPile(pile: pile, isOpen: open.contains(pile.id)) { news.contains($0.id) } onToggle: {
                        withAnimation(Motion.standard) { _ = open.remove(pile.id) ?? open.insert(pile.id).memberAfterInsert }
                    } onOpen: { alert in
                        onOpen(pile.id)
                        // Seen to, so it goes.
                        withAnimation(Motion.standard) { _ = house.alertsOpened.insert(alert.id) }
                    }
                    .arrives(isShown, order: index + 1)
                    .transition(.arrive)
                }
            }
            // It came in while you were looking.
            .animation(Motion.standard, value: alerts.map(\.id))
        }
        .onAppear {
            isHere = true
            look()
        }
        .onChange(of: alerts.first?.id) { look() }
    }

    private func look() {
        withAnimation(Motion.standard) {
            news.formUnion(house.alerts.filter(house.isNews).map(\.id))
            house.alertsSeen = House.clock
        }
    }
}

extension View {
    /// A red dot at the top right, with a gap cut out round it. `inset` is how
    /// far in from the corner its edge is.
    func newsDot(_ isShown: Bool, size: CGFloat = 9, gap: CGFloat = 2.5, inset: CGSize = .zero) -> some View {
        // A mask, so it's a real hole. Anything drawn here would show on glass.
        mask {
            Rectangle()
                .padding(-4)
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .frame(width: size + 2 * gap, height: size + 2 * gap)
                        .offset(x: gap - inset.width, y: inset.height - gap)
                        .scaleEffect(isShown ? 1 : 0.01)
                        .opacity(isShown ? 1 : 0)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
        }
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(Color.high)
                .frame(width: size, height: size)
                .offset(x: -inset.width, y: inset.height)
                .scaleEffect(isShown ? 1 : 0.01)
                .opacity(isShown ? 1 : 0)
        }
    }
}
