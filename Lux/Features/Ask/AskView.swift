import SwiftUI

/// Ask Lux about the home, out loud or in writing. The orb comes up from beside
/// the bar and says hello. While you talk it's in the middle and moves with your
/// voice, it pulses there while it works out the answer, and then it rises to
/// the top to make room for it.
struct AskView: View {
    /// How far the orb had risen under the finger. It goes on from there.
    @State var press: CGFloat = 0
    /// A device is open in front.
    var isCovered = false
    var onOpen: (Device.ID) -> Void
    /// It's on its way out, so the home can come back.
    var onClose: () -> Void
    /// The orb is back beside the bar.
    var onClosed: () -> Void

    enum Phase { case hello, listening, thinking, answered, blocked, failed }

    private struct Turn: Identifiable {
        let id = UUID()
        var question: String
        var answer: Answer?
    }

    @Environment(House.self) private var house
    @AppStorage("ownerName") private var name = ""
    @State private var phase = Phase.hello
    @State private var turns: [Turn] = []
    @State private var words = ""
    @State private var ear = Ear()
    /// What was asked, under the orb. It goes up with it, and then it's part of
    /// the conversation.
    @State private var asked = ""
    @State private var isAskedUp = false
    @State private var isSettled = true
    /// How far the orb has come up, 0 to 1.
    @State private var rise: CGFloat = 0
    @State private var isHere = false
    @State private var isLeaving = false
    /// From the top of the screen to under the clock.
    @State private var top: CGFloat = 0
    /// What it takes to keep the field off the edge of the screen.
    @State private var lift: CGFloat = 0
    @FocusState private var isTyping: Bool

    /// From under the clock to the question, when the orb is over it.
    private static let head: CGFloat = 86
    /// Between the sides and the words in the middle.
    private static let side: CGFloat = 36
    /// How much smaller the question gets up there.
    private static let small: CGFloat = 0.8

    private var isBusy: Bool { phase == .listening || phase == .thinking }

    var body: some View {
        ZStack {
            conversation
                .opacity(phase == .answered && !isLeaving ? 1 : 0)
                .blur(radius: phase == .answered && !isLeaving ? 0 : 8)
                .allowsHitTesting(phase == .answered)

            if phase == .hello, turns.isEmpty {
                Ideas(ideas: house.ideas, isShown: isHere && !isTyping) { ask($0) }
                    .padding(.bottom, Space.m)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    // They fade where they are, and don't ride up on the keyboard.
                    .ignoresSafeArea(.keyboard)
                    .animation(Motion.standard, value: isTyping)
                    .allowsHitTesting(!isTyping)
                    .transition(.makeWay)
            }

            GeometryReader { geo in stage(in: geo.size) }
                // The keyboard doesn't squeeze it. The orb makes room by itself.
                .ignoresSafeArea()
                .animation(Motion.reveal, value: isTyping)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { top = $0 }
        .overlay(alignment: .topLeading) {
            HeaderButton(symbol: "chevron.left", label: "Back", action: goBack)
                .padding(.horizontal, Space.edge)
                .padding(.top, Space.m)
                .opacity(isHere ? 1 : 0)
        }
        .safeAreaInset(edge: .bottom) { controls }
        .liftsField($lift)
        .blur(radius: isCovered ? 14 : 0)
        .opacity(isCovered ? 0.25 : 1)
        .allowsHitTesting(!isCovered)
        .sensoryFeedback(.impact(weight: .light), trigger: phase)
        .task {
            // The orb gets there first, and then everything else comes in.
            withAnimation(Motion.travel) { rise = 1 }
            try? await Task.sleep(for: .seconds(Motion.travelTime))
            guard !isLeaving else { return }
            withAnimation(.easeOut(duration: 0.45)) { isHere = true }
        }
        .onDisappear { ear.cancel() }
    }

    // MARK: The orb, and what's with it

    /// Where the orb is and how big, in the middle of the screen or over it.
    private func orb(in size: CGSize) -> (y: CGFloat, radius: CGFloat) {
        switch phase {
        case .hello, .blocked, .failed: isTyping ? (size.height * 0.21, 36) : (size.height * 0.31, 46)
        case .listening: (size.height * 0.42, 66)
        case .thinking: (size.height * 0.42, 46)
        case .answered: (top + 38, 17)
        }
    }

    private func stage(in size: CGSize) -> some View {
        let orb = orb(in: size), corner = BottomBar.orb(in: size)
        let from = CGPoint(x: corner.x, y: corner.y - OrbPress.rise * press), middle = size.width / 2
        let small = OrbRest.corner.radius + OrbPress.growth * press, faint = OrbRest.corner.power + OrbPress.light * press
        let under = size.height * 0.42 + 116

        return ZStack {
            greeting
                .frame(width: size.width - 2 * Self.side)
                .frame(height: 100, alignment: .top)
                .position(x: middle, y: orb.y + orb.radius + 32 + 50)

            let isListening = phase == .listening && !isLeaving
            Text("Listening")
                .font(.heading)
                .foregroundStyle(Color.textQuiet)
                .opacity(isListening && ear.words.isEmpty ? 1 : 0)
                .blur(radius: isListening && ear.words.isEmpty ? 0 : 8)
                .frame(height: 200, alignment: .top)
                .position(x: middle, y: under + 100)
                .allowsHitTesting(false)
            // What's heard. It blurs into what was asked, in the same place.
            spoken(ear.words, isWhole: false, width: size.width)
                .position(x: middle, y: under + 100)
                .opacity(isListening ? 1 : 0)
                .blur(radius: isListening ? 0 : 6)
                .animation(isListening ? nil : .easeOut(duration: 0.3), value: isListening)
            spoken(asked, isWhole: true, width: size.width)
                .scaleEffect(isAskedUp ? Self.small : 1, anchor: .top)
                .position(x: middle, y: (isAskedUp ? top + Self.head : under) + 100)
                .opacity(isSettled || isLeaving ? 0 : 1)
                .blur(radius: isSettled && !isAskedUp ? 6 : 0)

            FloatingOrb(rise: rise, height: orb.y, radius: orb.radius, breath: phase == .thinking ? 1.3 : phase == .listening ? 0.7 : 0,
                        from: from, middle: middle, small: small, faint: faint, sway: ear.sway)

            if phase == .listening {
                // Tap it when you're done, and don't want to wait.
                Button { ear.finish() } label: { Color.clear.contentShape(.circle) }
                    .frame(width: 190, height: 190)
                    .position(x: middle, y: orb.y)
                    .accessibilityLabel("Done")
            }
        }
    }

    private func spoken(_ text: String, isWhole: Bool, width: CGFloat) -> some View {
        SpokenWords(text: text, isWhole: isWhole)
            .font(.heading)
            .foregroundStyle(isAskedUp ? Color.textQuiet : Color.text)
            .padding(.horizontal, Self.side)
            .frame(width: width, height: 200, alignment: .top)
            .allowsHitTesting(false)
    }

    /// Hello, or when the microphone isn't allowed, what to do about that.
    @ViewBuilder private var greeting: some View {
        let isHello = phase == .hello && turns.isEmpty && isHere
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                let words = Self.greeting(at: house.minute), name = name.split(separator: " ").first.map(String.init)
                Text(name == nil ? words : "\(words),").arrives(isHello)
                if let name { Text(name).arrives(isHello, order: 1) }
            }
            .font(.title)
            .foregroundStyle(Color.text)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .allowsHitTesting(false)

            if phase == .blocked || phase == .failed {
                VStack(spacing: Space.m) {
                    Text("Lux can’t hear you").font(.title).foregroundStyle(Color.text).lineLimit(1).minimumScaleFactor(0.6)
                    Button {
                        if phase == .failed { return listen() }
                        if let settings = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(settings) }
                    } label: { Pill(phase == .failed ? "Try again" : "Allow the microphone", symbol: "mic.fill") }
                        .buttonStyle(PressableStyle())
                }
                .transition(.arrive)
            }
        }
    }

    /// Each sentence on its own line, a long one broken where you'd pause, and
    /// "9:00 PM" never split over two.
    private static func lines(_ text: String) -> String {
        text.replacing(". ", with: ".\n").replacing(", so ", with: ",\nso ").replacing(", in the ", with: ",\nin the ").replacing(#/(\d) (W|kW|AM|PM)\b/#) { "\($0.1)\u{a0}\($0.2)" }
    }

    private static func greeting(at minute: Int) -> String {
        switch minute / 60 {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<24: "Good evening"
        default: "Hello"
        }
    }

    // MARK: What's said

    private var conversation: some View {
        GeometryReader { geo in
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: Space.xl) {
                        ForEach(turns) { turn in
                            // The latest has the screen to itself. The others are above it.
                            row(turn, width: geo.size.width - 2 * Space.edge)
                                .frame(minHeight: turn.id == turns.last?.id ? geo.size.height - Self.head : nil, alignment: .top)
                                .id(turn.id)
                        }
                    }
                    .padding(.horizontal, Space.edge)
                }
                .contentMargins(.top, Self.head, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .scrollDisabled(!isSettled)
                .onChange(of: turns.count) { reader.scrollTo(turns.last?.id, anchor: .top) }
                // It's gone before it gets to the orb.
                .mask {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: 58)
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 26)
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Space.m)
                    }
                }
            }
        }
    }

    private func row(_ turn: Turn, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            Shrunk(scale: Self.small) {
                SpokenWords(text: turn.question)
                    .font(.heading)
                    .foregroundStyle(Color.textQuiet)
                    .padding(.horizontal, Self.side - Space.edge)
                    .frame(maxWidth: .infinity)
                    .scaleEffect(Self.small, anchor: .top)
            }
            .opacity(turn.id == turns.last?.id && !isSettled ? 0 : 1)

            if let answer = turn.answer {
                AnswerWords(text: Self.lines(answer.now?(house) ?? answer.text))
                    .padding(.horizontal, Self.side - Space.edge - Space.s)
                    .padding(.top, 20)
                if let card = answer.card {
                    AnswerCard(card: card, width: width, onOpen: onOpen, onAsk: { ask($0) })
                        .environment(\.say) { now in
                            guard let index = turns.firstIndex(where: { $0.id == turn.id }) else { return }
                            turns[index].answer = now
                        }
                        .padding(.top, Space.l)
                        .padding(.bottom, Space.l)
                }
            }
        }
    }

    // MARK: Asking

    /// Somewhere to type, and the microphone next to it.
    private var controls: some View {
        HStack(spacing: Space.s) {
            GlassField(prompt: "Ask about your home", words: $words, isTyping: $isTyping, canSend: canSend) { ask(words) }
            Button { listen() } label: {
                Image(systemName: "mic.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.text)
                    .frame(width: 60, height: 60)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Talk to Lux")
        }
        .padding(.horizontal, Space.edge)
        .padding(.bottom, isTyping ? Space.s : lift)
        .opacity(isHere && !isBusy ? 1 : 0)
        .offset(y: isBusy ? 24 : 0)
        // Back again once the orb is where it's going.
        .animation(isBusy ? Motion.standard : .easeOut(duration: 0.45).delay(phase == .answered ? Motion.travelTime - 0.15 : 0.2), value: isBusy)
        .allowsHitTesting(!isBusy)
    }

    private var canSend: Bool { !isBusy && !words.trimmingCharacters(in: .whitespaces).isEmpty }

    /// The orb comes to the middle and hears you out.
    private func listen() {
        guard !isBusy, !isLeaving else { return }
        isTyping = false
        settle()
        withAnimation(Motion.reveal) { phase = .listening }
        Task {
            let heard = await ear.listen(names: house.names)
            guard phase == .listening, !isLeaving else { return }
            switch heard {
            case .words(let words): await think(about: words)
            case .nothing: withAnimation(Motion.reveal) { phase = turns.isEmpty ? .hello : .answered }
            case .blocked: withAnimation(Motion.reveal) { phase = .blocked }
            case .failed: withAnimation(Motion.reveal) { phase = .failed }
            }
        }
    }

    private func ask(_ question: String) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isBusy, !isLeaving else { return }
        words = ""
        isTyping = false
        Task { await think(about: question) }
    }

    /// The orb pulses in the middle, with the question under it, and goes up
    /// with it once there's an answer.
    private func think(about question: String) async {
        let wasSaid = phase == .listening
        settle()
        asked = question
        withAnimation(Motion.reveal) { phase = .thinking }
        // Written down, it comes up once the orb is on its way.
        withAnimation(.easeOut(duration: 0.35).delay(wasSaid ? 0 : 0.3)) { isSettled = false }
        // Whatever was here before has faded by then.
        try? await Task.sleep(for: .seconds(0.5))
        let turn = Turn(question: question)
        turns.append(turn)
        // Long enough to see it think.
        try? await Task.sleep(for: .seconds(1.4))
        guard !isLeaving, let last = turns.indices.last else { return }
        let answer = house.answer(to: question, after: turns.dropLast().last?.answer)
        // What that changes in the home is drawn before the orb sets off, so
        // nothing holds it up on the way.
        try? await Task.sleep(for: .seconds(0.3))
        guard !isLeaving else { return }
        withAnimation(Motion.travel) {
            phase = .answered
            isAskedUp = true
            turns[last].answer = answer
        }
        try? await Task.sleep(for: .seconds(1.1))
        if phase == .answered, turns.last?.id == turn.id { settle() }
    }

    /// The question is part of the conversation now.
    private func settle() {
        (asked, isAskedUp, isSettled) = ("", false, true)
    }

    /// Stops listening, or goes back to the home.
    private func goBack() {
        guard [.listening, .blocked, .failed].contains(phase) else { return close() }
        ear.cancel()
        withAnimation(Motion.reveal) { phase = turns.isEmpty ? .hello : .answered }
    }

    private func close() {
        guard !isLeaving else { return }
        isTyping = false
        withAnimation(.easeOut(duration: 0.2)) { isLeaving = true; isHere = false }
        press = 0
        // Back to its corner, a little past it, and it settles.
        withAnimation(Motion.settle(from: phase == .answered ? 700 : 500)) { rise = 0 }
        onClose()
        Task {
            try? await Task.sleep(for: .seconds(0.85))
            onClosed()
        }
    }
}

/// The orb on its way up from beside the bar, and wherever it goes from there.
/// It leaves straight up, where the finger lifted it, and bends in to the
/// middle. It's a drop of light, so it draws out a little while it's fast.
private struct FloatingOrb: View, Animatable {
    /// How far it has come up, 0 to 1. A little over when it goes past.
    var rise: CGFloat
    /// Where it's going, and how big it is there.
    var height: CGFloat
    var radius: CGFloat
    var breath: CGFloat
    var from: CGPoint
    var middle: CGFloat
    /// How big and bright it was beside the bar.
    var small: CGFloat
    var faint: CGFloat
    var sway: Sway

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(rise * Motion.fine, breath), .init(height, radius)) }
        set {
            (rise, breath) = (newValue.first.first / Motion.fine, newValue.first.second)
            (height, radius) = (newValue.second.first, newValue.second.second)
        }
    }

    var body: some View {
        let way = CGSize(width: middle - from.x, height: height - from.y)
        let bend = CGSize(width: 0.2 * way.width, height: 0.62 * way.height), left = 1 - rise
        let x = 2 * left * rise * bend.width + rise * rise * way.width
        let y = 2 * left * rise * bend.height + rise * rise * way.height
        let heading = Angle(radians: atan2(left * bend.width + rise * (way.width - bend.width), -left * bend.height - rise * (way.height - bend.height)))
        let speed = 4 * rise * left
        // It grows on the way in more than on the way out.
        let grown = rise > 0 ? pow(rise, 1.3) : rise

        PairingOrb(radius: small + (radius - small) * grown, morph: 1, power: faint + (1.1 - faint) * rise, breath: breath, blue: OrbRest.corner.blue, sway: sway)
            .rotationEffect(-heading)
            .scaleEffect(x: 1 - 0.06 * speed, y: 1 + 0.1 * speed)
            .rotationEffect(heading)
            .position(x: from.x + x, y: from.y + y)
    }
}

/// What Lux says. It keeps up with the home: a number rolls over to the next,
/// and when the words are different too, they make way for the new ones.
private struct AnswerWords: View {
    var text: String
    @State private var isHere = false

    var body: some View {
        ZStack(alignment: .top) {
            EvenLines {
                // The first time, it waits for the orb and the question to get there.
                RevealText(text, delay: isHere ? 0.1 : Motion.travelTime - 0.2, isLive: true)
                    .font(.heading)
                    .lineSpacing(3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.text)
            }
            .id(text.replacing(#/\d[\d.:,]*\d|\d/#, with: "0"))
            .transition(AnyTransition.asymmetric(insertion: .identity, removal: AnyTransition(.blurReplace)))
        }
        .onAppear { isHere = true }
    }
}

#Preview {
    AskView { _ in } onClose: {} onClosed: {}
        .environment(House.sample)
        .background(.black)
}
