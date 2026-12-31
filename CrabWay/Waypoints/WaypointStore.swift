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
        var waypoints: [Waypoint] = []

        /// Numbers the waypoints 1, 2, 3… in creation order, leaving no gaps.
        mutating func renumber() {
            for index in waypoints.indices {
                waypoints[index].number = index + 1
            }
        }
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
            number: contents.waypoints.count + 1,
            latitude: fix.latitude,
            longitude: fix.longitude,
            accuracy: fix.accuracy,
            createdAt: createdAt
        )
        var updated = contents
        updated.waypoints.append(waypoint)
        try save(updated)
        return waypoint
    }

    /// Removes a waypoint and moves the numbers after it down by one.
    func remove(_ id: Waypoint.ID) throws {
        var updated = contents
        updated.waypoints.removeAll { $0.id == id }
        updated.renumber()
        try save(updated)
    }

    func setFavorite(_ isFavorite: Bool, for id: Waypoint.ID) throws {
        var updated = contents
        guard let index = updated.waypoints.firstIndex(where: { $0.id == id }) else { return }
        updated.waypoints[index].isFavorite = isFavorite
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
            // Earlier versions left gaps when a waypoint was removed.
            contents.renumber()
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
