import SwiftUI

/// Three dots, to rename a device or remove it. The same on its own screen and
/// on the lists.
struct DeviceMenu<Dots: View>: View {
    var device: Device
    /// Asked, and sure.
    var onRemove: () -> Void
    @ViewBuilder var dots: Dots

    @Environment(House.self) private var house
    @State private var isRenaming = false
    @State private var isRemoving = false
    @State private var name = ""

    var body: some View {
        Menu {
            Button("Rename", systemImage: "pencil") {
                name = device.name
                isRenaming = true
            }
            // Every room has a climate, so that one stays.
            if device.kind != .climate {
                Button("Remove", systemImage: "trash", role: .destructive) { isRemoving = true }
            }
        } label: {
            dots
        }
        .accessibilityLabel("More for \(device.name)")
        .alert("Rename", isPresented: $isRenaming) {
            TextField("Name", text: $name)
                .textInputAutocapitalization(.sentences)
            Button("Cancel", role: .cancel) {}
            Button("Save") { withAnimation(Motion.standard) { house.rename(device.id, to: name) } }
        }
        .confirmationDialog("Remove \(device.name)?", isPresented: $isRemoving, titleVisibility: .visible) {
            Button("Remove", role: .destructive, action: onRemove)
        } message: {
            Text("Its history goes with it, and it leaves any scenes it’s in.")
        }
    }
}
