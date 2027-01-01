import CoreGraphics
import Foundation

/// Decides which waypoint a tap on the map means.
enum MarkerPicker {
    /// How far from a marker's center a tap still counts, in points.
    static let tapRadius: CGFloat = 32
    /// Markers closer together than this can't be told apart by tapping, so repeated taps cycle through them.
    static let stackRadius: CGFloat = 10

    /// The nearest marker to the tap, or the next one in its stack if that marker is already selected.
    static func pick(
        at tap: CGPoint, from markers: [(id: Waypoint.ID, center: CGPoint)], selected: Waypoint.ID?
    ) -> Waypoint.ID? {
        let nearest = markers.min { distance($0.center, tap) < distance($1.center, tap) }
        guard let nearest, distance(nearest.center, tap) <= tapRadius else { return nil }

        let stack = markers.filter { distance($0.center, nearest.center) <= stackRadius }
        guard let index = stack.firstIndex(where: { $0.id == selected }) else { return nearest.id }
        return stack[(index + 1) % stack.count].id
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
