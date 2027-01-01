import CoreLocation
import Testing
@testable import CrabWaypoints

struct LocationFixTests {
    @Test func invalidReadingsAreDropped() {
        let coordinate = CLLocationCoordinate2D(latitude: 37.8, longitude: -122.5)
        let invalidPosition = CLLocation(
            coordinate: coordinate, altitude: 0, horizontalAccuracy: -1, verticalAccuracy: -1, timestamp: start
        )
        #expect(LocationFix(invalidPosition) == nil)

        let noMotion = CLLocation(
            coordinate: coordinate, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: -1, courseAccuracy: -1, speed: -1, speedAccuracy: -1, timestamp: start
        )
        let fix = LocationFix(noMotion)
        #expect(fix != nil)
        #expect(fix?.speed == nil)
        #expect(fix?.course == nil)
    }

    @Test func uncertaintyGrowsWithAgeWhileMoving() {
        let fix = makeFix(accuracy: 5, speed: 10)
        #expect(fix.uncertainty(at: start) == 5)
        #expect(fix.uncertainty(at: start.addingTimeInterval(3)) == 35)
    }
}

struct LocationPolicyTests {
    private func accepts(_ new: LocationFix, over current: LocationFix?) -> Bool {
        LocationPolicy.shouldAccept(new, over: current, now: new.timestamp)
    }

    @Test func firstFixIsAcceptedEvenIfPoor() {
        #expect(accepts(makeFix(accuracy: 500), over: nil))
    }

    @Test func cachedFixIsRejected() {
        #expect(!LocationPolicy.shouldAccept(makeFix(), over: nil, now: start.addingTimeInterval(60)))
    }

    @Test func outOfOrderFixIsRejected() {
        #expect(!accepts(makeFix(at: 1), over: makeFix(at: 2)))
    }

    @Test func muchWorseFixDoesNotReplaceRecentGoodOne() {
        #expect(!accepts(makeFix(at: 2, accuracy: 200), over: makeFix(accuracy: 5)))
    }

    @Test func ordinaryAccuracyChangesAreAccepted() {
        #expect(accepts(makeFix(at: 1, accuracy: 15), over: makeFix(accuracy: 4)))
        #expect(accepts(makeFix(at: 1, accuracy: 4), over: makeFix(accuracy: 80)))
    }

    @Test func worseFixIsAcceptedOnceTheGoodOneIsStale() {
        #expect(accepts(makeFix(at: 11, accuracy: 200), over: makeFix(accuracy: 5)))
    }

    @Test func worseFixIsAcceptedSoonerWhenMovingFast() {
        // After 5 s at 15 m/s the old position is about 80 m out, so ±100 m is no worse.
        #expect(accepts(makeFix(at: 5, accuracy: 100), over: makeFix(accuracy: 5, speed: 15)))
    }
}

struct QuietRetryTests {
    @Test func asksBeforeSignalCountsAsLostThenBacksOff() {
        var retry = QuietRetry()
        let asked = (0...120).filter { retry.isDue(quietFor: Double($0)) }
        #expect(asked == [4, 12, 28, 60, 92])
        #expect(Double(asked[0]) < LocationPolicy.staleAfter)
    }
}

struct MotionEstimatorTests {
    private func run(_ fixes: [LocationFix]) -> MotionEstimator {
        var motion = MotionEstimator()
        fixes.forEach { motion.update(with: $0) }
        return motion
    }

    @Test func walkingAFewMetersFromStandstillShowsSpeedAndHeading() throws {
        var motion = run((-5..<0).map { makeFix(at: Double($0), speed: 0) })
        makeWalk(seconds: 0..<4, pace: 1.2, speed: 1.2).forEach { motion.update(with: $0) }
        #expect(motion.speed != nil)
        #expect(abs(try #require(motion.heading) - 90) < 10)
    }

    @Test func slowWalkCountsAsMoving() {
        #expect(run(makeWalk(seconds: 0..<6, pace: 0.9, speed: 0.9)).heading != nil)
    }

    @Test func positionStandsInForMissingSpeedAndCourse() throws {
        let motion = run(makeWalk(seconds: 0..<6, pace: 1.2, speed: nil, course: nil))
        #expect(abs(try #require(motion.speed) - 1.2) < 0.1)
        #expect(abs(try #require(motion.heading) - 90) < 2)
    }

    @Test func positionStandsInForUnreliableCourse() throws {
        let motion = run(makeWalk(seconds: 0..<6, pace: 1.2, speed: 1.2, course: 200, courseAccuracy: 120))
        #expect(abs(try #require(motion.heading) - 90) < 2)
    }

    @Test func stoppingWithoutGPSSpeedClearsMotionWithinSeconds() {
        let end = makeWalk(seconds: 0..<11, pace: 1.2, speed: nil, course: nil)
        let stopped = (11..<21).map { second in
            var fix = end[10]
            fix.timestamp = start.addingTimeInterval(Double(second))
            return fix
        }
        #expect(run(end).isMoving)
        #expect(!run(end + stopped).isMoving)
    }

    @Test func rockingAtAnchorIsNotMovement() {
        // GPS sees up to 0.7 m/s as the boat sways 1 m, but it goes nowhere.
        let motion = run((0..<30).map {
            let phase = Double($0) * 2 * .pi / 4.3
            return makeFix(at: Double($0), latitude: 37.80 + 0.5 * sin(phase) / 111_195, speed: abs(0.7 * cos(phase)), course: 90)
        })
        #expect(!motion.isMoving)
    }

    @Test func suddenJumpInPositionIsNotMovement() {
        for second in 11..<20 {
            let still = (0..<10).map { makeFix(at: Double($0), speed: nil) }
            let jumped = (10..<second).map { makeFix(at: Double($0), latitude: 37.8002, speed: nil) }
            #expect(!run(still + jumped).isMoving)
        }
    }

    @Test func stationaryHasNoSpeedOrHeading() {
        let motion = run((0..<10).map { makeFix(at: Double($0), speed: 0.2, course: 90) })
        #expect(!motion.isMoving)
        #expect(motion.speed == nil)
        #expect(motion.heading == nil)
    }

    @Test func steadyTravelReportsSpeedAndHeading() throws {
        let motion = run((0..<10).map { makeFix(at: Double($0), speed: 6, course: 90) })
        #expect(motion.isMoving)
        #expect(abs(try #require(motion.speed) - 6) < 0.01)
        #expect(abs(try #require(motion.heading) - 90) < 0.01)
    }

    @Test func movingStateDoesNotFlickerBetweenThresholds() {
        let slowing = run([makeFix(at: 0, speed: 1.2, course: 0)] + (1..<20).map { makeFix(at: Double($0), speed: 0.7, course: 0) })
        #expect(slowing.isMoving)
        let drifting = run((0..<20).map { makeFix(at: Double($0), speed: 0.7, course: 0) })
        #expect(!drifting.isMoving)
    }

    @Test func stoppingClearsMotionWithinSeconds() {
        let moving = (0..<10).map { makeFix(at: Double($0), speed: 8, course: 45) }
        let stopped = (10..<17).map { makeFix(at: Double($0), speed: 0) }
        let motion = run(moving + stopped)
        #expect(!motion.isMoving)
        #expect(motion.speed == nil)
        #expect(motion.heading == nil)
    }

    @Test func speedSpikeIsSmoothed() throws {
        let motion = run((0..<10).map { makeFix(at: Double($0), speed: 5, course: 0) } + [makeFix(at: 10, speed: 15, course: 0)])
        #expect(try #require(motion.speed) < 7)
    }

    @Test func headingAveragesAcrossNorth() throws {
        let motion = run((0..<20).map { makeFix(at: Double($0), speed: 5, course: $0.isMultiple(of: 2) ? 356 : 4) })
        #expect(abs(MotionEstimator.turn(from: 0, to: try #require(motion.heading))) < 5)
    }

    @Test func smallCourseWobbleDoesNotRotateTheMarker() {
        var motion = run((0..<10).map { makeFix(at: Double($0), speed: 5, course: 90) })
        let before = motion.heading
        for second in 10..<30 {
            motion.update(with: makeFix(at: Double(second), speed: 5, course: second.isMultiple(of: 2) ? 88 : 92))
        }
        #expect(motion.heading == before)
    }

    @Test func turningIsFollowed() throws {
        let motion = run((0..<10).map { makeFix(at: Double($0), speed: 5, course: 90) } + (10..<25).map { makeFix(at: Double($0), speed: 5, course: 180) })
        #expect(abs(try #require(motion.heading) - 180) < 5)
    }

    @Test func unreliableReadingsAreIgnored() {
        #expect(!run((0..<5).map { makeFix(at: Double($0), speed: 5, speedAccuracy: 10, course: 0) }).isMoving)
        #expect(run((0..<5).map { makeFix(at: Double($0), speed: 5, course: 0, courseAccuracy: 120) }).heading == nil)
    }

    @Test func speedIsForgottenAfterLongGapWithoutReadings() {
        let motion = run([makeFix(at: 0, speed: 5, course: 0)] + (1..<15).map { makeFix(at: Double($0), speed: nil) })
        #expect(motion.speed == nil)
        #expect(!motion.isMoving)
    }
}

struct LocationServiceTests {
    @Test func slowWalkFromStandstillShowsMotionWithoutGPSSpeed() throws {
        let service = LocationService()
        let still = (-5..<0).map { makeFix(at: Double($0), speed: nil) }
        for fix in still + makeWalk(seconds: 0..<6, pace: 1.2, speed: nil, course: nil) {
            service.receive([fix], now: fix.timestamp)
        }
        #expect(abs(try #require(service.motion.speed) - 1.2) < 0.2)
        #expect(abs(try #require(service.motion.heading) - 90) < 5)
    }

    @Test func signalLossKeepsLastPositionAndClearsMotion() {
        let service = LocationService()
        for second in 0..<5 {
            service.receive([makeFix(at: Double(second), speed: 6, course: 90)], now: start.addingTimeInterval(Double(second)))
        }
        #expect(service.motion.isMoving)

        service.checkSignal(now: start.addingTimeInterval(20))
        #expect(service.isStale)
        #expect(service.fix?.timestamp == start.addingTimeInterval(4))
        #expect(!service.motion.isMoving)

        service.receive([makeFix(at: 21)], now: start.addingTimeInterval(21))
        #expect(!service.isStale)
    }
}
