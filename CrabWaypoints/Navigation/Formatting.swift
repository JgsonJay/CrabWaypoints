import Foundation

enum UnitSystem: String {
    case metric, imperial

    static var deviceDefault: UnitSystem {
        Locale.current.measurementSystem == .metric ? .metric : .imperial
    }

    var toggled: UnitSystem { self == .metric ? .imperial : .metric }
}

enum Formatting {
    static func distance(_ meters: Double, units: UnitSystem) -> String {
        switch units {
        case .metric: distance(meters, smallUnit: "m", largeUnit: "km", smallPerLarge: 1000, switchAt: 1000)
        case .imperial: distance(meters * 3.280839895, smallUnit: "ft", largeUnit: "mi", smallPerLarge: 5280, switchAt: 1000)
        }
    }

    /// `value` is in small units.
    private static func distance(
        _ value: Double, smallUnit: String, largeUnit: String, smallPerLarge: Double, switchAt: Double
    ) -> String {
        // GPS isn't good to one meter or foot, so round larger values to the nearest 10.
        let rounded = value < 100 ? value.rounded() : (value / 10).rounded() * 10
        if rounded < switchAt {
            return "\(rounded.formatted(.number.precision(.fractionLength(0)))) \(smallUnit)"
        }
        let large = value / smallPerLarge
        let digits = large < 9.95 ? (large < 0.995 ? 2 : 1) : 0
        return "\(large.formatted(.number.precision(.fractionLength(digits)))) \(largeUnit)"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        guard seconds >= 60 else { return "< 1 min" }
        guard seconds < 24 * 3600 else { return "> 24 hr" }
        let totalMinutes = Int((seconds / 60).rounded())
        let (hours, minutes) = totalMinutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(minutes) min" }
        return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
    }
}
