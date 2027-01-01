import CoreLocation

struct Waypoint: Codable, Identifiable, Equatable {
    let id: UUID
    /// Shown on the marker: 1 for the oldest waypoint, 2 for the next, and so on. Changes when an older
    /// waypoint is removed, so use `id` to keep track of a waypoint.
    var number: Int
    let latitude: Double
    let longitude: Double
    /// GPS error in meters when the waypoint was recorded.
    let accuracy: Double
    let createdAt: Date
    var isFavorite = false

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

extension Waypoint {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        number = try values.decode(Int.self, forKey: .number)
        latitude = try values.decode(Double.self, forKey: .latitude)
        longitude = try values.decode(Double.self, forKey: .longitude)
        accuracy = try values.decode(Double.self, forKey: .accuracy)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
        // Missing from files saved before favorites existed.
        isFavorite = try values.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
    }
}
