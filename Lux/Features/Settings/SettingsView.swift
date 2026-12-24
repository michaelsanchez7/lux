import SwiftUI

/// You and your home: who you are, where it is, what you want to hear about.
struct SettingsView: View {
    /// The whole home is out of the way.
    var isAway = false
    /// Look for another address.
    var onMove: () -> Void
    /// Start over from the logo.
    var onSetUp: () -> Void

    @Environment(House.self) private var house
    @AppStorage("ownerName") private var name = ""
    @AppStorage("homeAddress") private var address = ""
    @State private var isHere = false
    private var isShown: Bool { isHere && !isAway }

    var body: some View {
        BarPage(spacing: Space.s) {
            PageTitle("Settings")
                .padding(.horizontal, Space.margin - Space.m)
                .padding(.bottom, Space.m)
                .arrives(isShown)

            you.arrives(isShown, order: 1)
            home.arrives(isShown, order: 2)

            ListTitle("Alert me about")
                .padding(.horizontal, Space.margin - Space.m)
                .padding(.top, Space.m)
                .arrives(isShown, order: 3)
            VStack(spacing: 14) {
                ForEach(Alert.Topic.allCases) { topic in
                    SwitchRow(name: topic.name, symbol: topic.symbol, isOn: Binding {
                        !house.muted.contains(topic)
                    } set: { isOn in
                        if isOn { house.muted.remove(topic) } else { house.muted.insert(topic) }
                    })
                }
            }
            .padding(14)
            // As far in as the arrow on the card above.
            .padding(.trailing, 6)
            .background(Color.card, in: .rect(cornerRadius: Radius.card))
            .arrives(isShown, order: 4)

            Button(action: onSetUp) {
                HStack(spacing: 14) {
                    RoundIcon(symbol: "arrow.counterclockwise", color: .plain, isOn: false, size: 48)
                    Text("Set up again").font(.item).foregroundStyle(Color.text)
                    Spacer()
                }
                .padding(14)
                .background(Color.card, in: .rect(cornerRadius: Radius.card))
                .contentShape(.rect(cornerRadius: Radius.card))
            }
            .buttonStyle(PressableStyle())
            .padding(.top, Space.m)
            .arrives(isShown, order: 5)
        }
        .onAppear { isHere = true }
    }

    private var you: some View {
        HStack(spacing: 14) {
            RoundIcon(symbol: "person.fill", color: .lux, isOn: true, size: 48)
            TextField("Your name", text: $name, prompt: Text("Your name").foregroundStyle(Color.textQuiet))
                .font(.item)
                .foregroundStyle(Color.text)
                .tint(Color.glow)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .frame(height: 48)
        }
        .padding(14)
        .background(Color.card, in: .rect(cornerRadius: Radius.card))
    }

    /// Its floor plan, with a light on in every room where something is. Tap it
    /// if you've moved.
    private var home: some View {
        Button(action: onMove) {
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { geo in
                    FloorPlan(width: geo.size.width * 0.88, middle: CGPoint(x: geo.size.width / 2, y: geo.size.height / 2), lights: lights)
                }
                .frame(height: 244)
                HStack(spacing: Space.s) {
                    VStack(alignment: .leading, spacing: Space.line) {
                        Text(address.isEmpty ? "Add your address" : address.streetLine).font(.item).foregroundStyle(Color.text)
                        Text("\(house.rooms.count) rooms, \(house.devices.count) devices").font(.note).foregroundStyle(Color.textQuiet)
                    }
                    .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.textQuiet)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .background(Color.card, in: .rect(cornerRadius: Radius.card))
            .contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(PressableStyle())
    }

    private var lights: [Bool] {
        FloorPlan.rooms.map { place in house.rooms.first { $0.id == place.id }.map { $0.onCount > 0 } ?? false }
    }
}

extension String {
    /// The first line of an address: "24 Alder Lane" of "24 Alder Lane, Austin".
    var streetLine: String {
        split(whereSeparator: { $0 == "," || $0.isNewline }).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? self
    }
}
