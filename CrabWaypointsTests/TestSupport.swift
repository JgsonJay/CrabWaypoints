import Foundation
@testable import CrabWaypoints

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

/// Fixes one second apart, walking due east at `pace` m/s from `start`.
func makeWalk(
    seconds: Range<Int>, pace: Double, speed: Double?, course: Double? = 90, courseAccuracy: Double? = 5, accuracy: Double = 5
) -> [LocationFix] {
    let metersPerDegree = 87_967.0 // of longitude, at the latitude makeFix uses
    return seconds.map {
        makeFix(
            at: Double($0), longitude: -122.50 + pace * Double($0) / metersPerDegree, accuracy: accuracy,
            speed: speed, speedAccuracy: speed == nil ? nil : 0.5, course: course, courseAccuracy: courseAccuracy
        )
    }
}

func temporaryFile() -> URL {
    URL.temporaryDirectory.appending(path: "crabwaypoints-tests/\(UUID().uuidString)/waypoints.json")
}
