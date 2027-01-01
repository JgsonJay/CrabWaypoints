import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel
    @State private var isFollowing = true
    @AppStorage("units") private var units = UnitSystem.deviceDefault
    @Environment(\.scenePhase) private var scenePhase

    private var location: LocationService { model.location }

    var body: some View {
        WaypointMapView(
            fix: location.fix,
            isPositionUnreliable: !model.canAddWaypoint,
            heading: location.motion.heading,
            waypoints: model.store.waypoints,
            destination: model.destination,
            selectedID: $model.selectedID,
            isFollowing: $isFollowing
        )
        .ignoresSafeArea()
        .overlay(alignment: .top) { topPanels }
        .overlay(alignment: .bottom) { bottomControls }
        .animation(.snappy(duration: 0.25), value: model.selectedID)
        .animation(.snappy(duration: 0.25), value: model.destination?.id)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sensoryFeedback(.success, trigger: model.store.waypoints.count) { old, new in new > old }
        .sensoryFeedback(.selection, trigger: model.store.waypoints.filter(\.isFavorite).count)
        .alert(alertTitle, isPresented: isAlertPresented, presenting: model.alert, actions: alertActions, message: alertMessage)
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: location.start()
            case .background: location.stop()
            default: break
            }
        }
        .onChange(of: model.destination == nil) { _, isIdle in
            // Keep the screen on while navigating.
            UIApplication.shared.isIdleTimerDisabled = !isIdle
        }
    }

    private var topPanels: some View {
        VStack(spacing: 8) {
            if let destination = model.destination {
                NavigationPanel(
                    waypoint: destination,
                    estimate: model.estimate,
                    units: $units,
                    onStop: model.stopNavigation
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            LocationBanner(location: location, units: units)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private var bottomControls: some View {
        VStack(spacing: 12) {
            recenterButton
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let waypoint = model.selectedWaypoint {
                WaypointCard(
                    waypoint: waypoint,
                    distance: location.fix.map { Formatting.distance($0.distance(to: waypoint.coordinate), units: units) },
                    isDestination: waypoint.id == model.destination?.id,
                    onToggleFavorite: { model.toggleFavorite(waypoint) },
                    onRemove: { model.alert = .confirmRemoval(waypoint) },
                    onNavigate: { model.navigate(to: waypoint) },
                    onClose: { model.selectedID = nil }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            addButton
        }
        .padding(.horizontal, 12)
        // Clear of the Apple Maps legal link, which must stay visible.
        .padding(.bottom, 26)
    }

    private var recenterButton: some View {
        Button { isFollowing = true } label: {
            Image(systemName: location.fix == nil ? "location.slash" : isFollowing ? "location.fill" : "location")
                .font(.title3.bold())
                .foregroundStyle(location.fix == nil ? Color.secondary : Color(uiColor: Theme.userUI))
                .frame(width: 54, height: 54)
                .raised(on: Theme.panel, in: .circle)
        }
        .disabled(location.fix == nil)
        .accessibilityLabel("Center on my location")
        .accessibilityValue(isFollowing ? "On" : "Off")
    }

    private var addButton: some View {
        Button { model.addWaypoint() } label: {
            Label("Add Waypoint", systemImage: "plus")
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 26)
                .frame(minHeight: 60)
                .raised(on: model.canAddWaypoint ? Theme.waypoint : Color(white: 0.42), in: .capsule)
                .overlay(Capsule().strokeBorder(.white, lineWidth: 2))
        }
        .disabled(!model.canAddWaypoint)
    }

    // MARK: Alerts

    private var isAlertPresented: Binding<Bool> {
        Binding { model.alert != nil } set: { if !$0 { model.alert = nil } }
    }

    private var alertTitle: String {
        switch model.alert {
        case .confirmInaccurateWaypoint: "Low GPS accuracy"
        case .confirmRemoval(let waypoint): "Remove waypoint \(waypoint.number)?"
        case .saveFailed: "Couldn't save the change"
        case .loadFailed: "Couldn't open your saved waypoints"
        case nil: ""
        }
    }

    @ViewBuilder
    private func alertActions(for alert: AppModel.Alert) -> some View {
        switch alert {
        case .confirmInaccurateWaypoint(let fix, _):
            Button("Save Anyway") { model.save(fix) }
            Button("Cancel", role: .cancel) {}
        case .confirmRemoval(let waypoint):
            Button("Remove", role: .destructive) { model.remove(waypoint) }
            Button("Cancel", role: .cancel) {}
        case .saveFailed, .loadFailed:
            Button("OK", role: .cancel) {}
        }
    }

    private func alertMessage(for alert: AppModel.Alert) -> some View {
        switch alert {
        case .confirmInaccurateWaypoint(_, let uncertainty):
            Text("This waypoint could be off by about \(Formatting.distance(uncertainty, units: units)).")
        case .confirmRemoval:
            Text("This location will be deleted from your phone.")
        case .saveFailed:
            Text("Your waypoints are unchanged. Check that your iPhone has free storage, then try again.")
        case .loadFailed:
            Text("The file was damaged. A copy was kept on this iPhone, and new waypoints will start from 1.")
        }
    }
}
