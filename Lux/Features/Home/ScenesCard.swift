import SwiftUI

/// A room's scenes, laid out like a device's activity: circles on one line that
/// comes down from the past. The room's colour runs through the ones that have
/// run, to the play button of the next at the bottom. When its time comes that
/// one starts, the line goes on down to the one after, and the list moves up.
/// Like the activity, it scrolls back into the past, and also on to what comes
/// after the next one.
struct ScenesCard: View {
    var room: Room
    /// How tall the whole card is.
    var side: CGFloat
    /// It can be scrolled.
    var isOpen: Bool
    /// Makes a new scene.
    var onAdd: () -> Void
    /// Fills the screen.
    var onExpand: () -> Void

    @Environment(House.self) private var house
    @Environment(\.fit) private var fit
    /// How much of the line has been drawn.
    @State private var drawn: CGFloat = 0
    /// The scene at the bottom of the card.
    @State private var latest: RoomScene.Stop.ID?
    /// The play button is being held down.
    @State private var isHeld = false
    @State private var place = ScrollPosition(idType: String.self)
    /// How many times it has been pressed. Each one sends a burst up the line.
    @State private var presses = 0

    /// The same as the rows of a device's activity. Everything in a row gets
    /// smaller together on a narrow screen, so its words still fit.
    private var rowHeight: CGFloat { 72 * fit }
    /// The list, under the title.
    private var height: CGFloat { side - Space.m - ActivityCard.titleHeight }
    /// The one coming up is a button, so it's bigger than the rest.
    private var button: CGFloat { 48 * fit }
    /// Lines the button up with the title.
    private static let inset = ActivityCard.inset

    var body: some View {
        // A day or two back, and on until every one of them has come round.
        let back = max(8, room.scenes.count * 2), stops = room.stops(at: house.now, back: back, ahead: max(3, room.scenes.count))

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Scenes").font(.heading).foregroundStyle(Color.text)
                Spacer()
                Button(action: onAdd) {
                    Plus()
                        .contentShape(.circle.inset(by: -10))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Add a scene")
            }
            // The button is taller than the words, but doesn't push them down.
            .frame(height: ActivityCard.titleHeight)
            .padding(.leading, Self.inset)
            .padding(.trailing, 14)
            .padding(.top, Space.m)

            if stops.isEmpty {
                Text("None yet")
                    .font(.note)
                    .foregroundStyle(Color.textQuiet)
                    .padding(.horizontal, Self.inset)
                    .padding(.vertical, Space.m)
            } else {
                list(stops, back: back)
            }
        }
        .background(Color.card, in: .rect(cornerRadius: Radius.card))
        .expands(onExpand)
        .onAppear {
            withAnimation(Timeline.draw) { drawn = 1 }
        }
    }

    private func list(_ stops: [RoomScene.Stop], back: Int) -> some View {
        // One has just started. The list stays where it is while the line goes
        // on down to the next, and then moves up.
        let waits = stops.contains { $0.id == latest && $0.step == -1 }
        let next = stops.first { $0.step == 0 }?.id
        /// How far it's scrolled when the next one is at the bottom of the card.
        let rest = CGFloat(back - 4) * rowHeight
        /// From the top of the list to the top of a row.
        func top(_ step: Int) -> CGFloat {
            rest + height - ActivityCard.foot(fit) - rowHeight / 2 + CGFloat(step + (waits ? 1 : 0)) * rowHeight
        }
        let length = rest + height + CGFloat(stops.count - back - 1) * rowHeight

        return ScrollView {
            ZStack(alignment: .top) {
                line(to: top(0) + rowHeight / 2, from: rest, length: length, isOn: stops.contains { $0.step == 0 && $0.scene.isRunning })
                ForEach(stops) { stop in
                    row(stop)
                        // Its button and its words move as one.
                        .geometryGroup()
                        .offset(y: top(stop.step))
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: length, alignment: .top)
            .background { OwnInsets() }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($place)
        .defaultScrollAnchor(UnitPoint(x: 0.5, y: rest / max(length - height, 1)), for: .initialOffset)
        .scrollTargetBehavior(RowSnap(height: rowHeight))
        .scrollDisabled(!isOpen)
        .onChange(of: isOpen) { if !isOpen { withAnimation(Motion.standard) { place.scrollTo(y: rest) } } }
        .frame(height: height)
        .mask { ActivityCard.fade }
        .onChange(of: next, initial: true) { before, _ in
            guard before != next || latest == nil else { return }
            withAnimation(Motion.reveal.delay(waits ? 0.85 : 0)) { latest = next }
        }
    }

    // MARK: A scene

    private func row(_ stop: RoomScene.Stop) -> some View {
        let scene = stop.scene, isNext = stop.step == 0
        return HStack(spacing: 12 * fit) {
            Group {
                if stop.step < 0 {
                    RoundMark(symbol: "checkmark", outline: Color(hex: room.color.mid), fit: fit)
                } else if isNext {
                    PlayButton(scene: scene, room: room, size: button, isHeld: $isHeld, presses: $presses)
                } else {
                    ComingMark(symbol: scene.symbol, fit: fit)
                }
            }
            .transition(.blurReplace)
            .frame(width: button)

            // The time stands halfway between the name and what the scene does.
            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(scene.name)
                        .font(.item(fit))
                        .foregroundStyle(isNext ? Color.text : Color.textQuiet)
                    // As much as there's room for.
                    ViewThatFits(in: .horizontal) {
                        Text(room.words(for: scene, atMost: 38))
                        Text(room.words(for: scene, atMost: 0)).minimumScaleFactor(0.85)
                    }
                    .font(.note(fit))
                    .foregroundStyle(Color.textQuiet.opacity(isNext ? 1 : 0.7))
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(stop.isOn ? "On now" : scene.time)
                    .font(.note(fit))
                    .monospacedDigit()
                    .foregroundStyle(stop.isOn ? Color.text : Color.textQuiet.opacity(isNext ? 1 : 0.7))
                    .contentTransition(.numericText())
                    .fixedSize()
            }
        }
        .padding(.horizontal, Self.inset)
        .frame(height: rowHeight)
    }

    // MARK: The line

    /// One solid line, off both ends. The colour ends in the play button, and
    /// takes on its shade on the way in, so the two are one piece.
    private func line(to end: CGFloat, from start: CGFloat, length: CGFloat, isOn: Bool) -> some View {
        let mid = Color(hex: room.color.mid), radius = button / 2

        return ZStack(alignment: .top) {
            Rectangle().fill(Timeline.dark).frame(width: Timeline.lineWidth, height: length)

            // Behind both of them, so it doesn't tint one and not the other.
            MarkGlow(color: room.color, size: button)
                .offset(y: end - radius)
                .opacity(isOn ? 1 : 0)

            ZStack(alignment: .top) {
                Rectangle().fill(mid)
                    .overlay(alignment: .bottom) {
                        LineShade(color: room.color, size: button)
                    }
                    .frame(width: Timeline.lineWidth, height: start + (end - start) * drawn)
                LineBurst(color: room.color, presses: presses).offset(y: end - radius)
            }
            .brightness(isHeld ? PlayButton.held : 0)
        }
        .frame(width: button)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Self.inset)
    }
}

/// One that's still to come after the next.
struct ComingMark: View {
    var symbol: String
    var fit: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13 * fit, weight: .semibold))
            .foregroundStyle(Color.textQuiet)
            .frame(width: 32 * fit, height: 32 * fit)
            .background(Timeline.dark, in: .circle)
    }
}

/// The scene that's coming up. Tap it to run it now, and again to end it.
struct PlayButton: View {
    var scene: RoomScene
    var room: Room
    var size: CGFloat
    /// It's being held down, and the line with it.
    @Binding var isHeld: Bool
    /// How many times it has been pressed. Each one sends a burst up the line.
    @Binding var presses: Int

    @Environment(House.self) private var house
    /// How much darker the line and its button get while held.
    static let held = -0.1

    var body: some View {
        Button {
            presses += 1
            withAnimation(Motion.standard) { house.toggleScene(scene.id, in: room.id) }
        } label: {
            KeyframeAnimator(initialValue: Burst(), trigger: presses) { burst in
                RoundIcon(symbol: scene.isRunning ? "pause.fill" : "play.fill", color: room.color, isOn: true, size: size, dark: burst.dark)
            } keyframes: { _ in Burst.keyframes }
                .brightness(isHeld ? Self.held : 0)
                .contentShape(.circle.inset(by: -6))
        }
        .buttonStyle(HeldStyle(isHeld: $isHeld))
        .sensoryFeedback(.impact(weight: .light), trigger: scene.isRunning)
        .accessibilityLabel(scene.isRunning ? "End \(scene.name)" : "Run \(scene.name) now")
    }
}

/// The deep shade from the top of the button, breathed a little way up the
/// line. Only a hint: it's gone before it reaches the check above.
struct LineBurst: View {
    var color: RoomColor
    var presses: Int

    var body: some View {
        let deep = Color(hex: color.deep), length: CGFloat = 40
        KeyframeAnimator(initialValue: Burst(), trigger: presses) { burst in
            ZStack {
                Capsule().fill(deep)
                    .frame(width: 10, height: length * 0.6)
                    .blur(radius: 6)
                    .opacity(0.3)
                LinearGradient(colors: [deep.opacity(0), deep, deep.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(width: Timeline.lineWidth, height: length)
            }
            .opacity(burst.dark)
            .offset(y: -burst.height)
        } keyframes: { _ in Burst.keyframes }
    }
}

/// What a press sends out: the button darkens from its top, and that shade
/// comes off it and up the line. Both run on this, so they keep together.
private struct Burst {
    /// How dark, 0 to 1.
    var dark = 0.0
    /// How far up it is.
    var height: CGFloat = 0

    @KeyframesBuilder<Burst> static var keyframes: some Keyframes<Burst> {
        KeyframeTrack(\.dark) {
            CubicKeyframe(0.5, duration: 0.18)
            CubicKeyframe(0, duration: 0.62)
        }
        KeyframeTrack(\.height) {
            CubicKeyframe(26, duration: 0.24)
            CubicKeyframe(40, duration: 0.56)
        }
    }
}

/// Shrinks a little when held, and says so, for whatever moves with it.
private struct HeldStyle: ButtonStyle {
    @Binding var isHeld: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(isHeld ? 0.97 : 1)
            .onChange(of: configuration.isPressed) { _, isPressed in
                withAnimation(Motion.quick) { isHeld = isPressed }
            }
    }
}
