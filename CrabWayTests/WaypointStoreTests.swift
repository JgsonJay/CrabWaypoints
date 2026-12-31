import Foundation
import Testing
@testable import CrabWay

struct WaypointStoreTests {
    private let file = temporaryFile()

    @Test func numbersStayStableAfterDeletion() throws {
        let store = WaypointStore(fileURL: file)
        for _ in 1...3 { try store.add(makeFix()) }
        try store.remove(store.waypoints[1].id)
        #expect(store.waypoints.map(\.number) == [1, 3])
        try store.add(makeFix())
        #expect(store.waypoints.map(\.number) == [1, 3, 4])
    }

    @Test func numberOfDeletedNewestWaypointIsNotReusedAfterRelaunch() throws {
        let store = WaypointStore(fileURL: file)
        for _ in 1...3 { try store.add(makeFix()) }
        try store.remove(store.waypoints[2].id)

        let relaunched = WaypointStore(fileURL: file)
        try relaunched.add(makeFix())
        #expect(relaunched.waypoints.map(\.number) == [1, 2, 4])
    }

    @Test func everythingSurvivesRelaunch() throws {
        let store = WaypointStore(fileURL: file)
        try store.add(makeFix(latitude: 37.123456789012, longitude: -122.987654321098, accuracy: 3.5))
        try store.add(makeFix(latitude: -45.5, longitude: 170.25))
        let relaunched = WaypointStore(fileURL: file)
        #expect(relaunched.waypoints == store.waypoints)
        #expect(!relaunched.failedToLoad)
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
