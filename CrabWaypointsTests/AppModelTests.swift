import Foundation
import Testing
@testable import CrabWaypoints

struct AppModelTests {
    private let model = AppModel(location: LocationService(), store: WaypointStore(fileURL: temporaryFile()))

    private func receive(_ fix: LocationFix) {
        model.location.receive([fix], now: fix.timestamp)
    }

    @Test func waypointIsSavedAtTheCurrentFixAndStaysThere() throws {
        receive(makeFix(latitude: 37.8012, longitude: -122.5034))
        model.addWaypoint(now: start)
        receive(makeFix(at: 5, latitude: 37.9, longitude: -122.6))

        let waypoint = try #require(model.store.waypoints.first)
        #expect(waypoint.number == 1)
        #expect(waypoint.latitude == 37.8012)
        #expect(waypoint.longitude == -122.5034)
    }

    @Test func nothingIsSavedWithoutUsablePosition() {
        #expect(!model.canAddWaypoint)
        model.addWaypoint(now: start)

        receive(makeFix(accuracy: 3000))
        #expect(!model.canAddWaypoint)

        receive(makeFix(at: 1))
        model.location.checkSignal(now: start.addingTimeInterval(60))
        #expect(!model.canAddWaypoint)
        model.addWaypoint(now: start.addingTimeInterval(60))
        #expect(model.store.waypoints.isEmpty)
    }

    @Test func inaccurateFixNeedsConfirmationAndKeepsThePressedPosition() throws {
        let pressed = makeFix(accuracy: 80)
        receive(pressed)
        model.addWaypoint(now: start)
        #expect(model.store.waypoints.isEmpty)
        #expect(model.alert == .confirmInaccurateWaypoint(pressed, uncertainty: 80))

        receive(makeFix(at: 4, latitude: 37.9))
        model.save(pressed)
        #expect(try #require(model.store.waypoints.first).latitude == pressed.latitude)
    }

    @Test func togglingFavoriteUpdatesTheDestinationWithoutStoppingNavigation() throws {
        receive(makeFix())
        model.addWaypoint(now: start)
        let waypoint = try #require(model.store.waypoints.first)
        model.navigate(to: waypoint)

        model.toggleFavorite(waypoint)
        #expect(model.destination?.isFavorite == true)
        model.toggleFavorite(try #require(model.destination))
        #expect(model.destination?.isFavorite == false)
    }

    @Test func favoritesAreYellowEvenAsTheDestination() {
        for isDestination in [false, true] {
            #expect(WaypointStyle(isFavorite: true, isDestination: isDestination).fill == Theme.favoriteUI)
            #expect(WaypointStyle(isFavorite: false, isDestination: isDestination).fill != Theme.favoriteUI)
        }
    }

    @Test func onlyOneDestinationAtATime() {
        receive(makeFix())
        model.addWaypoint(now: start)
        model.addWaypoint(now: start)
        let (first, second) = (model.store.waypoints[0], model.store.waypoints[1])

        model.selectedID = first.id
        model.navigate(to: first)
        #expect(model.destination == first)
        #expect(model.selectedID == nil)

        model.navigate(to: second)
        #expect(model.destination == second)

        model.stopNavigation()
        #expect(model.destination == nil)
        #expect(model.estimate == nil)
    }

    @Test func removingTheDestinationStopsNavigation() {
        receive(makeFix())
        model.addWaypoint(now: start)
        model.addWaypoint(now: start)
        let (first, second) = (model.store.waypoints[0], model.store.waypoints[1])

        model.navigate(to: second)
        model.remove(first)
        #expect(model.destination?.id == second.id)
        #expect(model.destination?.number == 1)

        model.selectedID = second.id
        model.remove(second)
        #expect(model.destination == nil)
        #expect(model.selectedID == nil)
        #expect(model.store.waypoints.isEmpty)
    }
}
