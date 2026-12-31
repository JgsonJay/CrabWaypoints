import Foundation

/// Straight-line distance and rough arrival time to a waypoint.
struct NavigationEstimate: Equatable {
    enum Arrival: Equatable {
        case time(TimeInterval)
        case arrived
        case waitingForMovement
        case lowAccuracy
        case signalLost
    }

    /// Within this many meters counts as arrived, or within the GPS error if that is larger.
    static let arrivalRadius = 10.0

    let distance: Double
    let arrival: Arrival

    init(from fix: LocationFix, isStale: Bool, speed: Double?, to waypoint: Waypoint) {
        distance = fix.distance(to: waypoint.coordinate)
        arrival = if isStale {
            .signalLost
        } else if fix.accuracy > LocationPolicy.maxAccuracyForETA {
            .lowAccuracy
        } else if distance <= max(Self.arrivalRadius, fix.accuracy) {
            .arrived
        } else if let speed, speed > 0 {
            .time(distance / speed)
        } else {
            .waitingForMovement
        }
    }
}
