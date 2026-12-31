import MapKit
import SwiftUI

/// The map with the user's position, waypoints and route line. It only displays GPS data and never changes it.
struct WaypointMapView: UIViewRepresentable {
    let fix: LocationFix?
    let isPositionUnreliable: Bool
    let heading: Double?
    let waypoints: [Waypoint]
    let destination: Waypoint?
    @Binding var selectedID: Waypoint.ID?
    /// Whether the map stays centered on the user. Turns off when the user drags the map.
    @Binding var isFollowing: Bool

    func makeCoordinator() -> MapCoordinator {
        MapCoordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let configuration = MKStandardMapConfiguration(elevationStyle: .flat)
        configuration.pointOfInterestFilter = MKPointOfInterestFilter(including: [.marina])
        map.preferredConfiguration = configuration
        // Always north-up, so a pinch with wet hands can't turn the map.
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.register(UserMarkerView.self, forAnnotationViewWithReuseIdentifier: MapCoordinator.userReuseID)
        map.register(WaypointMarkerView.self, forAnnotationViewWithReuseIdentifier: MapCoordinator.waypointReuseID)
        map.delegate = context.coordinator
        context.coordinator.observeGestures(on: map)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.update(map, with: self)
    }
}

final class MapCoordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
    static let userReuseID = "user"
    static let waypointReuseID = "waypoint"

    /// Width of the area shown when the map first centers on the user, in meters.
    private static let initialSpan = 1500.0
    /// Recentering from further out than this also zooms back in.
    private static let maxSpanForRecenter = 30_000.0

    private var parent: WaypointMapView
    private var user: UserAnnotation?
    private var routeLines: [MKPolyline] = []
    private var drawnRoute: (start: CLLocationCoordinate2D, destinationID: Waypoint.ID)?
    private var wasFollowing = false
    private var isPinching = false

    init(_ parent: WaypointMapView) {
        self.parent = parent
    }

    func update(_ map: MKMapView, with parent: WaypointMapView) {
        let old = self.parent
        self.parent = parent

        updateWaypoints(on: map)
        if old.selectedID != parent.selectedID || old.destination?.id != parent.destination?.id
            || old.waypoints != parent.waypoints {
            refreshWaypointMarkers(on: map)
        }
        updateUser(on: map)
        updateRoute(on: map)
    }

    // MARK: User position

    private func updateUser(on map: MKMapView) {
        guard let fix = parent.fix else {
            if let user { map.removeAnnotation(user) }
            user = nil
            wasFollowing = false
            return
        }

        if let user {
            if user.coordinate.latitude != fix.latitude || user.coordinate.longitude != fix.longitude {
                user.coordinate = fix.coordinate
            }
            (map.view(for: user) as? UserMarkerView)?.update(heading: parent.heading, isUnreliable: parent.isPositionUnreliable)
        } else {
            let annotation = UserAnnotation(coordinate: fix.coordinate)
            user = annotation
            map.addAnnotation(annotation)
        }
        follow(fix.coordinate, on: map)
    }

    private func follow(_ coordinate: CLLocationCoordinate2D, on map: MKMapView) {
        // Never fight the user's fingers. A map without a size yet can't be positioned.
        guard !isPinching, !map.bounds.isEmpty else { return }
        let justStarted = parent.isFollowing && !wasFollowing
        wasFollowing = parent.isFollowing
        guard parent.isFollowing else { return }

        let visibleMeters = map.visibleMapRect.width / MKMapPointsPerMeterAtLatitude(map.centerCoordinate.latitude)
        if justStarted, visibleMeters > Self.maxSpanForRecenter {
            // Not animated, because following the next GPS fix would cut the zoom short.
            map.setRegion(
                MKCoordinateRegion(center: coordinate, latitudinalMeters: Self.initialSpan, longitudinalMeters: Self.initialSpan),
                animated: false
            )
        } else if offsetFromCenter(of: coordinate, on: map) >= 1 {
            map.setCenter(coordinate, animated: true)
        }
    }

    /// Distance on screen, in points, between a coordinate and the center of the map.
    private func offsetFromCenter(of coordinate: CLLocationCoordinate2D, on map: MKMapView) -> CGFloat {
        let point = map.convert(coordinate, toPointTo: map)
        let center = map.convert(map.centerCoordinate, toPointTo: map)
        return hypot(point.x - center.x, point.y - center.y)
    }

    // MARK: Waypoints

    private func updateWaypoints(on map: MKMapView) {
        let shown = map.annotations.compactMap { $0 as? WaypointAnnotation }
        let shownIDs = Set(shown.map(\.id))
        let currentIDs = Set(parent.waypoints.map(\.id))
        guard shownIDs != currentIDs else { return }
        map.removeAnnotations(shown.filter { !currentIDs.contains($0.id) })
        map.addAnnotations(parent.waypoints.filter { !shownIDs.contains($0.id) }.map(WaypointAnnotation.init))
    }

    private func refreshWaypointMarkers(on map: MKMapView) {
        for case let annotation as WaypointAnnotation in map.annotations {
            if let view = map.view(for: annotation) as? WaypointMarkerView {
                configure(view, for: annotation)
            }
        }
    }

    private func configure(_ view: WaypointMarkerView, for annotation: WaypointAnnotation) {
        guard let waypoint = parent.waypoints.first(where: { $0.id == annotation.id }) else { return }
        view.update(
            with: waypoint,
            isSelected: waypoint.id == parent.selectedID,
            isDestination: waypoint.id == parent.destination?.id
        )
        view.onActivate = { [weak self] in self?.parent.selectedID = waypoint.id }
    }

    // MARK: Route line

    private func updateRoute(on map: MKMapView) {
        guard let fix = parent.fix, let destination = parent.destination else {
            map.removeOverlays(routeLines)
            routeLines = []
            drawnRoute = nil
            return
        }
        if let drawnRoute, drawnRoute.destinationID == destination.id,
           drawnRoute.start.latitude == fix.latitude, drawnRoute.start.longitude == fix.longitude {
            return
        }

        // A white line under an orange one, which stays visible over both water and land.
        let ends = [fix.coordinate, destination.coordinate]
        let outline = MKPolyline(coordinates: ends, count: ends.count)
        let line = MKPolyline(coordinates: ends, count: ends.count)
        let old = routeLines
        routeLines = [outline, line]
        drawnRoute = (fix.coordinate, destination.id)
        // Add the new lines before removing the old ones so the route doesn't blink.
        map.addOverlays(routeLines, level: .aboveLabels)
        map.removeOverlays(old)
    }

    // MARK: Gestures

    func observeGestures(on map: MKMapView) {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(didPan))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(didPinch))
        let tap = UITapGestureRecognizer(target: self, action: #selector(didTap))
        for recognizer in [pan, pinch, tap] {
            recognizer.delegate = self
            recognizer.cancelsTouchesInView = false
            map.addGestureRecognizer(recognizer)
        }
    }

    /// Replaces MapKit's own selection, which can pick the wrong one of two overlapping markers.
    @objc private func didTap(_ recognizer: UITapGestureRecognizer) {
        guard let map = recognizer.view as? MKMapView else { return }
        parent.selectedID = MarkerPicker.pick(
            at: recognizer.location(in: map),
            from: parent.waypoints.map { ($0.id, map.convert($0.coordinate, toPointTo: map)) },
            selected: parent.selectedID
        )
    }

    @objc private func didPan(_ recognizer: UIPanGestureRecognizer) {
        if recognizer.state == .began { parent.isFollowing = false }
    }

    @objc private func didPinch(_ recognizer: UIPinchGestureRecognizer) {
        switch recognizer.state {
        case .began:
            isPinching = true
        case .ended, .cancelled, .failed:
            isPinching = false
            // Zooming keeps following, unless the pinch also moved the map well away from the user.
            if let map = recognizer.view as? MKMapView, let fix = parent.fix,
               offsetFromCenter(of: fix.coordinate, on: map) > 60 {
                parent.isFollowing = false
            }
        default:
            break
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }

    // MARK: MKMapViewDelegate

    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        switch annotation {
        case is UserAnnotation:
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: Self.userReuseID, for: annotation)
            (view as? UserMarkerView)?.update(heading: parent.heading, isUnreliable: parent.isPositionUnreliable)
            return view
        case let annotation as WaypointAnnotation:
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: Self.waypointReuseID, for: annotation)
            if let view = view as? WaypointMarkerView { configure(view, for: annotation) }
            return view
        default:
            return nil
        }
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let isOutline = line === routeLines.first
        let renderer = MKPolylineRenderer(polyline: line)
        renderer.strokeColor = isOutline ? .white : Theme.navigationUI
        renderer.lineWidth = isOutline ? 9 : 5
        renderer.lineCap = .round
        return renderer
    }
}
