import CoreLocation

/// One GPS reading. Fields Core Location reports as invalid (negative) become `nil`.
struct LocationFix: Equatable {
    var latitude: Double
    var longitude: Double
    /// Radius of uncertainty in meters.
    var accuracy: Double
    /// Meters per second.
    var speed: Double?
    var speedAccuracy: Double?
    /// Direction of travel, degrees clockwise from true north.
    var course: Double?
    var courseAccuracy: Double?
    var timestamp: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    func age(at date: Date) -> TimeInterval {
        max(0, date.timeIntervalSince(timestamp))
    }

    /// How far off this fix could be by `date`: its own error plus how far the boat may have moved since.
    func uncertainty(at date: Date) -> Double {
        accuracy + (speed ?? 0) * age(at: date)
    }

    func distance(to coordinate: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }
}

extension LocationFix {
    /// Returns `nil` when Core Location marks the position itself as invalid.
    init?(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0,
              CLLocationCoordinate2DIsValid(location.coordinate) else { return nil }
        self.init(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            accuracy: location.horizontalAccuracy,
            speed: location.speed >= 0 ? location.speed : nil,
            speedAccuracy: location.speedAccuracy >= 0 ? location.speedAccuracy : nil,
            course: location.course >= 0 ? location.course : nil,
            courseAccuracy: location.courseAccuracy >= 0 ? location.courseAccuracy : nil,
            timestamp: location.timestamp
        )
    }
}
