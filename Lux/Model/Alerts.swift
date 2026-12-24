import Foundation

/// Something worth telling you about: a device that's red, or something one of
/// them noticed, such as a cat at the door.
struct Alert: Identifiable {
    enum Topic: String, CaseIterable, Identifiable {
        case cameras, entryways, devices

        var id: Self { self }
        var name: String {
            switch self {
            case .cameras: "Cameras"
            case .entryways: "Windows and Entryways"
            case .devices: "Devices"
            }
        }
        var symbol: String {
            switch self {
            case .cameras: "video.fill"
            case .entryways: "door.left.hand.closed"
            case .devices: "bolt.fill"
            }
        }

        init(_ kind: Device.Kind) { self = kind == .camera ? .cameras : kind.isOpening ? .entryways : .devices }
    }

    var event: Device.Event
    var device: Device
    /// The device, or where the camera looks.
    var name: String
    /// It's still going on, so its device is red.
    var isUrgent: Bool

    var id: UUID { event.id }
}

/// Everything from one device, latest first.
struct AlertGroup: Identifiable {
    var alerts: [Alert]
    var id: Device.ID { alerts[0].device.id }
    var name: String { alerts[0].name }

    /// In the order of the latest from each.
    fileprivate static func piles(of alerts: [Alert]) -> [AlertGroup] {
        var piles: [AlertGroup] = []
        for alert in alerts {
            if let index = piles.firstIndex(where: { $0.id == alert.device.id }) { piles[index].alerts.append(alert) } else { piles.append(AlertGroup(alerts: [alert])) }
        }
        return piles
    }
}

extension House {
    /// What you haven't opened yet, latest first.
    var alerts: [Alert] { everyAlert.filter { !alertsOpened.contains($0.id) } }

    /// The same, by device. A pile stays where it is when you open one from it.
    var alertPiles: [AlertGroup] {
        AlertGroup.piles(of: everyAlert).compactMap { pile in
            let left = pile.alerts.filter { !alertsOpened.contains($0.id) }
            return left.isEmpty ? nil : AlertGroup(alerts: left)
        }
    }

    /// Everything there has been, from every device you want to hear about.
    private var everyAlert: [Alert] {
        var all: [Alert] = []
        for place in places {
            for device in place.devices where !muted.contains(Alert.Topic(device.kind)) {
                // The heating notices windows too, and they say it themselves.
                let isHeating = device.kind == .climate || device.kind == .floor
                var events = device.events.filter { $0.kind == .alert || ($0.kind == .notice && !isHeating) }
                // Something you opened yourself is red as well.
                if device.needsYou, !device.events.suffix(3).contains(where: { $0.kind == .alert }), let last = device.events.last, last.kind != .notice { events.append(last) }
                let name = device.kind == .camera ? device.placeName
                    : device.kind == .climate && !device.isRenamed ? "\(place.name) climate" : device.name
                all += events.map { Alert(event: $0, device: device, name: name, isUrgent: device.needsYou && $0.id == events.last?.id) }
            }
        }
        // A room's heating goes red with its window. That's one thing happening,
        // so it gets one card, the window's.
        let windows = all.filter { $0.device.kind == .window }
        all.removeAll { alert in
            alert.device.kind == .climate && windows.contains { place(of: $0.device) == place(of: alert.device) && abs($0.event.date.timeIntervalSince(alert.event.date)) < 30 }
        }
        return all.sorted { $0.event.date > $1.event.date }
    }

    /// Since you last looked.
    func isNews(_ alert: Alert) -> Bool { alert.event.date > alertsSeen }
    var hasNews: Bool { alerts.contains(where: isNews) }
}
