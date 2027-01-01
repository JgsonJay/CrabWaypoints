import Foundation
import Testing
@testable import CrabWaypoints

struct WaypointStoreTests {
    private let file = temporaryFile()

    @Test(arguments: 0..<3)
    func removingAnyOfThreeLeavesOneAndTwoInOrder(removed: Int) throws {
        let store = WaypointStore(fileURL: file)
        for latitude in [10.0, 20, 30] { try store.add(makeFix(latitude: latitude)) }
        var expected = store.waypoints
        expected.remove(at: removed)

        try store.remove(store.waypoints[removed].id)
        for waypoints in [store.waypoints, WaypointStore(fileURL: file).waypoints] {
            #expect(waypoints.map(\.number) == [1, 2])
            #expect(waypoints.map(\.id) == expected.map(\.id))
            #expect(waypoints.map(\.latitude) == expected.map(\.latitude))
        }

        #expect(try store.add(makeFix()).number == 3)
    }

    @Test func numberingRestartsAfterRemovingEverything() throws {
        let store = WaypointStore(fileURL: file)
        for _ in 1...2 { try store.add(makeFix()) }
        for waypoint in store.waypoints { try store.remove(waypoint.id) }
        #expect(try store.add(makeFix()).number == 1)
    }

    @Test func everythingSurvivesRelaunch() throws {
        let store = WaypointStore(fileURL: file)
        try store.add(makeFix(latitude: 37.123456789012, longitude: -122.987654321098, accuracy: 3.5))
        try store.add(makeFix(latitude: -45.5, longitude: 170.25))
        let relaunched = WaypointStore(fileURL: file)
        #expect(relaunched.waypoints == store.waypoints)
        #expect(!relaunched.failedToLoad)
    }

    @Test func favoritesSurviveRelaunchAndChangeNothingElse() throws {
        let store = WaypointStore(fileURL: file)
        for _ in 1...3 { try store.add(makeFix()) }
        let before = store.waypoints
        try store.setFavorite(true, for: before[1].id)

        let relaunched = WaypointStore(fileURL: file)
        #expect(relaunched.waypoints.map(\.isFavorite) == [false, true, false])
        #expect(relaunched.waypoints.map(\.id) == before.map(\.id))
        #expect(relaunched.waypoints.map(\.number) == [1, 2, 3])

        try relaunched.setFavorite(false, for: before[1].id)
        #expect(WaypointStore(fileURL: file).waypoints == before)
    }

    /// Exactly what the first version of the app wrote, with a gap in the numbers and no favorites.
    /// Existing users must not lose their waypoints.
    @Test func fileFromFirstVersionStillLoads() throws {
        let saved = """
        {"nextNumber":4,"version":1,"waypoints":[
        {"number":1,"latitude":37.815,"id":"B155A3EE-AADF-4BE9-9FE6-907584BE3FB2","longitude":-122.45,"accuracy":5,"createdAt":820445921.021403},
        {"number":3,"latitude":37.8175,"id":"EB256785-8C89-41A0-8149-F1D3A7041FF3","longitude":-122.446,"accuracy":5,"createdAt":820445943.37136}]}
        """
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(saved.utf8).write(to: file)

        let store = WaypointStore(fileURL: file)
        #expect(!store.failedToLoad)
        #expect(store.waypoints.map(\.number) == [1, 2])
        #expect(store.waypoints.map(\.latitude) == [37.815, 37.8175])
        #expect(store.waypoints.allSatisfy { !$0.isFavorite })
        #expect(try store.add(makeFix()).number == 3)
    }

    @Test func damagedFileIsSetAsideNotOverwritten() throws {
        let folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let damaged = Data("not json".utf8)
        try damaged.write(to: file)

        let store = WaypointStore(fileURL: file)
        #expect(store.failedToLoad)
        try store.add(makeFix())

        let backups = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("waypoints-unreadable") }
        #expect(backups.count == 1)
        #expect(try Data(contentsOf: #require(backups.first)) == damaged)
    }

    @Test func failedSaveLeavesWaypointsUnchanged() throws {
        // A file where the folder should be makes every save fail.
        let blocker = temporaryFile()
        try FileManager.default.createDirectory(at: blocker.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: blocker)
        let store = WaypointStore(fileURL: blocker.appending(path: "waypoints.json"))
        #expect(throws: (any Error).self) { try store.add(makeFix()) }
        #expect(store.waypoints.isEmpty)
    }
}
