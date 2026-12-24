import SwiftUI

/// The rooms on top, as cards that shrink to a row of balls, and the chosen
/// room's devices under them. After the last room is a plus, for a new room.
struct HomeView: View {
    /// Another screen is in its place, so it rests.
    var isAway: Bool
    /// It's the page that's chosen in the bar.
    var isCurrent: Bool
    var onOpen: (Device.ID) -> Void
    /// Makes a new scene for this room.
    var onScene: (Room.ID) -> Void
    /// Shows all of a room's scenes.
    var onScenes: (Room.ID) -> Void
    /// Adds a device to this room.
    var onAdd: (Room.ID) -> Void

    @Environment(House.self) private var house
    @State private var ring = RingState()
    @State private var labels = Image(uiImage: UIImage())
    /// What the labels say.
    @State private var printed: [String] = []
    /// The page in the middle. The rooms repeat, so they can turn forever.
    @State private var page: Int?
    @State private var mover = PageMover()
    /// The logo has gone, the first time.
    @State private var hasOpened = false
    /// Its pieces are in. They're put away once another page has taken over, so
    /// they load in from the top again when it's back, as on the other pages.
    @State private var isHere = false
    /// The cards fill half the screen, where another page has a title and a row
    /// or two. So what's under them waits as long as it would there. Going from
    /// room to room, only that changes, and there's nothing to wait for.
    @State private var lead = Self.lead
    private static let lead = 0.12

    /// Space between the clock and the rooms.
    static let headerHeight: CGFloat = Space.s
    private static let laps = 40

    init(isCurrent: Bool = true, isAway: Bool, firstRoom: Int = 2, cardCount: Int, onOpen: @escaping (Device.ID) -> Void,
         onScene: @escaping (Room.ID) -> Void, onScenes: @escaping (Room.ID) -> Void, onAdd: @escaping (Room.ID) -> Void) {
        self.isCurrent = isCurrent
        self.isAway = isAway
        self.onOpen = onOpen
        self.onScene = onScene
        self.onScenes = onScenes
        self.onAdd = onAdd
        _page = State(initialValue: cardCount * Self.laps / 2 + firstRoom)
    }

    /// Every room, and the plus.
    private var count: Int { RoomRing.cards(for: house.rooms) }
    private var chosen: Int { (page ?? 0) % count }
    /// The room in the middle, if it isn't the plus.
    private var room: Room? { chosen < house.rooms.count ? house.rooms[chosen] : nil }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top + Self.headerHeight
            let height = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom

            ZStack(alignment: .top) {
                ScrollView {
                    VStack(spacing: 0) {
                        pages(width: geo.size.width)
                            .frame(height: Ring.openHeight)
                        // Only this fades from room to room. The pages above
                        // have to be free to jump.
                        ZStack(alignment: .top) {
                            section(space: height - BottomBar.top - top - Ring.openHeight - Space.s)
                                .environment(\.fit, .fit(width: geo.size.width))
                                .environment(\.isRehearsal, !isCurrent)
                                .id(room?.id)
                                // The new one's pieces come in by themselves.
                                .transition(.makeWay)
                        }
                            .animation(Motion.standard, value: room?.id)
                            .padding(.top, Space.s)
                            .padding(.bottom, BottomBar.space)
                            // Always long enough to scroll until the ring closes.
                            .frame(minHeight: height - top - Ring.closedHeight, alignment: .top)
                    }
                    .padding(.top, top)
                    .background { PageFinder(mover: mover) }
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(RingSnap(ring: ring, mover: mover))
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                    // While it plays, the ring only goes by the mover. The page
                    // can be a frame behind.
                    guard !mover.isMoving else { return }
                    ring.scrolled(to: offset)
                    if let place = ring.swiped { play(shut: !ring.isShut, from: place) }
                }
                .onScrollPhaseChange { _, phase in
                    switch phase {
                    case .interacting:
                        mover.stop()
                        ring.swipeStart = ring.offset
                    case .decelerating:
                        break
                    case .idle:
                        ring.swipeStart = nil
                        // Stopped partway, it still finishes.
                        if !mover.isMoving, abs(RingSnap.place(near: ring.offset, isShut: ring.isShut) - ring.offset) > 1 { play(shut: ring.isShut) }
                    default:
                        ring.swipeStart = nil
                    }
                }
                .ignoresSafeArea()

                // What scrolls up fades out under the balls.
                LinearGradient(stops: [.init(color: .background, location: 0), .init(color: .background, location: 0.86),
                                       .init(color: .background.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: top + Ring.closedHeight + Space.m)
                    .ignoresSafeArea()
                    .opacity(ring.isClosed ? 1 : 0)
                    .allowsHitTesting(false)

                RoomRing(state: ring, rooms: house.rooms, labels: labels, isPaused: isAway || !isCurrent, top: top)
                    .frame(height: top + Ring.openHeight + 40)
                    .arrives(isHere && !isAway)
                    .environment(\.isRehearsal, !isCurrent)
                    // Outside of how it comes in. Inside, it only went up behind
                    // the clock once that was over, with a jolt.
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                if ring.isClosed {
                    balls(width: geo.size.width)
                        .padding(.top, Self.headerHeight)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: chosen)
        .onAppear(perform: printLabels)
        .task(id: isAway || !isCurrent) { await comeAndGo() }
        // On the way out it blurs where it is. On the way in there's nothing to
        // see yet, and its pieces do it. Back before it's gone, it turns round.
        .animation(isCurrent && !isHere ? nil : Motion.standard) { $0.modifier(Away(isAway: !isCurrent)) }
        .onChange(of: house.rooms.map(\.onCount)) { printLabels() }
        // Drawing them takes a moment, so while a slider moves it waits until
        // the power has stopped changing.
        .task(id: RoomLabels.words(for: house.rooms, at: house.minute)) {
            try? await Task.sleep(for: .seconds(0.3))
            if !Task.isCancelled { printLabels() }
        }
    }

    private func comeAndGo() async {
        if isAway || !isCurrent {
            lead = Self.lead
            guard !isCurrent else { return }
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { isHere = false }
        } else {
            if !isHere {
                // The logo, or the last page, gets out of the way first.
                try? await Task.sleep(for: .seconds(hasOpened ? 0.12 : 0.39))
                guard !Task.isCancelled else { return }
                (isHere, hasOpened) = (true, true)
            }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { lead = 0 }
        }
    }

    /// `space` is how much there is above the bar.
    @ViewBuilder private func section(space: CGFloat) -> some View {
        if let room {
            RoomSection(room: room, space: space, isOpen: ring.isClosed, isHere: isHere && !isAway, lead: lead, onOpen: onOpen) { onScene(room.id) } onScenes: { onScenes(room.id) } onAdd: { onAdd(room.id) }
        } else {
            AddRoomSection(isHere: isHere && !isAway, lead: lead, onAdd: addRoom)
        }
    }

    /// The plus becomes the new room, right where it is.
    private func addRoom(named name: String) {
        let index = chosen
        house.addRoom(named: name)
        printLabels()
        ring.roomAdded()
        // There's one more card in every lap now, so this one has a new number.
        let page = count * Self.laps / 2 + index
        ring.spin = CGFloat(page)
        self.page = page
    }

    /// Clear pages that take the swipes, so turning the ring feels like any
    /// other scroll on the phone. The ring is drawn over them.
    private func pages(width: CGFloat) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(0..<count * Self.laps, id: \.self) { index in
                    Color.clear
                        .frame(width: Ring.pitch)
                        .contentShape(.rect)
                        .onTapGesture { place in
                            if index == page, let climate = room?.climate, RoomLabels.isClimate(place) { onOpen(climate.id) } else { tapped(index) }
                        }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, (width - Ring.pitch) / 2, for: .scrollContent)
        .scrollTargetBehavior(PageSnap(ring: ring, page: page))
        .scrollPosition(id: $page, anchor: .center)
        .scrollIndicators(.hidden)
        .onScrollPhaseChange { _, phase in
            switch phase {
            case .interacting: ring.isTurned = true
            case .idle: ring.isTurned = false
            default: break
            }
        }
        .onScrollGeometryChange(for: CGFloat.self) { ($0.contentOffset.x + $0.contentInsets.leading) / Ring.pitch } action: { _, spin in
            ring.spin = spin
        }
    }

    private func balls(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                Button { choose(index) } label: {
                    Color.clear.contentShape(.rect)
                }
                .buttonStyle(BallStyle { ring.press(index, $0) })
                .frame(width: min(56, (width - 48) / CGFloat(count)), height: Ring.closedHeight)
                .accessibilityLabel(index < house.rooms.count ? house.rooms[index].name : "Add a room")
            }
        }
    }

    /// The middle card opens its room. A card at the side comes to the middle.
    private func tapped(_ index: Int) {
        if index == page {
            play(shut: true)
        } else {
            withAnimation(Motion.standard) { page = index }
        }
    }

    /// Closes the ring into balls, or opens it into cards, at its own speed.
    private func play(shut: Bool, from place: CGFloat? = nil) {
        ring.isShut = shut
        ring.swipeStart = nil
        mover.move(from: place, to: shut ? Ring.travel : 0) { ring.scrolled(to: $0) }
    }

    /// Goes straight to a room. The cards turn to it unseen, the short way
    /// round, while the light goes from one ball to the other.
    private func choose(_ index: Int) {
        guard let page, index != chosen else { return }
        ring.light(index, count: count)
        let by = (index - chosen + count) % count
        self.page = page + (by > count / 2 ? by - count : by)
    }

    private func printLabels() {
        let words = RoomLabels.words(for: house.rooms, at: house.minute)
        guard words != printed else { return }
        printed = words
        labels = RoomLabels.image(for: house.rooms, at: house.minute)
    }
}

/// Where a ball can be tapped. The ring draws the ball itself, so it has to hear
/// about the finger.
private struct BallStyle: ButtonStyle {
    var onPress: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { onPress(configuration.isPressed) }
            // Swiped away while it was held.
            .onDisappear { onPress(false) }
    }
}

/// Moves the page by itself, always at the same speed. The finger has let go of
/// it by then, even if it's still on the screen.
private final class PageMover {
    weak var page: UIScrollView?
    private var link: CADisplayLink?
    private var trip: (from: CGFloat, to: CGFloat, start: CFTimeInterval, length: Double, onMove: (CGFloat) -> Void)?

    var isMoving: Bool { trip != nil }

    /// From wherever it is, unless told otherwise. `onMove` hears where the page
    /// is on every frame.
    func move(from start: CGFloat? = nil, to place: CGFloat, onMove: @escaping (CGFloat) -> Void) {
        guard let page else { return }
        let from = start ?? page.contentOffset.y
        // Shorter if it was stopped with only a little left to go.
        let length = Motion.ringDuration * min(max(abs(place - from) / Ring.travel, 0.4), 1)
        // It's on its way before the swipe is dropped. Turning the swipe off
        // sends the page straight to where it was heading, and that has to be
        // right here (see `RingSnap`), or the other end shows for a moment.
        onMove(from)
        trip = (from, place, CACurrentMediaTime(), length, onMove)
        page.panGestureRecognizer.isEnabled = false
        page.setContentOffset(CGPoint(x: 0, y: from), animated: false)
        if link == nil {
            link = CADisplayLink(target: self, selector: #selector(tick))
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link?.add(to: .main, forMode: .common)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard let trip, let page else { return stop() }
        let time = min(max((link.targetTimestamp - trip.start) / trip.length, 0), 1)
        let offset = trip.from + (trip.to - trip.from) * Motion.ringCurve.value(at: time)
        page.contentOffset.y = offset
        trip.onMove(offset)
        // As good as there, so the list can be swiped already.
        if abs(trip.to - offset) < 10, !page.panGestureRecognizer.isEnabled { page.panGestureRecognizer.isEnabled = true }
        if time == 1 { stop() }
    }

    func stop() {
        guard trip != nil else { return }
        link?.invalidate()
        link = nil
        trip = nil
        page?.panGestureRecognizer.isEnabled = true
    }
}

/// Goes inside the page to find it for the mover. The page leaves room for the
/// clock itself. The system sometimes added that room again when it came back
/// from behind another screen, and it all sat too low, so this turns that off.
private struct PageFinder: UIViewRepresentable {
    var mover: PageMover

    func makeUIView(context: Context) -> Finder { Finder(mover: mover) }
    func updateUIView(_ view: Finder, context: Context) { view.find() }

    final class Finder: UIView {
        private let mover: PageMover

        init(mover: PageMover) {
            self.mover = mover
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            find()
        }

        func find() {
            var view = superview
            while let above = view {
                if let page = above as? UIScrollView {
                    page.contentInsetAdjustmentBehavior = .never
                    mover.page = page
                    return
                }
                view = above.superview
            }
        }
    }
}

/// Turning the ring stops on the nearest card. If it's between two and no finger
/// turned it, that's the screen being laid out, and it goes to the chosen one. On
/// the widest iPhones it starts exactly halfway, and used to open a room too early.
private struct PageSnap: ScrollTargetBehavior {
    var ring: RingState
    var page: Int?

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let card = target.rect.origin.x / Ring.pitch
        // Sent to a card from here, it's already right. `page` can be one behind.
        if !ring.isTurned, abs(card - card.rounded()) < 0.01 { return }
        if let page, !ring.isTurned {
            target.rect.origin.x = CGFloat(page) * Ring.pitch
        } else {
            ViewAlignedScrollTargetBehavior().updateTarget(&target, context: context)
        }
    }
}

/// A flick through the list stops at the room's name. It takes a new swipe to
/// open the ring.
private struct RingSnap: ScrollTargetBehavior {
    var ring: RingState
    var mover: PageMover

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        // It's playing by itself, so the page stays wherever that is.
        target.rect.origin.y = mover.isMoving ? ring.offset : Self.place(near: target.rect.minY, isShut: ring.isShut)
    }

    /// Where to stop: cards, or balls with the room's name just under them.
    /// Further down, the list stops anywhere.
    static func place(near y: CGFloat, isShut: Bool) -> CGFloat {
        isShut ? (y < Ring.travel + 56 ? Ring.travel : y) : 0
    }
}
