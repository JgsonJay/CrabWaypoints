import SwiftUI

/// Each color has one meaning: blue is you, navy is a saved waypoint, yellow is a favorite, orange is
/// active navigation.
enum Theme {
    static let userUI = UIColor(red: 0.00, green: 0.35, blue: 1.00, alpha: 1)
    static let staleUserUI = UIColor(white: 0.45, alpha: 1)
    static let waypointUI = UIColor(red: 0.06, green: 0.12, blue: 0.26, alpha: 1)
    static let favoriteUI = UIColor(red: 1.00, green: 0.80, blue: 0.00, alpha: 1)
    static let navigationUI = UIColor(red: 0.80, green: 0.25, blue: 0.00, alpha: 1)

    static let waypoint = Color(uiColor: waypointUI)
    static let favorite = Color(uiColor: favoriteUI)
    static let navigation = Color(uiColor: navigationUI)
    /// Opaque, because see-through panels wash out in sunlight.
    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
}

/// Colors of a waypoint's numbered circle, on the map and in panels.
struct WaypointStyle: Equatable {
    let fill: UIColor
    /// For the number and the circle's outline.
    let ink: UIColor

    init(isFavorite: Bool, isDestination: Bool) {
        // A favorite stays yellow as the destination, where its ring turns orange instead.
        // White on yellow is unreadable in sunlight, so its number is navy.
        fill = isFavorite ? Theme.favoriteUI : isDestination ? Theme.navigationUI : Theme.waypointUI
        ink = isFavorite ? Theme.waypointUI : .white
    }
}

extension View {
    func panelStyle() -> some View {
        padding(16).raised(on: Theme.panel, in: .rect(cornerRadius: 20))
    }

    /// The shadow goes on the background only, so it doesn't blur text and buttons on top.
    func raised(on color: Color, in shape: some Shape) -> some View {
        background {
            shape.fill(color).shadow(color: .black.opacity(0.3), radius: 7, y: 2)
        }
    }
}
