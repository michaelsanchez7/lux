import SwiftUI

/// What's being connected, and the words for it.
struct Connection {
    var title: String
    var scene: LineScene
    var connecting: String
    /// A name to show for each device as it connects. Empty for just one.
    var steps: [String] = []
    /// Counts up to the number of steps.
    var result: (Double) -> String
    var button: String
    /// The orb has to go and find it first.
    var isHidden = false
    /// What it says while it does.
    var looking = ""
    /// What it says when there's nothing there. Nil if there is.
    var missing: String?

    /// Everything, the first time the app opens.
    static func home(_ house: House) -> Connection {
        let steps = house.places.flatMap { room in room.devices.map { _ in room.name } }
        return Connection(title: "Connect devices", scene: .room, connecting: "Connecting your home", steps: steps,
                          result: { "\(Int($0.rounded())) devices connected to Lux" }, button: "Continue")
    }

    /// A search that comes back with nothing.
    static func nothing(_ sought: Sought) -> Connection {
        Connection(title: "", scene: LineScene(size: [1, 1, 1], deviceCount: 1, items: []), connecting: "", result: { _ in "" }, button: "", isHidden: true,
                   looking: "Looking for \(sought.plural)", missing: "No new \(sought.plural) found")
    }

    static func device(_ device: Device) -> Connection {
        Connection(title: device.name, scene: .device(device), connecting: "Connecting",
                   result: { _ in "\(device.name) connected to Lux" }, button: "Done", isHidden: true,
                   looking: "Looking for \(Sought(device.kind).plural)")
    }
}

/// Connects the home the first time the app opens, or one device after that.
/// The orb comes from wherever it was, looks for the device if there's just one,
/// and becomes a button under a drawing in white lines. Swipe up and all of it runs into the orb, which glows and
/// shifts while everything connects.
struct ConnectView: View {
    var connection: Connection
    /// Where the orb comes from. It can also be the button already.
    var origin: OrbRest
    /// False while it waits behind the logo, with only the orb showing.
    var isShown = true
    /// Everything is connected.
    var onConnected: () -> Void = {}
    /// Closed before connecting, and on its way out. Nil if there's no way out.
    var onCancel: (() -> Void)?
    /// After that, the orb is back where it came from.
    var onCancelled: () -> Void = {}
    var onDone: () -> Void

    enum Step { case ready, connecting, done }

    @State private var step = Step.ready
    /// How far the orb has come, from its origin to where the button rests.
    @State private var fall: CGFloat = 0
    /// How far it has turned from a drop of light into a plain button.
    @State private var calm: CGFloat = 0
    @State private var hasLanded = false
    /// How far it is through its search, in stops, and the light it sends out.
    @State private var along: CGFloat = 0
    @State private var waves: [Wave] = []
    @State private var isSearching = false
    @State private var hasFound = false
    /// It has looked everywhere, and there's nothing.
    @State private var hasMissed = false
    /// Swells for a moment as each ring leaves it.
    @State private var beat: CGFloat = 0
    /// How far back to its origin, when it's called off.
    @State private var home: CGFloat = 0
    @State private var isLeaving = false
    /// The title and the drawing are up.
    @State private var isHere = false
    /// How far it's been swiped up, 0 to 1, for everything that changes with it.
    @State private var lift: CGFloat = 0
    /// The same for the button itself. On its way back it goes past where it
    /// rests and settles, and the light mustn't.
    @State private var height: CGFloat = 0
    /// How far it has risen to meet the finger.
    @State private var held: CGFloat = 0
    @GestureState private var isHeld = false
    /// Devices connected so far.
    @State private var connected = 0
    @State private var counted = 0.0
    /// The orb isn't there yet.
    @State private var isOrbOut = false
    /// Everything's connected, so it's down where the last button is, and how
    /// far it has turned back into a plain one.
    @State private var isDown = false
    @State private var rested: CGFloat = 0
    /// That button is there, over the orb and just like it, and has opened out.
    @State private var hasButton = false
    @State private var isWide = false
    /// How much of the check has been drawn, and the light behind it, which
    /// comes up once as it's finished.
    @State private var drawn: CGFloat = 0
    @State private var flash: CGFloat = 0
    @State private var head: CGFloat = 0
    /// How bright the edges stay once the pulse has gone by.
    @State private var edge: CGFloat = 0.6
    @State private var pulse: CGFloat = -0.3
    /// Continue has been pressed, and the light has gone out.
    @State private var isDark = false

    /// How far up the button comes while it's held.
    private static let rise: CGFloat = 11
    /// Past this, letting go connects.
    private static let enough: CGFloat = 0.72
    private var isArmed: Bool { lift >= Self.enough }

    init(connection: Connection, origin: OrbRest, isShown: Bool = true, onConnected: @escaping () -> Void = {}, onCancel: (() -> Void)? = nil,
         onCancelled: @escaping () -> Void = {}, onDone: @escaping () -> Void) {
        self.connection = connection
        self.origin = origin
        self.isShown = isShown
        self.onConnected = onConnected
        self.onCancel = onCancel
        self.onCancelled = onCancelled
        self.onDone = onDone
        _fall = State(initialValue: origin.isButton ? 1 : 0)
        _calm = State(initialValue: origin.isButton ? 1 : 0)
        _isOrbOut = State(initialValue: origin.isButton)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let middle = CGPoint(x: size.width / 2, y: size.height * 0.5)
            let rest = OrbRest.button.place(size)
            let pull = CGPoint(x: middle.x, y: rest.y + (middle.y - rest.y) * height - Self.rise * held * (1 - height))
            let stops = stops(in: size)
            // A little low, so the check and the words above it are centred together.
            let check = CGPoint(x: middle.x, y: middle.y + 24)
            // Where the orb is, and whatever goes with it.
            let orb = OrbPath(stops: stops, along: along, fall: fall,
                              button: isDown ? OrbPill.place(in: size) : pull,
                              home: home)

            ZStack {
                // Barely there until the pull brings it up.
                PairingLight(lift: lift, floor: step == .ready && hasLanded ? 0.14 + 0.86 * lift : 0,
                             head: head, tail: 0, edge: edge, corner: 62, pulse: pulse)

                if connection.isHidden {
                    Waves(waves: waves).opacity(isLeaving ? 0 : 1)
                }

                if step != .done {
                    Group {
                        let art = LineArt(scene: connection.scene, lift: lift, orb: pull, rest: rest, middle: CGPoint(x: middle.x, y: middle.y - 8), width: size.width * 0.82)
                        if connection.isHidden {
                            // Not there at all until the last ring brings it out.
                            art.modifier(Reveal(wave: hasFound ? waves.last : nil)).opacity(isLeaving ? 0 : 1)
                        } else {
                            // Too faint to see, but still drawn, while it waits.
                            art.opacity(isHere ? 1 : 0.004)
                                // Out of the floor plan it comes the rest of the way toward you.
                                .scaleEffect(origin.isButton && !isHere ? 0.8 : 1)
                                .blur(radius: origin.isButton && !isHere ? 10 : 0)
                        }
                    }
                    .transition(.blurReplace)
                }

                if isSearching {
                    RevealText(connection.looking, delay: 0.25)
                        .font(.heading)
                        .foregroundStyle(Color.textQuiet)
                        .position(x: middle.x, y: size.height * 0.2)
                        .transition(.blurReplace)
                }

                if hasMissed, let missing = connection.missing {
                    RevealText(missing)
                        .font(.heading)
                        .foregroundStyle(Color.text)
                        .position(x: middle.x, y: size.height * 0.2)
                        .transition(.blurReplace)
                }

                Text(connection.title)
                    .font(.title)
                    .foregroundStyle(Color.text)
                    .position(x: middle.x, y: size.height * 0.2)
                    .opacity(step == .ready && isHere ? 1 - lift * 1.6 : 0)
                    .blur(radius: 10 * lift)

                if step == .ready, hasLanded {
                    LiftHint()
                        .position(x: middle.x, y: rest.y - 78)
                        .opacity(1 - lift * 6)
                }

                if step == .ready, origin.hasAir {
                    // Comes with it from the logo, and is gone by the time it's a button.
                    OrbAir(radius: origin.radius)
                        .modifier(orb)
                        .opacity(1 - calm)
                }
                PairingOrb(radius: radius, morph: morph, power: power, breath: step == .connecting ? 1 : 0,
                           blue: origin.blue * (1 - calm))
                    .modifier(orb)
                    // Its light would show through the middle of the button's.
                    .opacity(isOrbOut || isWide ? 0 : 1)
                if step == .ready {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.black)
                        .modifier(orb)
                        .opacity(hasLanded ? 1 - lift * 2.4 : 0)
                }

                if step == .connecting { connecting.position(x: middle.x, y: middle.y + 112) }
                if step == .done {
                    done.position(check).transition(.identity)
                    OrbPill(title: connection.button, width: size.width - 2 * Space.margin, isThere: hasButton, isWide: isWide) {
                        guard !isDark else { return }
                        Task { await leave() }
                    }
                    .modifier(orb)
                    .transition(.identity)
                }
            }
            .contentShape(.rect)
            .gesture(swipe(from: rest, distance: rest.y - middle.y))
            .onChange(of: isHeld) {
                guard step == .ready, hasLanded, !isLeaving else { return }
                if isHeld {
                    withAnimation(Motion.quick) { held = 1 }
                } else if held > 0 || height > 0 {
                    // Taken away by the phone, without being let go.
                    drop(distance: rest.y - middle.y)
                }
            }
            .task(id: isShown) { if isShown { await arrive(in: size) } }
        }
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) {
            if onCancel != nil, step == .ready {
                HeaderButton(symbol: "chevron.left", label: "Back") { Task { await cancel() } }
                    .padding(.horizontal, Space.edge)
                    .padding(.top, Space.m)
                    .opacity((isHere || isSearching || hasFound || hasMissed) && !isLeaving ? 1 - lift * 3 : 0)
                    .transition(.opacity)
            }
        }
        .opacity(isDark ? 0 : 1)
        // The time and battery go out with everything else.
        .statusBarHidden(isDark)
        .sensoryFeedback(.impact(weight: .medium), trigger: isArmed)
        .sensoryFeedback(.impact(weight: .light), trigger: isDark)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: connected)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: waves.count)
        .sensoryFeedback(.impact(weight: .medium), trigger: hasFound)
        .sensoryFeedback(.success, trigger: drawn == 1)
    }

    /// Where the orb goes to look. It ends in the middle, where it finds it.
    private func stops(in size: CGSize) -> [CGPoint] {
        guard connection.isHidden else { return [origin.place(size)] }
        return [origin.place(size),
                CGPoint(x: size.width * 0.23, y: size.height * 0.64),
                CGPoint(x: size.width * 0.76, y: size.height * 0.35),
                CGPoint(x: size.width * 0.5, y: size.height * 0.49)]
    }

    // MARK: The orb

    private var radius: CGFloat {
        switch step {
        case .ready: origin.radius + (28 - origin.radius) * calm + 4 * lift + 3 * beat + 2 * held * (1 - lift)
        case .connecting, .done: isDown ? OrbRest.button.radius : 38
        }
    }
    private var morph: CGFloat {
        switch step {
        case .ready: max(1 - calm, lift * 0.8)
        case .connecting, .done: 1 - rested
        }
    }
    private var power: CGFloat {
        switch step {
        case .ready: origin.power + (0.5 - origin.power) * calm + 0.7 * lift + 0.6 * beat + 0.2 * held * (1 - lift)
        case .connecting, .done: 1.3 + (OrbRest.button.power - 1.3) * rested
        }
    }

    // MARK: Words

    private var connecting: some View {
        VStack(spacing: Space.xs) {
            RevealText(connection.connecting).font(.item).foregroundStyle(Color.text)
            if !connection.steps.isEmpty {
                Text(connected < connection.steps.count ? connection.steps[connected] : "Almost there")
                    .font(.note)
                    .foregroundStyle(Color.textQuiet)
                    .contentTransition(.numericText())
            }
        }
        .transition(.blurReplace)
    }

    /// The check, which draws itself where the orb was, and the words above it.
    private var done: some View {
        CheckShape()
            .trim(from: 0, to: drawn)
            .stroke(Color.text, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            .frame(width: CheckShape.size.width, height: CheckShape.size.height)
            .glowing(thin: true)
            .opacity(drawn > 0 ? 1 : 0)
            .background {
                Circle()
                    // It thins out slowly, so there's no edge to it.
                    .fill(RadialGradient(stops: [.init(color: .glow.opacity(0.5), location: 0), .init(color: .glow.opacity(0.26), location: 0.22),
                                                 .init(color: .glow.opacity(0.1), location: 0.45), .init(color: .glow.opacity(0.025), location: 0.72),
                                                 .init(color: .glow.opacity(0), location: 1)], center: .center, startRadius: 0, endRadius: 120))
                    .frame(width: 240, height: 240)
                    .scaleEffect(0.6 + 0.4 * flash)
                    .opacity(flash)
            }
            .overlay(alignment: .top) {
                result
                    .fixedSize()
                    .arrives(delay: 0.2)
                    // From the line the letters stand on.
                    .alignmentGuide(.top) { $0[.lastTextBaseline] + Space.xl }
            }
    }

    private var result: some View {
        // The full line holds its place, so the words stay still while it counts.
        Text(connection.result(Double(connection.steps.count)))
            .hidden()
            .overlay(alignment: .trailing) {
                CountUp(value: counted, text: connection.result).fixedSize()
            }
            .font(.heading)
            .foregroundStyle(Color.text)
            .glowing(thin: true)
    }

    // MARK: What happens

    /// Out of the logo, down through the opening in the u, to the bottom. Or
    /// from beside the bar, by way of the device it goes to find.
    private func arrive(in size: CGSize) async {
        if origin.isButton {
            guard !isHere else { return }
            // It's there already, so it's only the drawing that has to come.
            withAnimation(.easeOut(duration: 0.8)) { isHere = true }
            // The one before is still on its way there.
            withAnimation(.linear(duration: 0.1).delay(0.15)) { isOrbOut = false }
            withAnimation(.easeOut(duration: 0.6).delay(0.3)) { hasLanded = true }
            return
        }
        guard step == .ready, fall == 0, along == 0 else { return }
        if connection.isHidden {
            guard await search(in: size) else { return }
        }
        // Slow to leave, then gently to rest.
        let time = origin.hasAir ? 1.15 : 0.8
        withAnimation(.timingCurve(origin.hasAir ? 0.5 : 0.35, 0, 0.2, 1, duration: time)) { fall = 1 }
        // It keeps its size until it's clear of the letters.
        withAnimation(.easeInOut(duration: time * 0.56).delay(time * 0.35)) { calm = 1 }
        // The drawing comes up as it passes.
        withAnimation(.easeInOut(duration: time * 0.95).delay(time * 0.3)) { isHere = true }
        try? await Task.sleep(for: .seconds(time * 0.74))
        guard !isLeaving else { return }
        // The light under it comes up as it settles.
        withAnimation(.easeOut(duration: 0.6)) { hasLanded = true }
    }

    /// Goes round the dark, sending out a ring of light at each stop. The last
    /// one leaves as the orb starts down, and brings the device out of the dark
    /// as it spreads. False if it's called off.
    private func search(in size: CGSize) async -> Bool {
        let stops = stops(in: size)
        withAnimation(Motion.standard) { isSearching = true }

        for stop in 1..<stops.count {
            withAnimation(.timingCurve(0.42, 0, 0.25, 1, duration: 1.0)) { along = CGFloat(stop) }
            guard await wait(0.85) else { return false }
            guard stop < stops.count - 1 else { break }
            send(from: stops[stop], reach: 260, for: 1.6)
            guard await wait(0.4) else { return false }
        }

        guard await wait(0.1) else { return false }
        send(from: stops[stops.count - 1], reach: 400, for: 1.7)
        if connection.missing != nil {
            // Nothing in the last ring either. It says so, and goes home.
            guard await wait(0.5) else { return false }
            withAnimation(.easeOut(duration: 0.3)) { isSearching = false; hasMissed = true }
            if await wait(2.2) { await cancel() }
            return false
        }
        hasFound = true
        withAnimation(.easeOut(duration: 0.3)) { isSearching = false }
        return true
    }

    /// A ring of light, and the orb swelling as it lets go of it.
    private func send(from point: CGPoint, reach: CGFloat, for seconds: Double) {
        waves.append(Wave(from: point, reach: reach, seconds: seconds))
        withAnimation(.easeOut(duration: 0.16)) { beat = 1 }
        withAnimation(.easeInOut(duration: 0.7).delay(0.16)) { beat = 0 }
    }

    /// True if there's still a reason to go on afterwards.
    private func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !isLeaving && !Task.isCancelled
    }

    /// Back where it came from.
    private func cancel() async {
        guard step == .ready, !isLeaving else { return }
        // It has less far to go from the bottom than from the middle of its search.
        let far: CGFloat = fall > 0 ? 160 : 450
        withAnimation(.easeOut(duration: 0.2)) { isLeaving = true; isHere = false; isSearching = false; hasMissed = false; hasLanded = false }
        // A little past its corner, and it settles.
        withAnimation(Motion.settle(from: far)) { home = 1 }
        withAnimation(Motion.standard) { calm = 0; lift = 0; height = 0; held = 0; beat = 0 }
        onCancel?()
        try? await Task.sleep(for: .seconds(0.85))
        onCancelled()
    }

    /// Up from anywhere on the screen. On the button, it answers as soon as it's touched.
    private func swipe(from rest: CGPoint, distance: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isHeld) { drag, isHeld, _ in
                isHeld = hypot(drag.startLocation.x - rest.x, drag.startLocation.y - rest.y) < 56
            }
            .onChanged { drag in
                guard step == .ready, hasLanded, height > 0 || -drag.translation.height > 4 else { return }
                withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.9)) {
                    lift = min(max(-drag.translation.height / distance, 0), 1)
                    height = lift
                }
                // Pulled all the way up, it catches without letting go.
                if lift >= 1 { connect() }
            }
            .onEnded { drag in
                guard step == .ready, hasLanded else { return }
                let going = -drag.predictedEndTranslation.height / distance
                if lift >= Self.enough || (lift > 0.35 && going > 1.1) {
                    connect()
                } else {
                    drop(distance: distance)
                }
            }
    }

    /// Let go too soon, it goes back down.
    private func drop(distance: CGFloat) {
        let far = distance * height + Self.rise * held * (1 - height)
        guard far > 0 else { return }
        withAnimation(Motion.settle(from: far)) { height = 0; held = 0 }
        withAnimation(Motion.standard) { lift = 0 }
    }

    /// It has to be connecting before the touch is over, or the end of the touch
    /// drops the button back down first.
    private func connect() {
        guard step == .ready else { return }
        // It carries on up from the finger, at the speed it was going.
        withAnimation(.spring(duration: 0.5, bounce: 0)) { height = 1 }
        // Whatever's left of the room goes in, and the orb takes its shape.
        withAnimation(.easeOut(duration: 0.5)) { lift = 1 }
        withAnimation(.spring(duration: 0.9, bounce: 0).delay(0.15)) { step = .connecting }
        // The light from the bottom runs on into the edges.
        withAnimation(.easeInOut(duration: 0.95).delay(0.05)) { head = 1.2 }
        // One pulse goes up with it, meets at the top and dies away.
        withAnimation(.timingCurve(0.4, 0, 0.3, 1, duration: 1.9).delay(0.05)) { pulse = 2.1 }
        Task { await finish() }
    }

    private func finish() async {
        try? await Task.sleep(for: .seconds(1.2))

        // One device has nothing to count, so it just takes a moment.
        if connection.steps.isEmpty { try? await Task.sleep(for: .seconds(1)) }
        // A big home takes no longer than a small one.
        let pace = min(1, 19 / Double(max(connection.steps.count, 1)))
        for number in 0..<connection.steps.count {
            withAnimation(Motion.quick) { connected = number + 1 }
            try? await Task.sleep(for: .milliseconds((number % 4 == 3 ? 260 : 150) * pace))
        }
        try? await Task.sleep(for: .seconds(0.4))

        withAnimation(Motion.standard) { step = .done }
        withAnimation(.easeOut(duration: 1.0)) { counted = Double(connection.steps.count) }
        withAnimation(.easeInOut(duration: 1.1)) { edge = 0 }
        // Down it goes, the way it does once it has found the floor plan, and
        // opens out into the button.
        withAnimation(.timingCurve(0.35, 0, 0.2, 1, duration: 0.85)) { isDown = true }
        withAnimation(.easeInOut(duration: 0.5).delay(0.3)) { rested = 1 }
        onConnected()

        // The check follows once the orb is out of its way.
        try? await Task.sleep(for: .seconds(0.35))
        withAnimation(.easeInOut(duration: 0.55)) { drawn = 1 }
        withAnimation(.easeOut(duration: 0.4).delay(0.3)) { flash = 1 }
        try? await Task.sleep(for: .seconds(0.5))
        hasButton = true
        withAnimation(Motion.standard) { isWide = true }
        withAnimation(.easeInOut(duration: 0.9)) { flash = 0 }
    }

    private func leave() async {
        // Quick at first, with a short tail, like a lamp switched off.
        withAnimation(.easeOut(duration: 0.35)) { isDark = true }
        // A beat of darkness before the home comes up.
        try? await Task.sleep(for: .seconds(0.5))
        onDone()
    }
}

/// A check mark that fills its frame, line thickness included.
nonisolated private struct CheckShape: Shape {
    static let size = CGSize(width: 44, height: 32)

    func path(in rect: CGRect) -> Path {
        let inside = rect.insetBy(dx: 2.5, dy: 2.5)
        return Path { path in
            path.move(to: CGPoint(x: inside.minX, y: inside.minY + inside.height * 0.56))
            path.addLine(to: CGPoint(x: inside.minX + inside.width * 0.33, y: inside.maxY))
            path.addLine(to: CGPoint(x: inside.maxX, y: inside.minY))
        }
    }
}
