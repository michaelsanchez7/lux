import SwiftUI

/// Watching over the home: what the cameras see, what they've all noticed,
/// then every lock, door and window.
struct SecurityView: View {
    /// Something is in front of it, so the pictures can rest.
    var isCovered = false
    /// The whole home is out of the way.
    var isAway = false
    var onOpen: (Device.ID) -> Void
    /// Shows everything the cameras have seen.
    var onExpand: () -> Void
    /// Add a camera, or a door or window.
    var onAdd: (Sought) -> Void
    @Environment(House.self) private var house

    /// None of it is in a room, so it has the orb's colours.
    static let color = RoomColor.lux
    private static let gap = Space.s

    /// Every door and window. Any that were open when this page came up are
    /// first, and then they stay put, so nothing moves away from under a finger.
    @State private var order: [Device.ID] = []
    @State private var position = ScrollPosition()
    @State private var isHere = false
    private var isShown: Bool { isHere && !isAway }

    var body: some View {
        GeometryReader { geo in
            let side = (geo.size.width - 2 * Space.m - Self.gap) / 2, fit = CGFloat.fit(width: geo.size.width)
            let cameras = house.cameras, rows = CGFloat((cameras.count + 1) / 2)
            // What's left between the pictures and the bar.
            let above = Space.m + OnHeader<EmptyView>.height + Space.l + rows * (side + Self.gap)
            let activity = ActivityCard.height(space: geo.size.height + geo.safeAreaInsets.bottom - BottomBar.top - above, fit: fit)

            ScrollView {
                VStack(alignment: .leading, spacing: Self.gap) {
                    OnHeader(title: "Cameras", count: cameras.count, on: cameras.count(where: \.isOn), color: Self.color) {
                        Button { onAdd(.camera) } label: {
                            Plus()
                                .contentShape(.circle.inset(by: -8))
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("Add a camera")
                    }
                        .padding(.horizontal, Space.margin - Space.m)
                        .padding(.bottom, Space.l - Self.gap)
                        .arrives(isShown)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Self.gap), count: 2), spacing: Self.gap) {
                        ForEach(Array(cameras.enumerated()), id: \.element.id) { index, camera in
                            CameraTile(camera: camera, side: side, isStill: isCovered || isAway) { onOpen(camera.id) }
                                .arrives(isShown, order: 1 + index)
                                .transition(.arrive)
                        }
                    }

                    if !cameras.isEmpty {
                        ActivityCard(events: house.sightings, symbol: "video.fill", isOn: cameras.contains(where: \.isOn), side: activity, onExpand: onExpand)
                        .arrives(isShown, order: 1 + cameras.count)
                        .transition(.arrive)
                    }

                    doors
                        .padding(.horizontal, Space.margin - Space.m)
                        .padding(.top, Space.m)
                }
                .padding(.horizontal, Space.m)
                .padding(.top, geo.safeAreaInsets.top + Space.m)
                .padding(.bottom, geo.safeAreaInsets.bottom + BottomBar.space - 34)
                .background { OwnInsets() }
            }
            .scrollIndicators(.hidden)
            .scrollPosition($position)
            // It keeps clear of the clock by itself, above. Left to the system,
            // taps landed that much too low once it had been scrolled.
            .ignoresSafeArea()
            .environment(\.fit, fit)
        }
        .onAppear {
            isHere = true
            guard order.isEmpty else { return }
            let openings = house.openings
            order = (openings.filter(\.isOpen) + openings.filter { !$0.isOpen }).map(\.id)
        }
        // A new one goes last, over the plus, and the page moves down to it before it's back.
        .onChange(of: house.openings.map(\.id)) { old, new in
            order = order.filter(new.contains) + new.filter { !order.contains($0) }
            guard new.count > old.count else { return }
            Task { position.scrollTo(edge: .bottom) }
        }
        .fadesUnderClock()
    }

    private var doors: some View {
        VStack(alignment: .leading, spacing: 0) {
            let devices = order.compactMap { house[device: $0] }, first = 2 + house.cameras.count
            ListTitle("Windows and Entryways")
                .arrives(isShown, order: first)
            ForEach(Array(devices.enumerated()), id: \.element.id) { index, device in
                DeviceRow(device: device, color: Self.color) {
                    withAnimation(Motion.quick) { house.toggle(device.id) }
                } onOpen: {
                    onOpen(device.id)
                }
                .arrives(isShown, order: first + 1 + index)
                .transition(.arrive)
            }
            AddRow(text: "Add an entryway") { onAdd(.entryway) }
                .arrives(isShown, order: first + 1 + devices.count)
        }
    }
}

/// What one camera sees now. Tap it for the camera.
struct CameraTile: View {
    var camera: Device
    var side: CGFloat
    var isStill: Bool
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            ZStack(alignment: .bottom) {
                CameraFeed(view: camera.view ?? .porch, isOn: camera.isOn, part: 0.86, rise: 12, isStill: isStill)
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
                HStack {
                    Text(camera.placeName).foregroundStyle(camera.isOn ? Color.text : Color.textQuiet)
                    Spacer()
                    HStack(spacing: 6) {
                        if camera.isOn { LiveDot(size: 6, isStill: isStill) }
                        Text(camera.isOn ? "Live" : "Off").foregroundStyle(Color.textQuiet)
                    }
                    .fixedSize()
                }
                .font(.note)
                .lineLimit(1)
                .padding(.horizontal, Space.m)
                .padding(.bottom, 14)
            }
            .frame(width: side, height: side)
            .background(.black)
            .clipShape(.rect(cornerRadius: Radius.row))
            .overlay { RoundedRectangle(cornerRadius: Radius.row).strokeBorder(.white.opacity(0.1), lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
    }
}
