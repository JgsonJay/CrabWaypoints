import Foundation

/// Speed and direction worked out from how the position has changed over the last few seconds.
///
/// GPS often leaves out speed or course when someone moves slowly or indoors. This fills the gap, but
/// only for steady progress, so jitter and single jumps in position don't count as movement.
struct Track: Equatable {
    /// Meters per second.
    let speed: Double
    /// Degrees clockwise from true north.
    let course: Double

    /// How much history is needed, in seconds.
    static let window = 8.0
    private static let minDuration = 2.0
    /// Shorter movements than this many meters can't be told apart from GPS error.
    private static let minDistance = 3.0

    /// `fixes` run from oldest to newest. Returns `nil` if they don't show clear movement.
    init?(_ fixes: [LocationFix]) {
        guard let end = fixes.last else { return nil }
        // The error between two fixes seconds apart is smaller than the error of either one.
        let needed = max(Self.minDistance, 0.6 * end.accuracy)

        // Look back only as far as needed, so standing still beforehand doesn't lower the speed.
        guard let startIndex = fixes.lastIndex(where: {
            end.timestamp.timeIntervalSince($0.timestamp) >= Self.minDuration && $0.distance(to: end.coordinate) >= needed
        }) else { return nil }
        let start = fixes[startIndex]
        let duration = end.timestamp.timeIntervalSince(start.timestamp)
        let distance = start.distance(to: end.coordinate)

        // Both halves must make progress. A sudden jump, or having just stopped, fails this.
        let halfway = start.timestamp.addingTimeInterval(duration / 2)
        let between = fixes[startIndex...].dropFirst().dropLast()
        guard let middle = between.min(by: {
            abs($0.timestamp.timeIntervalSince(halfway)) < abs($1.timestamp.timeIntervalSince(halfway))
        }), start.distance(to: middle.coordinate) >= distance / 4,
            middle.distance(to: end.coordinate) >= distance / 4 else { return nil }

        speed = distance / duration
        course = start.bearing(to: end)
    }
}

private extension LocationFix {
    func bearing(to other: LocationFix) -> Double {
        let (lat1, lat2) = (latitude * .pi / 180, other.latitude * .pi / 180)
        let deltaLongitude = (other.longitude - longitude) * .pi / 180
        let y = sin(deltaLongitude) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLongitude)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }
}
