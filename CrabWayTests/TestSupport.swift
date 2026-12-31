import Foundation
@testable import CrabWay

let start = Date(timeIntervalSince1970: 1_800_000_000)

/// A fix `seconds` after `start`, on the water off San Francisco unless told otherwise.
func makeFix(
    at seconds: TimeInterval = 0,
    latitude: Double = 37.80,
    longitude: Double = -122.50,
    accuracy: Double = 5,
    speed: Double? = 0,
    speedAccuracy: Double? = 0.3,
    course: Double? = nil,
    courseAccuracy: Double? = 5
) -> LocationFix {
    LocationFix(
        latitude: latitude, longitude: longitude, accuracy: accuracy,
        speed: speed, speedAccuracy: speedAccuracy,
        course: course, courseAccuracy: courseAccuracy,
        timestamp: start.addingTimeInterval(seconds)
    )
}

func temporaryFile() -> URL {
    URL.temporaryDirectory.appending(path: "crabway-tests/\(UUID().uuidString)/waypoints.json")
}
