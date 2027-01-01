import SwiftUI

/// Explains a GPS problem. Shows nothing while GPS is working well.
struct LocationBanner: View {
    let location: LocationService
    let units: UnitSystem
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let message {
            HStack(spacing: 12) {
                Image(systemName: message.symbol)
                    .font(.title3.bold())
                Text(message.text)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let button = message.button {
                    Button(action: button.action) {
                        Text(button.title)
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.white, in: .capsule)
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            .raised(on: Color(white: 0.12), in: .rect(cornerRadius: 16))
        }
    }

    private struct Message {
        var symbol: String
        var text: String
        var button: (title: String, action: () -> Void)?
    }

    private var message: Message? {
        switch location.access {
        case .denied:
            return Message(
                symbol: "location.slash.fill",
                text: "Location is off. Turn it on to save and find waypoints.",
                button: ("Settings", {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                })
            )
        case .approximate:
            return Message(
                symbol: "location.slash.fill",
                text: "Precise Location is off. Waypoints need your exact position.",
                button: ("Turn On", location.requestPreciseLocation)
            )
        case .undetermined, .precise:
            break
        }
        guard let fix = location.fix else {
            return Message(symbol: "location.magnifyingglass", text: "Finding your GPS position…")
        }
        if location.isStale {
            return Message(symbol: "antenna.radiowaves.left.and.right.slash", text: "GPS signal lost. Showing your last known position.")
        }
        if fix.accuracy > LocationPolicy.goodAccuracy {
            let error = Formatting.distance(fix.accuracy, units: units)
            return Message(symbol: "exclamationmark.triangle.fill", text: "Low GPS accuracy (±\(error))")
        }
        return nil
    }
}
