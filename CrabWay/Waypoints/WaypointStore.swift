import Foundation
import Observation

/// The saved waypoints, kept in one JSON file on the device.
///
/// Every change is written to disk before it shows in `waypoints`, so what is on screen is always
/// saved. Writes are atomic: closing the app mid-write leaves the previous file intact.
@Observable
final class WaypointStore {
    private struct Contents: Codable {
        var version = 1
        /// Stored separately so that deleting the newest waypoint doesn't free up its number.
        var nextNumber = 1
        var waypoints: [Waypoint] = []
    }

    enum StoreError: Error {
        case existingFileUnreadable
    }

    /// In creation order.
    var waypoints: [Waypoint] { contents.waypoints }
    /// True when a saved file existed but couldn't be read at launch.
    private(set) var failedToLoad = false

    private var contents = Contents()
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var isBlocked = false

    static var defaultFileURL: URL {
        .applicationSupportDirectory.appending(path: "waypoints.json")
    }

    init(fileURL: URL = WaypointStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    @discardableResult
    func add(_ fix: LocationFix, createdAt: Date = .now) throws -> Waypoint {
        let waypoint = Waypoint(
            id: UUID(),
            number: contents.nextNumber,
            latitude: fix.latitude,
            longitude: fix.longitude,
            accuracy: fix.accuracy,
            createdAt: createdAt
        )
        var updated = contents
        updated.waypoints.append(waypoint)
        updated.nextNumber += 1
        try save(updated)
        return waypoint
    }

    func remove(_ id: Waypoint.ID) throws {
        var updated = contents
        updated.waypoints.removeAll { $0.id == id }
        try save(updated)
    }

    private func save(_ updated: Contents) throws {
        guard !isBlocked else { throw StoreError.existingFileUnreadable }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(updated).write(to: fileURL, options: .atomic)
        contents = updated
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            contents = try JSONDecoder().decode(Contents.self, from: Data(contentsOf: fileURL))
            let highestUsed = contents.waypoints.map(\.number).max() ?? 0
            contents.nextNumber = max(contents.nextNumber, highestUsed + 1)
        } catch {
            failedToLoad = true
            // Set the file aside for recovery. If even that fails, refuse to save over it.
            let backup = fileURL.deletingLastPathComponent()
                .appending(path: "waypoints-unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            do {
                try FileManager.default.moveItem(at: fileURL, to: backup)
            } catch {
                isBlocked = true
            }
        }
    }
}
