import Foundation

/// How the user is moving, as shown in the app.
struct Motion: Equatable {
    var isMoving = false
    /// Smoothed speed in m/s for ETA. `nil` unless moving.
    var speed: Double?
    /// Smoothed direction of travel in degrees, 0..<360. `nil` unless moving with a usable course.
    var heading: Double?
}

/// Turns noisy GPS readings into a steady speed, heading and moving/stationary state.
///
/// Every reading changes its history, even when `motion` stays the same, so always keep the updated value.
struct MotionEstimator {
    /// Speeds in m/s. Stopping has a lower one, so the state doesn't flicker when drifting near it.
    static let startMovingSpeed = 1.0
    static let stopMovingSpeed = 0.35
    /// Enough to count as moving when the position shows steady progress too. Without that check, a boat
    /// rocking at anchor could reach this speed.
    static let startMovingSpeedOnTrack = 0.6
    /// Heading changes smaller than this many degrees are ignored.
    static let headingDeadband = 3.0

    private static let stateTimeConstant = 1.0
    private static let speedTimeConstant = 6.0
    private static let headingTimeConstant = 2.0
    private static let maxCourseError = 45.0
    /// Seconds without any speed reading before the speed counts as unknown.
    private static let forgetAfter = 5.0

    private(set) var isMoving = false
    private(set) var speed: Double?
    private(set) var heading: Double?
    var motion: Motion { Motion(isMoving: isMoving, speed: speed, heading: heading) }

    private var recentFixes: [LocationFix] = []
    private var quickSpeed: Double?
    private var headingVector: (x: Double, y: Double)?
    private var lastReading: Date?

    mutating func update(with fix: LocationFix) {
        recentFixes.removeAll { fix.timestamp.timeIntervalSince($0.timestamp) > Track.window }
        recentFixes.append(fix)
        let track = Track(recentFixes)

        guard let reading = Self.speedReading(from: fix, track: track) else {
            // One bad reading is normal; a run of them means the speed is unknown.
            if let lastReading, fix.timestamp.timeIntervalSince(lastReading) > Self.forgetAfter {
                forgetMotion()
            }
            return
        }

        let elapsed = lastReading.map { max(0, fix.timestamp.timeIntervalSince($0)) } ?? .infinity
        lastReading = fix.timestamp

        let quick = Self.smooth(quickSpeed, toward: reading, elapsed: elapsed, timeConstant: Self.stateTimeConstant)
        quickSpeed = quick

        let wasMoving = isMoving
        let startSpeed = track == nil ? Self.startMovingSpeed : Self.startMovingSpeedOnTrack
        isMoving = quick >= (wasMoving ? Self.stopMovingSpeed : startSpeed)
        guard isMoving else {
            speed = nil
            heading = nil
            headingVector = nil
            return
        }

        // Start from the current speed when setting off, not from the standstill before it.
        speed = Self.smooth(wasMoving ? speed : nil, toward: reading, elapsed: elapsed, timeConstant: Self.speedTimeConstant)
        updateHeading(toward: Self.courseReading(from: fix, track: track), elapsed: elapsed)
    }

    mutating func reset() {
        self = MotionEstimator()
    }

    /// Forgets speed and heading but keeps the recent positions, so slow movement can still be noticed.
    private mutating func forgetMotion() {
        let fixes = recentFixes
        reset()
        recentFixes = fixes
    }

    private mutating func updateHeading(toward course: Double?, elapsed: Double) {
        guard let course else { return }

        // Average as a vector so 359° and 1° average to 0°, not 180°.
        let radians = course * .pi / 180
        let vector = (
            x: Self.smooth(headingVector?.x, toward: sin(radians), elapsed: elapsed, timeConstant: Self.headingTimeConstant),
            y: Self.smooth(headingVector?.y, toward: cos(radians), elapsed: elapsed, timeConstant: Self.headingTimeConstant)
        )
        headingVector = vector

        let degrees = atan2(vector.x, vector.y) * 180 / .pi
        let smoothed = (degrees + 360).truncatingRemainder(dividingBy: 360)
        if let heading, abs(Self.turn(from: heading, to: smoothed)) < Self.headingDeadband { return }
        heading = smoothed
    }

    /// The speed GPS reports, or the speed along the track when that is missing, unreliable or very low.
    private static func speedReading(from fix: LocationFix, track: Track?) -> Double? {
        let isReliable = (fix.speedAccuracy ?? 0) <= max(1.5, (fix.speed ?? 0) / 2)
        guard let speed = fix.speed, isReliable else { return track?.speed }
        return speed >= startMovingSpeedOnTrack ? speed : track?.speed ?? speed
    }

    /// The course GPS reports, or the direction of the track when that is missing or unreliable.
    private static func courseReading(from fix: LocationFix, track: Track?) -> Double? {
        guard let course = fix.course, (fix.courseAccuracy ?? 0) <= maxCourseError else { return track?.course }
        return course
    }

    /// Exponential smoothing that allows for uneven gaps between readings.
    private static func smooth(_ old: Double?, toward new: Double, elapsed: Double, timeConstant: Double) -> Double {
        guard let old else { return new }
        return old + (new - old) * (1 - exp(-elapsed / timeConstant))
    }

    /// Shortest signed turn in degrees, -180...180.
    static func turn(from start: Double, to end: Double) -> Double {
        (end - start).remainder(dividingBy: 360)
    }
}
