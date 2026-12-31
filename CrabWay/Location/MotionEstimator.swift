import Foundation

/// Turns noisy GPS speed and course readings into a steady speed, heading and moving/stationary state.
struct MotionEstimator: Equatable {
    /// Two thresholds, so the state doesn't flicker when drifting near one of them. About 1.9 and 1 knots.
    static let startMovingSpeed = 1.0
    static let stopMovingSpeed = 0.5
    /// Heading changes smaller than this many degrees are ignored.
    static let headingDeadband = 3.0

    private static let stateTimeConstant = 2.0
    private static let speedTimeConstant = 6.0
    private static let headingTimeConstant = 2.0
    private static let maxCourseError = 45.0

    private(set) var isMoving = false
    /// Smoothed speed in m/s for ETA. `nil` unless moving.
    private(set) var speed: Double?
    /// Smoothed direction of travel in degrees, 0..<360. `nil` unless moving with a usable course.
    private(set) var heading: Double?

    private var quickSpeed: Double?
    private var headingVector: (x: Double, y: Double)?
    private var lastReading: Date?

    mutating func update(with fix: LocationFix) {
        guard let reading = Self.reliableSpeed(of: fix) else {
            // One bad reading is normal; a run of them means the speed is unknown.
            if let lastReading, fix.timestamp.timeIntervalSince(lastReading) > LocationPolicy.staleAfter {
                reset()
            }
            return
        }

        let elapsed = lastReading.map { max(0, fix.timestamp.timeIntervalSince($0)) } ?? .infinity
        lastReading = fix.timestamp

        let quick = Self.smooth(quickSpeed, toward: reading, elapsed: elapsed, timeConstant: Self.stateTimeConstant)
        quickSpeed = quick

        let wasMoving = isMoving
        isMoving = quick >= (wasMoving ? Self.stopMovingSpeed : Self.startMovingSpeed)
        guard isMoving else {
            speed = nil
            heading = nil
            headingVector = nil
            return
        }

        // Start from the current speed when setting off, not from the standstill before it.
        speed = Self.smooth(wasMoving ? speed : nil, toward: reading, elapsed: elapsed, timeConstant: Self.speedTimeConstant)
        updateHeading(with: fix, elapsed: elapsed)
    }

    mutating func reset() {
        self = MotionEstimator()
    }

    private mutating func updateHeading(with fix: LocationFix, elapsed: Double) {
        guard let course = fix.course, (fix.courseAccuracy ?? 0) <= Self.maxCourseError else { return }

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

    /// The reported speed, or `nil` when its error is too large to trust.
    private static func reliableSpeed(of fix: LocationFix) -> Double? {
        guard let speed = fix.speed else { return nil }
        guard let error = fix.speedAccuracy else { return speed }
        return error <= max(1.5, speed / 2) ? speed : nil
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

    static func == (lhs: MotionEstimator, rhs: MotionEstimator) -> Bool {
        lhs.isMoving == rhs.isMoving && lhs.speed == rhs.speed && lhs.heading == rhs.heading
    }
}
