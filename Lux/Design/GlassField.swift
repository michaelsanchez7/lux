import SwiftUI

/// Somewhere to type at the bottom of the screen: a pill of glass, with a
/// button that turns white once there's something to send.
struct GlassField: View {
    var prompt: String
    @Binding var words: String
    var isTyping: FocusState<Bool>.Binding
    var canSend: Bool
    var label = "Send"
    var onSend: () -> Void

    var body: some View {
        HStack(spacing: Space.s) {
            TextField(prompt, text: $words, prompt: Text(prompt).foregroundStyle(Color.textQuiet.opacity(0.6)))
                .font(.item)
                .foregroundStyle(Color.text)
                .tint(Color.glow)
                .focused(isTyping)
                .submitLabel(.send)
                .onSubmit(onSend)
                .padding(.leading, 20)
            Button(action: onSend) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(canSend ? Color.black : Color.textQuiet)
                    .frame(width: 44, height: 44)
                    .background(canSend ? Color.white : Color.cardRaised, in: .circle)
            }
            .buttonStyle(PressableStyle())
            .disabled(!canSend)
            .animation(Motion.quick, value: canSend)
            .accessibilityLabel(label)
            .padding(.trailing, Space.s)
        }
        .frame(height: 60)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

extension View {
    /// Put on the screen a field is at the bottom of. Phones with a button under
    /// the screen have nothing there to keep it off the edge.
    func liftsField(_ lift: Binding<CGFloat>) -> some View {
        onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom < 1 } action: { lift.wrappedValue = $0 ? Space.l : 0 }
    }
}
