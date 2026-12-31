import SwiftUI

struct NavigationPanel: View {
    let waypoint: Waypoint
    /// `nil` while the user's position is unknown.
    let estimate: NavigationEstimate?
    @Binding var units: UnitSystem
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                WaypointBadge(waypoint: waypoint, isDestination: true)
                Text("Navigating to #\(waypoint.number)")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onStop) {
                    Text("Stop")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(minWidth: 76, minHeight: 48)
                        .background(Theme.navigation, in: .capsule)
                }
                .accessibilityLabel("Stop navigation")
            }
            HStack(alignment: .top, spacing: 12) {
                Button { units = units.toggled } label: {
                    metric("Distance", value: distanceText, symbol: "arrow.left.arrow.right")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Distance, \(distanceText)")
                .accessibilityHint("Switches between metric and imperial units")

                metric("Time left", value: arrivalText)
                    .accessibilityElement(children: .combine)
            }
        }
        .panelStyle()
    }

    private func metric(_ title: String, value: String, symbol: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text(title)
                if let symbol { Image(systemName: symbol).imageScale(.small) }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            Text(value)
                .font(.title.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 38)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    private var distanceText: String {
        estimate.map { Formatting.distance($0.distance, units: units) } ?? "–"
    }

    private var arrivalText: String {
        switch estimate?.arrival {
        case .time(let seconds): Formatting.duration(seconds)
        case .arrived: "Arrived"
        case .waitingForMovement: "Waiting for movement"
        case .lowAccuracy: "Low GPS accuracy"
        case .signalLost: "GPS signal lost"
        case nil: "Waiting for GPS"
        }
    }
}

struct WaypointBadge: View {
    let waypoint: Waypoint
    let isDestination: Bool

    private var style: WaypointStyle {
        WaypointStyle(isFavorite: waypoint.isFavorite, isDestination: isDestination)
    }

    var body: some View {
        Text("\(waypoint.number)")
            .font(.system(size: 18, weight: .heavy))
            .foregroundStyle(Color(uiColor: style.ink))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(4)
            .frame(width: 40, height: 40)
            .background(Color(uiColor: style.fill), in: .circle)
            .accessibilityHidden(true)
    }
}
