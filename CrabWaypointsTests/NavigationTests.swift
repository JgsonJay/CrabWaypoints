import Foundation
import Testing
@testable import CrabWaypoints

struct NavigationEstimateTests {
    /// About 1112 m north of the default fix.
    private let waypoint = Waypoint(id: UUID(), number: 1, latitude: 37.81, longitude: -122.50, accuracy: 5, createdAt: start)

    private func arrival(_ fix: LocationFix, isStale: Bool = false, speed: Double? = 5) -> NavigationEstimate.Arrival {
        NavigationEstimate(from: fix, isStale: isStale, speed: speed, to: waypoint).arrival
    }

    @Test func timeIsDistanceOverSpeed() {
        let estimate = NavigationEstimate(from: makeFix(), isStale: false, speed: 5, to: waypoint)
        #expect(abs(estimate.distance - 1110) < 5)
        #expect(estimate.arrival == .time(estimate.distance / 5))
    }

    @Test func noTimeWithoutReliableInput() {
        #expect(arrival(makeFix(), speed: nil) == .waitingForMovement)
        #expect(arrival(makeFix(), speed: 0) == .waitingForMovement)
        #expect(arrival(makeFix(accuracy: 150)) == .lowAccuracy)
        #expect(arrival(makeFix(), isStale: true) == .signalLost)
    }

    @Test func arrivesWithinGPSError() {
        #expect(arrival(makeFix(latitude: 37.81), speed: nil) == .arrived)
        #expect(arrival(makeFix(latitude: 37.8098, accuracy: 25)) == .arrived)
        #expect(arrival(makeFix(latitude: 37.8098, accuracy: 5)) != .arrived)
    }
}

struct FormattingTests {
    @Test(arguments: [
        (30, "< 1 min"), (60, "1 min"), (720, "12 min"), (3599, "1 hr"), (3600, "1 hr"),
        (4800, "1 hr 20 min"), (90_000, "> 24 hr"),
    ] as [(TimeInterval, String)])
    func duration(seconds: TimeInterval, expected: String) {
        #expect(Formatting.duration(seconds) == expected)
    }

    @Test(arguments: [
        (8.4, "8 m"), (344, "340 m"), (996, "1.0 km"), (1240, "1.2 km"), (9970, "10 km"), (24_600, "25 km"),
    ] as [(Double, String)])
    func metricDistance(meters: Double, expected: String) {
        #expect(Formatting.distance(meters, units: .metric) == expected)
    }

    @Test(arguments: [
        (10, "33 ft"), (200, "660 ft"), (400, "0.25 mi"), (1609.344, "1.0 mi"), (32_186.88, "20 mi"),
    ] as [(Double, String)])
    func imperialDistance(meters: Double, expected: String) {
        #expect(Formatting.distance(meters, units: .imperial) == expected)
    }
}
