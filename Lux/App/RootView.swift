import SwiftUI

/// Opens on the logo, which lights up from the orb over the u. The first time it
/// goes on to setting up the home: where it is, then everything in it. After
/// that straight to the rooms, with the orb dropping to its corner beside the bar.
struct RootView: View {
    enum Stage { case opening, setup, home }
    /// A card that can fill the screen: a room's scenes, or what the cameras
    /// have seen.
    enum Page { case scenes(Room.ID), cameras }

    @AppStorage("hasSetUpHome") private var hasSetUpHome = false
    @AppStorage("homeAddress") private var address = ""
    @State private var house = House.sample
    @State private var stage = Stage.opening
    /// The logo is there, still dark.
    @State private var isLogoHere = false
    /// The orb has left it, and it fades.
    @State private var isLogoGone = false
    /// How far the orb in the logo is on, 0 to 1.
    @State private var light = 0.0
    /// Setting up is drawn behind the logo, unseen but for the orb, which it
    /// takes over from the logo in the same place. Its first frame is slow, so
    /// it's out of the way before anything has to move.
    @State private var isSetupWaiting = false
    /// The rooms are drawn behind it too, once the home is set up.
    @State private var isHomeWaiting = false
    /// The orb is on its way from the logo to its corner, and how far, 0 to 1.
    @State private var isOrbFalling = false
    @State private var fallen: CGFloat = 0
    /// The floor plan is there, so connecting the devices comes next. It's drawn
    /// under it before that, unseen, for the same reason.
    @State private var isConnecting = false
    @State private var isConnectWaiting = false
    @State private var isPlanGone = false
    /// A device's screen is drawn once behind the logo, unseen, for the same
    /// reason. Otherwise the first one you open stops halfway in.
    @State private var isRehearsing = false
    /// The light effects are loading.
    @State private var preparing: Task<Void, Never>?
    /// The opening has been tapped away, or has run its time.
    @State private var isLeaving = false
    /// The device that's open, if any.
    @State private var device: Device.ID?
    @State private var isDeviceLeaving = false
    /// The scene that's open, if any, or a new one, and its room.
    @State private var scene: (room: Room.ID, id: RoomScene.ID?)?
    @State private var isSceneLeaving = false
    /// The card that fills the screen, if any.
    @State private var page: Page?
    @State private var isPageLeaving = false
    /// Counts what's been opened. Something opened again while it's still on its
    /// way out has to start afresh, or it would stay out of sight.
    @State private var opened = (device: 0, scene: 0, page: 0)
    @State private var place = Place.rooms
    /// Looking for something new: the one it'll find, if there is one, and where
    /// that goes.
    @State private var adding: (sought: Sought, device: Device?, place: Room.ID)?
    /// Looking for another address, from the settings.
    @State private var isMoving = false
    /// Lux has been asked something, and its orb is up answering.
    @State private var isAsking = false
    /// How far the orb had risen when it was let go of.
    @State private var press: CGFloat = 0
    /// The rooms are out of the way of whatever is in front.
    @State private var isHomeAway = false

    /// Something is open over the page, or over the rooms if there isn't one.
    private var isPageCovered: Bool { (device != nil && !isDeviceLeaving) || (scene != nil && !isSceneLeaving) }
    private var isCovered: Bool { isPageCovered || (page != nil && !isPageLeaving) }

    var body: some View {
        ZStack {
            if stage == .opening, isRehearsing, let device = house.devices.first(where: \.isHigh) ?? house.devices.first {
                DeviceView(device: device, color: .blue) {} onRemove: {}
                    .environment(\.isRehearsal, true)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Color.background.ignoresSafeArea()
            }

            if stage == .setup || (stage == .opening && isSetupWaiting) {
                ZStack {
                    if isConnecting || isConnectWaiting {
                        ConnectView(connection: .home(house), origin: .button, isShown: isConnecting, onDone: finishSetup)
                            .opacity(isConnecting ? 1 : 0.004)
                            .allowsHitTesting(isConnecting)
                    }
                    if !isPlanGone {
                        AddressView(origin: .logo, asksName: true, isShown: stage == .setup) {
                            address = $0
                            isConnectWaiting = true
                        } onDone: {
                            isConnecting = true
                            Task {
                                try? await Task.sleep(for: .seconds(0.3))
                                isPlanGone = true
                            }
                        }
                    }
                }
                .transition(.opacity)
            }

            if stage == .home || isHomeWaiting {
                home
                    // It's drawn unseen first. Then it comes up as the orb gets
                    // to its corner, or out of the dark after the setup.
                    .animation(.easeOut(duration: 0.7)) { $0.opacity(stage == .home ? 1 : 0.004) }
                    .accessibilityHidden(stage != .home)
                    .transition(.identity)
            }

            if isOrbFalling { FallingOrb(fallen: fallen).transition(.identity) }

            if stage == .opening {
                LuxLogo(size: LuxLogo.openingSize, light: light, hasOrb: !isSetupWaiting && !isOrbFalling)
                    .opacity(isLogoHere ? 1 : 0)
                    .modifier(Gone(amount: isLogoGone ? 1 : 0))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.modifier(active: Gone(amount: 1), identity: Gone(amount: 0))
                        // They stay until the orb is inside the u, and go as it falls away.
                        .animation(.easeInOut(duration: 0.45).delay(0.2)))
            }

            Group {
                switch page {
                case .scenes(let id):
                    if let room = house.rooms.first(where: { $0.id == id }) {
                        ScenesPage(room: room, isCovered: isPageCovered, onOpen: { open($0, in: id) }, onClose: closePage)
                    }
                case .cameras:
                    ActivityPage(place: "Cameras", events: house.allSightings, symbol: "video.fill", isOn: house.cameras.contains(where: \.isOn),
                                 isCovered: isPageCovered, onOpen: { open($0) }, onClose: closePage)
                case nil:
                    EmptyView()
                }
            }
            .id(opened.page)

            // Under the devices, since an answer can open one.
            if isAsking {
                AskView(press: press, isCovered: isPageCovered) { open($0) } onClose: {
                    withAnimation(Motion.standard) { isHomeAway = false }
                } onClosed: {
                    isAsking = false
                }
                .transition(.identity)
            }

            if let device, let shown = house[device: device], let room = house.room(of: device) {
                // Security's have the orb's colours, and everything else its room's.
                DeviceView(device: shown, color: shown.kind == .camera || shown.kind.isOpening ? SecurityView.color : room.color, onClose: closeDevice) {
                    remove(shown.id)
                }
                    .id(opened.device)
            }

            if let scene, let room = house.rooms.first(where: { $0.id == scene.room }) {
                SceneView(room: room, scene: room.scenes.first { $0.id == scene.id }, now: house.minute, onClose: closeScene)
                    .id(opened.scene)
                    .transition(.opacity)
            }

            if let adding {
                ConnectView(connection: adding.device.map { Connection.device($0) } ?? .nothing(adding.sought), origin: .corner) {
                    if let device = adding.device { house.pair(device, into: adding.place) }
                } onCancel: {
                    withAnimation(Motion.standard.delay(0.1)) { isHomeAway = false }
                } onCancelled: {
                    // The orb is back beside the bar, which takes it over unseen.
                    self.adding = nil
                } onDone: {
                    withAnimation(Motion.reveal) { self.adding = nil; isHomeAway = false }
                }
                .transition(.asymmetric(insertion: .identity, removal: .identity))
            }

            if isMoving {
                AddressView(origin: .corner, address: address, button: "Done") {
                    withAnimation(Motion.standard.delay(0.1)) { isHomeAway = false }
                } onCancelled: {
                    isMoving = false
                } onFound: {
                    address = $0
                } onDone: {
                    withAnimation(Motion.reveal) { isMoving = false; isHomeAway = false }
                }
                .transition(.identity)
            }

            // A tap skips the rest of the opening.
            if stage == .opening, isLogoHere {
                Color.clear.contentShape(.rect).onTapGesture { Task { await enter() } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Not inside the stack: a screen on its way out is drawn at the very
        // back, and would fade behind it, unseen.
        .background(Color.background.ignoresSafeArea())
        .environment(house)
        .task { await start() }
        .task {
            // Keeps the time, from one minute to the next.
            while !Task.isCancelled {
                let left = 60 - House.clock.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(left / House.clockRate + 0.05))
                withAnimation(Motion.reveal) { house.keepTime() }
            }
        }
    }

    /// The rooms and the other pages, with the bar over them.
    private var home: some View {
        ZStack {
            HomeView(isCurrent: place == .rooms, isAway: isHomeAway || stage != .home, cardCount: RoomRing.cards(for: house.rooms)) {
                open($0)
            } onScene: { room in
                open(nil, in: room)
            } onScenes: { room in
                expand(.scenes(room))
            } onAdd: { room in
                add(.device, to: room)
            }

            Group {
                switch place {
                case .rooms: EmptyView()
                case .security: SecurityView(isCovered: isCovered, isAway: isHomeAway) { open($0) } onExpand: { expand(.cameras) } onAdd: { add($0, to: house.outside.id) }
                case .alerts: AlertsView(isAway: isHomeAway) { open($0) }
                case .settings: SettingsView(isAway: isHomeAway, onMove: move, onSetUp: setUpAgain)
                }
            }
            // Its pieces come in by themselves.
            .transition(.asymmetric(insertion: .identity, removal: .modifier(active: Away(isAway: true), identity: Away(isAway: false))))
        }
        .blur(radius: isCovered ? 14 : 0)
        // Behind two things at once there's nothing left of it to see.
        .opacity(isCovered ? (isPageCovered && page != nil && !isPageLeaving ? 0 : 0.25) : 1)
        .modifier(Away(isAway: isHomeAway))
        .allowsHitTesting(!isCovered && !isHomeAway)
        .overlay {
            BottomBar(place: $place, hasNews: house.hasNews && place != .alerts, isShown: !isCovered && !isHomeAway, hasOrb: adding == nil && !isMoving && !isAsking && !isCovered && !isOrbFalling) {
                press = $0
                isAsking = true
                withAnimation(.easeOut(duration: 0.35)) { isHomeAway = true }
            }
        }
    }

    private func start() async {
        // The orb is a light effect. Loaded first, so it comes on smoothly.
        try? await PairingOrb.shader().compile(as: .colorEffect)
        preparing = Task { await prepare() }
        withAnimation(.easeOut(duration: 0.6)) { isLogoHere = true }
        // It's there in the dark for a moment, then the orb comes on.
        withAnimation(.timingCurve(0.3, 0, 0.25, 1, duration: 1.5).delay(0.6)) { light = 1 }
        // Once the light has settled and nothing on screen is moving.
        try? await Task.sleep(for: .seconds(2.15))
        isRehearsing = true
        try? await Task.sleep(for: .seconds(0.25))
        isRehearsing = false
        guard !isLeaving else { return }
        if hasSetUpHome {
            isHomeWaiting = true
            try? await Task.sleep(for: .seconds(0.45))
        } else {
            isSetupWaiting = true
            try? await Task.sleep(for: .seconds(1))
        }
        await preparing?.value
        await enter()
    }

    /// Loads the light effects while the first words are up, so nothing stalls after it.
    private func prepare() async {
        try? await PairingLight.shader().compile(as: .colorEffect)
        await RoomRing.prepare(rooms: house.rooms)
    }

    private func enter() async {
        guard stage == .opening, !isLeaving else { return }
        isLeaving = true
        if !isSetupWaiting, !isHomeWaiting {
            // Tapped early. The orb has to be lit before it can be handed over.
            withAnimation(.easeOut(duration: 0.25)) { isLogoHere = true; light = 1 }
            try? await Task.sleep(for: .seconds(0.3))
            // It waits on the lit logo, not on something half drawn.
            await preparing?.value
            if hasSetUpHome { isHomeWaiting = true } else { isSetupWaiting = true }
            try? await Task.sleep(for: .seconds(hasSetUpHome ? 0.15 : 0.05))
        }
        guard hasSetUpHome else { return withAnimation(Motion.reveal) { stage = .setup } }
        isOrbFalling = true
        try? await Task.sleep(for: .seconds(0.05))
        withAnimation(.easeInOut(duration: 0.65).delay(0.2)) { isLogoGone = true }
        withAnimation(Motion.fall) { fallen = 1 }
        // Nearly there. Nothing else moves before that.
        try? await Task.sleep(for: .seconds(0.95))
        withAnimation(Motion.reveal) { stage = .home }
        // It's still by then, and the bar's own takes over unseen.
        try? await Task.sleep(for: .seconds(Motion.fallTime - 0.95 + 0.1))
        (isOrbFalling, isHomeWaiting, fallen) = (false, false, 0)
    }

    private func finishSetup() {
        // Drawn in the dark first, so its fade is seen from the start.
        isHomeWaiting = true
        Task {
            try? await Task.sleep(for: .seconds(0.1))
            hasSetUpHome = true
            withAnimation(Motion.reveal) { stage = .home }
            isHomeWaiting = false
        }
    }

    private func move() {
        guard !isMoving else { return }
        isMoving = true
        withAnimation(.easeOut(duration: 0.35)) { isHomeAway = true }
    }

    /// The home goes dark, and it all starts over from the logo.
    private func setUpAgain() {
        withAnimation(.easeOut(duration: 0.35)) { isHomeAway = true }
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            (isLogoHere, isLogoGone, light, isLeaving) = (false, false, 0, false)
            (isSetupWaiting, isConnecting, isConnectWaiting, isPlanGone) = (false, false, false, false)
            (isHomeWaiting, isOrbFalling, fallen) = (false, false, 0)
            hasSetUpHome = false
            (stage, place, isHomeAway) = (.opening, .rooms, false)
            await start()
        }
    }

    private func open(_ id: Device.ID) {
        withAnimation(Motion.standard) {
            if device != id || isDeviceLeaving { opened.device += 1 }
            isDeviceLeaving = false
            device = id
        }
    }

    /// A scene, or a new one.
    private func open(_ id: RoomScene.ID?, in room: Room.ID) {
        withAnimation(Motion.standard) {
            if scene == nil || isSceneLeaving { opened.scene += 1 }
            isSceneLeaving = false
            scene = (room, id)
        }
    }

    private func expand(_ card: Page) {
        withAnimation(Motion.standard) {
            if page == nil || isPageLeaving { opened.page += 1 }
            isPageLeaving = false
            page = card
        }
    }

    private func closePage() {
        withAnimation(Motion.standard) { isPageLeaving = true } completion: {
            guard isPageLeaving else { return }
            page = nil
            isPageLeaving = false
        }
    }

    /// Goes looking for the one that's waiting to be paired, if there is one.
    private func add(_ sought: Sought, to place: Room.ID) {
        guard adding == nil else { return }
        adding = (sought, house.next(sought), place)
        withAnimation(.easeOut(duration: 0.35)) { isHomeAway = true }
    }

    private func closeScene() {
        withAnimation(Motion.standard) { isSceneLeaving = true } completion: {
            guard isSceneLeaving else { return }
            scene = nil
            isSceneLeaving = false
        }
    }

    /// It leaves the list once that's back, so you see it go.
    private func remove(_ id: Device.ID) {
        closeDevice()
        Task {
            try? await Task.sleep(for: .seconds(0.45))
            withAnimation(Motion.standard) {
                if device == id { (device, isDeviceLeaving) = (nil, false) }
                house.remove(id)
            }
        }
    }

    /// The rooms come back while the device's cards are still on their way out.
    private func closeDevice() {
        withAnimation(Motion.standard) { isDeviceLeaving = true } completion: {
            guard isDeviceLeaving else { return }
            device = nil
            isDeviceLeaving = false
        }
    }
}

/// Out of the way: out of focus, and gone.
struct Away: ViewModifier {
    var isAway: Bool
    func body(content: Content) -> some View {
        content
            .blur(radius: isAway ? 10 : 0)
            .opacity(isAway ? 0 : 1)
            .allowsHitTesting(!isAway)
    }
}

/// The orb on its way from the logo to its corner. It comes straight down out of
/// the logo, through the u, drifts over to the side and comes down into its
/// place. It draws out a little while it's fast, as it does when it's asked
/// something.
private struct FallingOrb: View, Animatable {
    var fallen: CGFloat
    var animatableData: CGFloat {
        get { fallen * Motion.fine }
        set { fallen = newValue / Motion.fine }
    }

    var body: some View {
        GeometryReader { geo in
            let logo = OrbRest.logo, corner = OrbRest.corner
            let from = logo.place(geo.size), to = corner.place(geo.size)
            let way = CGSize(width: to.x - from.x, height: to.y - from.y), left = 1 - fallen
            // Down at an even pace, so only the animation speeds it up or slows
            // it, and across in between.
            let x = way.width * fallen * fallen * (3 - 2 * fallen), y = way.height * fallen
            let heading = Angle(radians: -atan2(way.width * 6 * fallen * left, way.height))
            let speed = pow(4 * fallen * left, 2)
            let mix = { (a: CGFloat, b: CGFloat) in a + (b - a) * fallen }

            ZStack {
                // The light it throws on the logo stays behind.
                OrbAir(radius: logo.radius).opacity(max(1 - 2 * fallen, 0))
                PairingOrb(radius: mix(logo.radius, corner.radius), morph: 1, power: mix(logo.power, corner.power), blue: mix(logo.blue, corner.blue))
                    .rotationEffect(-heading)
                    .scaleEffect(x: 1 - 0.06 * speed, y: 1 + 0.1 * speed)
                    .rotationEffect(heading)
            }
            .position(x: from.x + x, y: from.y + y)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Leaving: out of focus and away.
private struct Gone: ViewModifier {
    var amount: CGFloat
    func body(content: Content) -> some View {
        content.opacity(1 - amount).blur(radius: 6 * amount)
    }
}

#Preview {
    RootView()
}
