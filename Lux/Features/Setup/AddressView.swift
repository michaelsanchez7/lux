import SwiftUI

/// Who you are and where the home is, and from that its floor plan. The orb
/// comes out of the logo and asks, looks for the plan in rings of light, as it
/// does for a device, and drops to the bottom to become the button that goes on.
struct AddressView: View {
    /// Where the orb comes from.
    var origin: OrbRest
    /// False while it waits behind the logo, with only the orb showing.
    var isShown = true
    /// It asks for your name first.
    var asksName = false
    var button = "Continue"
    /// Called off, and on its way out. Nil if there's no way out.
    var onCancel: (() -> Void)?
    /// After that, the orb is back where it came from.
    var onCancelled: () -> Void = {}
    /// The plan is there and nothing on the screen is moving.
    var onFound: (String) -> Void
    /// On from here. Setting up goes into the plan, and the next screen comes up
    /// as it does. Anywhere else, it all goes dark.
    var onDone: () -> Void

    enum Step { case naming, typing, finding, found }
    /// Where the orb is.
    enum Spot { case origin, asking, looking, button, rest }

    @State private var step: Step
    @State private var spot = Spot.origin
    @State private var address: String
    @State private var name = ""
    /// What Lux calls you.
    @AppStorage("ownerName") private var ownerName = ""
    @FocusState private var isTyping: Bool
    /// The words and the field are up.
    @State private var isHere = false
    @State private var isLeaving = false
    @State private var waves: [Wave] = []
    /// The last ring is out, and brings the plan with it.
    @State private var hasFound = false
    /// Swells for a moment as each ring leaves it.
    @State private var beat: CGFloat = 0
    /// How far it has turned from a drop of light into a plain button.
    @State private var calm: CGFloat = 0
    /// The button is there, over the orb and just like it, and has opened out from it.
    @State private var hasButton = false
    @State private var isWide = false
    /// How far into the plan, on the way to the next screen.
    @State private var zoom: CGFloat = 0
    @State private var isDark = false
    /// Counts the searches, so one that's called off doesn't go on.
    @State private var search = 0
    @State private var size = CGSize.zero
    /// What it takes to keep the field off the edge of the screen.
    @State private var lift: CGFloat = 0

    /// The made-up home's.
    private static let sample = "24 Alder Lane"

    init(origin: OrbRest, address: String = "", asksName: Bool = false, isShown: Bool = true, button: String = "Continue", onCancel: (() -> Void)? = nil,
         onCancelled: @escaping () -> Void = {}, onFound: @escaping (String) -> Void, onDone: @escaping () -> Void) {
        self.origin = origin
        self.isShown = isShown
        self.asksName = asksName
        self.button = button
        self.onCancel = onCancel
        self.onCancelled = onCancelled
        self.onFound = onFound
        self.onDone = onDone
        _address = State(initialValue: address)
        _step = State(initialValue: asksName ? .naming : .typing)
    }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                let size = geo.size, middle = CGPoint(x: size.width / 2, y: size.height * 0.5)

                ZStack {
                    Waves(waves: waves).opacity(isLeaving ? 0 : 1)

                    plan(in: size, middle: CGPoint(x: middle.x, y: middle.y - 8))

                    words(in: size)

                    let orb = place(of: spot, in: size)
                    if origin.hasAir {
                        // Comes with it from the logo.
                        OrbAir(radius: origin.radius).position(orb).opacity(spot == .origin ? 1 : 0)
                    }
                    PairingOrb(radius: radius, morph: 1 - calm, power: power, breath: step == .finding && calm == 0 ? 0.6 : 0, blue: origin.blue * (1 - calm))
                        .position(orb)
                        // Its light would show through the middle of the button's.
                        .opacity(isWide ? 0 : 1)
                    OrbPill(title: button, width: size.width - 2 * Space.margin, isThere: hasButton, isWide: isWide) { goAhead() }.position(orb)
                }
                .onChange(of: size, initial: true) { self.size = size }
            }
            // It stays where it is when the keyboard comes up.
            .ignoresSafeArea()

            ask
        }
        .overlay(alignment: .topLeading) {
            // The first time there's nothing to go back to until the plan's there.
            // It's drawn anyway, since glass is slow the first time.
            let canGoBack = step == .found || (step == .typing && asksName) || (onCancel != nil && isHere)
            HeaderButton(symbol: "chevron.left", label: "Back") { goBack() }
                .padding(.horizontal, Space.edge)
                .padding(.top, Space.m)
                .opacity(canGoBack && !isLeaving && zoom == 0 ? 1 : 0)
                .allowsHitTesting(canGoBack)
        }
        .liftsField($lift)
        .opacity(isDark ? 0 : 1)
        .statusBarHidden(isDark)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: waves.count)
        .sensoryFeedback(.impact(weight: .medium), trigger: hasFound) { $1 }
        .task(id: isShown) { if isShown { await arrive() } }
    }

    // MARK: The orb

    private func place(of spot: Spot, in size: CGSize) -> CGPoint {
        switch spot {
        case .origin: origin.place(size)
        case .asking: CGPoint(x: size.width / 2, y: size.height * 0.33)
        case .looking: CGPoint(x: size.width / 2, y: size.height * 0.5 - 8)
        case .button: OrbPill.place(in: size)
        case .rest: OrbRest.button.place(size)
        }
    }

    private var radius: CGFloat {
        switch spot {
        case .origin: origin.radius
        case .asking: 36 + 4 * beat
        case .looking: 34 + 5 * beat
        case .button, .rest: OrbRest.button.radius
        }
    }

    private var power: CGFloat {
        let light: CGFloat = spot == .origin ? origin.power : 1.1 + 0.5 * beat
        return light + (OrbRest.button.power - light) * calm
    }

    // MARK: What's on it

    private func plan(in size: CGSize, middle: CGPoint) -> some View {
        let scale = 1 + 1.9 * zoom, width = size.width * 0.9
        // Toward the living room, which is what comes next.
        let into = FloorPlan.place(of: FloorPlan.living, width: width, middle: middle)
        return FloorPlan(width: width, middle: middle)
            .modifier(Reveal(wave: hasFound ? waves.last : nil))
            .scaleEffect(scale, anchor: UnitPoint(x: into.x / size.width, y: into.y / size.height))
            .offset(x: (middle.x - into.x) * zoom, y: (middle.y - into.y) * zoom)
            .blur(radius: 16 * zoom)
            .opacity(hasFound && !isLeaving ? 1 - zoom : 0)
    }

    private func words(in size: CGSize) -> some View {
        Group {
            question("What’s your name?", isAsked: step == .naming && isHere)
            question("Where’s home?", isAsked: step == .typing && isHere)

            if step == .finding {
                RevealText("Finding your floor plan", delay: 0.2)
                    .font(.heading)
                    .foregroundStyle(Color.textQuiet)
                    .transition(.makeWay)
            }
            if step == .found {
                Text(address.streetLine).font(.title).foregroundStyle(Color.text).minimumScaleFactor(0.6)
                // Hangs under it, so the name is on the same line as the questions.
                .overlay(alignment: .bottom) {
                    Text("\(FloorPlan.rooms.count) rooms").font(.note).foregroundStyle(Color.textQuiet)
                        .fixedSize()
                        .alignmentGuide(.bottom) { $0[.top] - Space.xs }
                }
                .lineLimit(1)
                .padding(.horizontal, 64)
                .arrives(delay: 0.12)
                .opacity(1 - zoom)
                .transition(.makeWay)
            }
        }
        .position(x: size.width / 2, y: size.height * 0.2)
    }

    private func question(_ text: String, isAsked: Bool) -> some View {
        Text(text)
            .font(.title)
            .foregroundStyle(Color.text)
            .opacity(isAsked ? 1 : 0)
            .blur(radius: isAsked ? 0 : 10)
    }

    /// One field for both, so the keyboard stays up from one to the next.
    private var ask: some View {
        VStack(spacing: Space.m) {
            Spacer()
            Button { locate() } label: {
                Label("Use my location", systemImage: "location.fill")
                    .font(.note)
                    .foregroundStyle(Color.text)
                    .padding(.horizontal, 20)
                    .frame(height: 44)
                    .background(Color.cardRaised, in: .capsule)
            }
            .buttonStyle(PressableStyle())
            .arrives(isAsking && step == .typing, order: 1)
            .allowsHitTesting(step == .typing)
            GlassField(prompt: step == .naming ? "Your name" : "Your address", words: step == .naming ? $name : $address, isTyping: $isTyping,
                       canSend: canSend, label: step == .naming ? "Next" : "Find it") { if step == .naming { meet() } else { find() } }
                .textContentType(step == .naming ? .name : .fullStreetAddress)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .padding(.horizontal, isTyping ? Space.edge : Space.margin)
                // Glass can't be blurred, so this only fades.
                .opacity(isAsking ? 1 : 0)
                .padding(.bottom, isTyping ? Space.s : lift)
        }
        .allowsHitTesting(isAsking)
    }

    private var isAsking: Bool { (step == .naming || step == .typing) && isHere }
    private var canSend: Bool {
        switch step {
        case .naming: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .typing: address.trimmingCharacters(in: .whitespacesAndNewlines).count > 2
        case .finding, .found: false
        }
    }

    // MARK: What happens

    private func arrive() async {
        guard spot == .origin, !isLeaving else { return }
        // Slow to leave the logo, then gently to rest.
        withAnimation(.timingCurve(0.45, 0, 0.2, 1, duration: 1.05)) { spot = .asking }
        withAnimation(.easeInOut(duration: 0.8).delay(0.35)) { isHere = true }
        // The keyboard is slow to come the first time, so nothing's moving then.
        try? await Task.sleep(for: .seconds(1.25))
        guard isAsking, !isLeaving else { return }
        isTyping = true
    }

    /// The orb brightens once, and asks the next thing.
    private func meet() {
        guard canSend else { return }
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        ownerName = name
        withAnimation(Motion.standard) { step = .typing }
        withAnimation(.easeOut(duration: 0.18)) { beat = 1 }
        withAnimation(.easeInOut(duration: 0.8).delay(0.18)) { beat = 0 }
        // Sending puts the keyboard away.
        isTyping = true
    }

    /// Fills in where you are.
    private func locate() {
        guard step == .typing else { return }
        withAnimation(Motion.quick) { address = Self.sample }
        Task {
            try? await Task.sleep(for: .seconds(0.45))
            find()
        }
    }

    private func find() {
        guard canSend else { return }
        address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        isTyping = false
        withAnimation(Motion.standard) { step = .finding }
        withAnimation(Motion.reveal) { spot = .looking }
        search += 1
        let search = search
        Task { await look(search) }
    }

    /// Two rings go out and come back with nothing. The last one leaves the plan
    /// behind it, as the orb drops down to the bottom.
    private func look(_ search: Int) async {
        guard await wait(1.0, search) else { return }
        send(reach: 250, for: 1.6)
        guard await wait(1.15, search) else { return }
        send(reach: 330, for: 1.6)
        guard await wait(1.15, search) else { return }
        send(reach: 460, for: 1.9)
        hasFound = true
        guard await wait(0.25, search) else { return }
        withAnimation(.timingCurve(0.35, 0, 0.2, 1, duration: 0.85)) { spot = .button }
        withAnimation(.easeInOut(duration: 0.5).delay(0.3)) { calm = 1 }
        guard await wait(0.6, search) else { return }
        withAnimation(Motion.standard) { step = .found }
        guard await wait(0.25, search) else { return }
        hasButton = true
        withAnimation(Motion.standard) { isWide = true }
        guard await wait(0.9, search) else { return }
        onFound(address)
    }

    /// A ring of light, and the orb swelling as it lets go of it.
    private func send(reach: CGFloat, for seconds: Double) {
        waves.append(Wave(from: place(of: .looking, in: size), reach: reach, seconds: seconds))
        withAnimation(.easeOut(duration: 0.16)) { beat = 1 }
        withAnimation(.easeInOut(duration: 0.7).delay(0.16)) { beat = 0 }
    }

    /// True if there's still a reason to go on afterwards.
    private func wait(_ seconds: Double, _ search: Int) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !isLeaving && search == self.search && !Task.isCancelled
    }

    /// To the address, from there to your name, or back where it came from.
    private func goBack() {
        guard !isLeaving, zoom == 0 else { return }
        search += 1
        if step == .typing, asksName {
            withAnimation(Motion.standard) { step = .naming }
            return isTyping = true
        }
        guard step == .typing else {
            hasButton = false
            withAnimation(Motion.standard) { (step, isWide, calm, hasFound) = (.typing, false, 0, false) }
            withAnimation(Motion.reveal) { spot = .asking }
            return isTyping = true
        }
        isTyping = false
        withAnimation(.easeOut(duration: 0.2)) { isLeaving = true; isHere = false }
        // A little past its corner, and it settles.
        withAnimation(Motion.settle(from: 500)) { spot = .origin }
        onCancel?()
        Task {
            try? await Task.sleep(for: .seconds(0.85))
            onCancelled()
        }
    }

    private func goAhead() {
        guard isWide, zoom == 0, !isDark else { return }
        Task {
            if origin.hasAir {
                // The button closes up again, and is the one that connects. The
                // plan comes closer until you're in the living room.
                withAnimation(.spring(duration: 0.45, bounce: 0)) { isWide = false; spot = .rest }
                withAnimation(.easeIn(duration: 0.42)) { zoom = 1 }
                try? await Task.sleep(for: .seconds(0.3))
            } else {
                withAnimation(.easeOut(duration: 0.35)) { isDark = true }
                try? await Task.sleep(for: .seconds(0.5))
            }
            onDone()
        }
    }
}
