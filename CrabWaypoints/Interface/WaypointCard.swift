import SwiftUI

/// Controls for the waypoint the user tapped.
struct WaypointCard: View {
    let waypoint: Waypoint
    let distance: String?
    let isDestination: Bool
    let onToggleFavorite: () -> Void
    let onRemove: () -> Void
    let onNavigate: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                WaypointBadge(waypoint: waypoint, isDestination: isDestination)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Waypoint \(waypoint.number)")
                        .font(.headline)
                    if let distance {
                        Text("\(distance) away")
                            .font(.subheadline.weight(.medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onToggleFavorite) {
                    Image(systemName: waypoint.isFavorite ? "star.fill" : "star")
                        .font(.title3.bold())
                        .foregroundStyle(waypoint.isFavorite ? Theme.waypoint : .primary)
                        .frame(width: 48, height: 48)
                        .background(waypoint.isFavorite ? Theme.favorite : Color(uiColor: .tertiarySystemFill), in: .circle)
                }
                .accessibilityLabel("Favorite")
                .accessibilityValue(waypoint.isFavorite ? "On" : "Off")
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Close")
            }
            HStack(spacing: 12) {
                Button(action: onRemove) {
                    Label("Remove", systemImage: "trash")
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 14))
                }
                Button(action: onNavigate) {
                    Label(isDestination ? "Navigating" : "Navigate", systemImage: "location.north.line.fill")
                        .foregroundStyle(isDestination ? Color.primary : .white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(isDestination ? .clear : Theme.navigation, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .allowsHitTesting(!isDestination)
            }
            .font(.headline)
        }
        .panelStyle()
    }
}
