import Foundation

/// The GPS quality limits used throughout the app, in meters and seconds.
enum LocationPolicy {
    /// A fix older than this counts as signal loss.
    static let staleAfter: TimeInterval = 10
    /// At or below this error a fix is good enough to save a waypoint without asking.
    static let goodAccuracy: Double = 30
    /// Above this error an ETA means nothing.
    static let maxAccuracyForETA: Double = 100
    /// Above this error a position can't be saved as a waypoint at all.
    static let maxAccuracyForWaypoint: Double = 200

    /// Whether `new` should replace `current` as the user's position.
    ///
    /// A much less accurate reading is held back while the current fix is still recent. Once the
    /// current fix goes stale, any valid reading is better than an old one.
    static func shouldAccept(_ new: LocationFix, over current: LocationFix?, now: Date) -> Bool {
        // Core Location can deliver a cached position first; it says where the user was, not is.
        guard new.age(at: now) <= staleAfter else { return false }
        guard let current else { return true }
        guard new.timestamp >= current.timestamp else { return false }
        guard new.timestamp.timeIntervalSince(current.timestamp) <= staleAfter else { return true }
        return new.accuracy <= max(goodAccuracy, 2 * current.uncertainty(at: new.timestamp))
    }
}

/// Decides when to ask again for a position that has stopped updating: after 4 seconds, then half as
/// often each time, so a long signal loss doesn't drain the battery.
struct QuietRetry {
    private static let firstDelay: TimeInterval = 4
    private static let longestWait: TimeInterval = 32

    private var due = firstDelay
    private var wait = firstDelay

    mutating func isDue(quietFor age: TimeInterval) -> Bool {
        guard age >= due else { return false }
        wait = min(wait * 2, Self.longestWait)
        due = age + wait
        return true
    }
}
