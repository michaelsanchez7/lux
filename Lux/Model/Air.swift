import Foundation

/// The air in a room, and the heating that looks after it. A room loses heat to
/// the outside all the time, and much faster through an open window. The heating
/// puts back just enough, or more while the room is getting warmer.
struct Air {
    /// It got to what it was set to, after this many minutes.
    struct Arrival {
        var target: Double
        var minutes: Int
        var wasCooling: Bool
    }

    private(set) var temperature: Double
    /// What it's set to, or nil while it's off.
    private(set) var target: Double?
    private(set) var watts = 0.0
    /// Watts that keep the room at 21° on a day like today.
    var hold: Double
    /// A window is open.
    var isDraughty = false
    /// Minutes since it set off for a new temperature, until it's there.
    private(set) var wait: Int?
    private var from = 0.0

    /// Watts at full.
    var most: Double { (hold * 3.4 / 50).rounded() * 50 }

    /// How it got to be as warm as it is. It's asked what the heating was set to,
    /// and whether a window was open, by how many minutes ago. It tells what it
    /// was using each minute, and every time the room got to where it was going.
    init(hold: Double, minute: Int, target: (Int) -> Double?, isDraughty: (Int) -> Bool,
         onMinute: (Int, Double) -> Void = { _, _ in }, onArrival: (Int, Arrival) -> Void = { _, _ in }) {
        self.hold = hold
        // A day, and half of one before it, so it doesn't matter how warm it was then.
        let start = 36 * 60
        temperature = target(start) ?? 19
        for ago in stride(from: start, through: 1, by: -1) {
            self.isDraughty = isDraughty(ago)
            aim(at: target(ago), minute: minute - ago)
            if let arrival = tick(minute - ago) { onArrival(ago - 1, arrival) }
            onMinute(ago, watts)
        }
        self.isDraughty = isDraughty(0)
        aim(at: target(0), minute: minute)
    }

    // MARK: Warming and cooling

    /// How cold it is outside, warmest at three in the afternoon.
    static func outside(at minute: Int) -> Double {
        6 + 4 * cos(Double(minute - 15 * 60) / 1440 * 2 * .pi)
    }

    private static let leak = 0.0016
    /// Degrees a minute that it loses.
    private func loss(_ minute: Int) -> Double {
        Self.leak * (temperature - Self.outside(at: minute)) * (isDraughty ? 6 : 1)
    }
    /// Degrees a minute that a watt gives. A big room needs more of them.
    private var gain: Double { Self.leak * 15 / hold }

    private func needed(_ minute: Int) -> Double {
        guard let target else { return 0 }
        let steady = loss(minute) / gain
        // At full until it's a degree away, and then less and less. Only its
        // fan runs while the room cools down by itself.
        let gap = max(min(target - temperature, 1), -1)
        let extra = gap > 0 ? max(most - steady, 0) * gap : most * gap
        return max(min(steady + extra, most), 6)
    }

    /// Sets it to this many degrees, or off.
    mutating func aim(at target: Double?, minute: Int) {
        if target != self.target {
            self.target = target
            wait = target.map { abs($0 - temperature) >= 0.5 } == true ? 0 : nil
            from = temperature
        }
        watts = needed(minute)
    }

    /// Lets some minutes go by, up to this one.
    mutating func pass(_ minutes: Int, until minute: Int) -> Arrival? {
        var arrival: Arrival?
        for ago in (0..<minutes).reversed() { arrival = tick(minute - ago) ?? arrival }
        return arrival
    }

    private mutating func tick(_ minute: Int) -> Arrival? {
        watts = needed(minute)
        temperature += watts * gain - loss(minute)
        guard let waited = wait, let target else { return nil }
        wait = waited + 1
        guard abs(target - temperature) < 0.2 else { return nil }
        wait = nil
        return Arrival(target: target, minutes: waited + 1, wasCooling: from > target)
    }

    // MARK: What it says

    static let lowest = 16.0, highest = 28.0
    /// From 0 to 1 on a slider, and back.
    static func level(for degrees: Double) -> Double { (degrees - lowest) / (highest - lowest) }
    /// It goes in half degrees.
    static func degrees(at level: Double) -> Double { ((lowest + level * (highest - lowest)) * 2).rounded() / 2 }

    /// How long something took, such as "35 min" or "2 h 10 min".
    static func length(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

extension Double {
    /// "21°", or "21.5°".
    var degrees: String { formatted(.number.precision(.fractionLength(0...1))) + "°" }
    var watts: String { "\(Int(rounded()).formatted()) W" }
    /// "440 W" or "1.5 kW". Only roughly, so it isn't always changing.
    var roughWatts: String {
        guard self < 995 else { return (self / 1000).formatted(.number.precision(.fractionLength(1))) + " kW" }
        return (self < 100 ? self : (self / 10).rounded() * 10).watts
    }
}
