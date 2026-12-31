import Foundation
import Observation

/// Connects GPS, saved waypoints and navigation for the interface.
@Observable
final class AppModel {
    enum Alert: Equatable {
        /// Carries the fix from the moment the button was pressed, so confirming later saves that spot.
        case confirmInaccurateWaypoint(LocationFix, uncertainty: Double)
        case confirmRemoval(Waypoint)
        case saveFailed
        case loadFailed
    }

    let location: LocationService
    let store: WaypointStore

    var selectedID: Waypoint.ID?
    private(set) var destinationID: Waypoint.ID?
    var alert: Alert?

    init(location: LocationService = LocationService(), store: WaypointStore = WaypointStore()) {
        self.location = location
        self.store = store
        if store.failedToLoad { alert = .loadFailed }
    }

    var selectedWaypoint: Waypoint? { store.waypoints.first { $0.id == selectedID } }
    var destination: Waypoint? { store.waypoints.first { $0.id == destinationID } }

    // MARK: Waypoints

    var canAddWaypoint: Bool {
        guard let fix = location.fix, !location.isStale else { return false }
        return fix.accuracy <= LocationPolicy.maxAccuracyForWaypoint
    }

    /// Saves the current GPS position, asking first if it isn't accurate enough to find again.
    func addWaypoint(now: Date = .now) {
        guard canAddWaypoint, let fix = location.fix else { return }
        let uncertainty = fix.uncertainty(at: now)
        if uncertainty <= LocationPolicy.goodAccuracy {
            save(fix)
        } else {
            alert = .confirmInaccurateWaypoint(fix, uncertainty: uncertainty)
        }
    }

    func save(_ fix: LocationFix) {
        do {
            try store.add(fix)
        } catch {
            alert = .saveFailed
        }
    }

    func remove(_ waypoint: Waypoint) {
        do {
            try store.remove(waypoint.id)
            if selectedID == waypoint.id { selectedID = nil }
            if destinationID == waypoint.id { destinationID = nil }
        } catch {
            alert = .saveFailed
        }
    }

    func toggleFavorite(_ waypoint: Waypoint) {
        do {
            try store.setFavorite(!waypoint.isFavorite, for: waypoint.id)
        } catch {
            alert = .saveFailed
        }
    }

    // MARK: Navigation

    func navigate(to waypoint: Waypoint) {
        destinationID = waypoint.id
        selectedID = nil
    }

    func stopNavigation() {
        destinationID = nil
    }

    var estimate: NavigationEstimate? {
        guard let destination, let fix = location.fix else { return nil }
        return NavigationEstimate(from: fix, isStale: location.isStale, speed: location.motion.speed, to: destination)
    }
}
