import CoreLocation
import Observation

/// Owns GPS tracking. Knows nothing about the map, so moving the map can't affect it.
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    enum Access {
        case undetermined
        case denied
        /// The user allowed location but turned off Precise Location.
        case approximate
        case precise
    }

    private(set) var access: Access = .undetermined
    /// The best current position. Kept after signal loss as the last known position; see `isStale`.
    private(set) var fix: LocationFix?
    private(set) var motion = Motion()
    /// True when a position is known but GPS has stopped updating it.
    private(set) var isStale = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var estimator = MotionEstimator()
    @ObservationIgnored private var signalWatch: Task<Void, Never>?
    @ObservationIgnored private var retry = QuietRetry()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .otherNavigation
        // Report every reading, so speed drops to zero when the boat stops. Core Location limits
        // these to about one a second.
        manager.distanceFilter = kCLDistanceFilterNone
        // A boat waiting over its pots must not have its GPS paused.
        manager.pausesLocationUpdatesAutomatically = false
        updateAccess()
    }

    func start() {
        if access == .undetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
        retry = QuietRetry()
        checkSignal()
        signalWatch?.cancel()
        signalWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.requestFixIfQuiet()
                self?.checkSignal()
            }
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
        signalWatch?.cancel()
        signalWatch = nil
    }

    func requestPreciseLocation() {
        manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "Waypoints")
    }

    /// Applies new readings, oldest first.
    func receive(_ fixes: [LocationFix], now: Date = .now) {
        var latest = fix
        for new in fixes where LocationPolicy.shouldAccept(new, over: latest, now: now) {
            latest = new
            estimator.update(with: new)
        }
        if latest != fix {
            fix = latest
            retry = QuietRetry()
        }
        publishMotion()
        checkSignal(now: now)
    }

    func checkSignal(now: Date = .now) {
        let stale = fix.map { $0.age(at: now) > LocationPolicy.staleAfter } ?? false
        guard stale != isStale else { return }
        isStale = stale
        if stale { resetMotion() }
    }

    private func resetMotion() {
        estimator.reset()
        publishMotion()
    }

    /// Updates `motion` only when it changes, so the interface isn't redrawn for nothing.
    private func publishMotion() {
        if motion != estimator.motion { motion = estimator.motion }
    }

    /// Core Location may stop reporting while the phone is still. Restarting updates makes it report
    /// a current position if it has one, which tells sitting still apart from losing the signal.
    private func requestFixIfQuiet(now: Date = .now) {
        guard let fix, retry.isDue(quietFor: fix.age(at: now)) else { return }
        manager.stopUpdatingLocation()
        manager.startUpdatingLocation()
    }

    private func updateAccess() {
        let newAccess: Access = switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.accuracyAuthorization == .fullAccuracy ? .precise : .approximate
        case .notDetermined: .undetermined
        default: .denied
        }
        guard newAccess != access else { return }
        access = newAccess
        if newAccess == .denied {
            // Without access this position can only grow more wrong.
            fix = nil
            resetMotion()
            isStale = false
        }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        updateAccess()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        receive(locations.compactMap(LocationFix.init))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        // Core Location keeps trying after a temporary failure. `checkSignal` reports lost signal
        // and `updateAccess` reports lost permission, so there is nothing more to do here.
    }
}
