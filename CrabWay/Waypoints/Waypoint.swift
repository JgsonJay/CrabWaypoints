import CoreLocation

struct Waypoint: Codable, Identifiable, Equatable {
    let id: UUID
    /// Shown on the marker. Never changes and is never reused.
    let number: Int
    let latitude: Double
    let longitude: Double
    /// GPS error in meters when the waypoint was recorded.
    let accuracy: Double
    let createdAt: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
