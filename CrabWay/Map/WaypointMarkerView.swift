import MapKit

final class WaypointAnnotation: NSObject, MKAnnotation {
    let waypoint: Waypoint
    var coordinate: CLLocationCoordinate2D { waypoint.coordinate }

    init(_ waypoint: Waypoint) {
        self.waypoint = waypoint
    }
}

/// A numbered circle at a saved waypoint. Larger and orange while it is the destination.
final class WaypointMarkerView: MKAnnotationView {
    /// Called when VoiceOver activates the marker. Touches are handled by the map; see `MarkerPicker`.
    var onActivate: (() -> Void)?

    private let halo = UIView()
    private let circle = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 60, height: 60)
        isEnabled = false
        displayPriority = .required
        collisionMode = .none
        canShowCallout = false

        addSubview(halo)
        circle.textColor = .white
        circle.textAlignment = .center
        circle.adjustsFontSizeToFitWidth = true
        circle.minimumScaleFactor = 0.5
        circle.baselineAdjustment = .alignCenters
        circle.layer.borderColor = UIColor.white.cgColor
        circle.clipsToBounds = true
        addSubview(circle)

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func accessibilityActivate() -> Bool {
        onActivate?()
        return onActivate != nil
    }

    func update(number: Int, isSelected: Bool, isDestination: Bool) {
        let diameter: CGFloat = isDestination || isSelected ? 42 : 34
        let color = isDestination ? Theme.navigationUI : Theme.waypointUI

        circle.text = "\(number)"
        circle.font = .systemFont(ofSize: diameter * 0.48, weight: .heavy)
        circle.backgroundColor = color
        circle.layer.borderWidth = 2.5
        resize(circle, to: diameter)

        halo.isHidden = !(isDestination || isSelected)
        halo.backgroundColor = UIColor.white.withAlphaComponent(0.6)
        halo.layer.borderColor = color.cgColor
        halo.layer.borderWidth = 3
        resize(halo, to: 58)

        zPriority = isSelected ? .max : isDestination ? MKAnnotationViewZPriority(rawValue: 750) : .defaultUnselected
        accessibilityLabel = "Waypoint \(number)"
        accessibilityValue = isDestination ? "Navigating here" : nil
    }

    private func resize(_ view: UIView, to diameter: CGFloat) {
        view.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        view.center = CGPoint(x: bounds.midX, y: bounds.midY)
        view.layer.cornerRadius = diameter / 2
    }
}
