import MapKit

final class UserAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D

    init(coordinate: CLLocationCoordinate2D) {
        self.coordinate = coordinate
    }
}

/// The user's position: a circle, with a triangle behind it pointing in the direction of travel.
final class UserMarkerView: MKAnnotationView {
    private let halo = CALayer()
    private let circle = CALayer()
    private let pointer = UIView()
    private let triangle = CAShapeLayer()
    private var heading: Double?

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 72, height: 72)
        // Taps go through to a waypoint underneath, such as one that was just added here.
        isUserInteractionEnabled = false
        isEnabled = false
        displayPriority = .required
        collisionMode = .none
        zPriority = .min

        let center = CGPoint(x: 36, y: 36)
        halo.frame = CGRect(x: center.x - 25, y: center.y - 25, width: 50, height: 50)
        halo.cornerRadius = 25
        layer.addSublayer(halo)

        pointer.frame = bounds
        pointer.alpha = 0
        let path = UIBezierPath()
        path.move(to: CGPoint(x: center.x, y: 1))
        path.addLine(to: CGPoint(x: center.x + 16, y: center.y - 5))
        path.addLine(to: CGPoint(x: center.x - 16, y: center.y - 5))
        path.close()
        triangle.path = path.cgPath
        triangle.strokeColor = UIColor.white.cgColor
        triangle.lineWidth = 2.5
        triangle.lineJoin = .round
        pointer.layer.addSublayer(triangle)
        addSubview(pointer)

        circle.frame = CGRect(x: center.x - 14, y: center.y - 14, width: 28, height: 28)
        circle.cornerRadius = 14
        circle.borderColor = UIColor.white.cgColor
        circle.borderWidth = 3.5
        circle.shadowOpacity = 0.35
        circle.shadowRadius = 2
        circle.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(circle)

        isAccessibilityElement = true
        accessibilityLabel = "Your location"
        update(heading: nil, isUnreliable: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// `heading` is degrees clockwise from north, or `nil` when not moving. The map is always north-up.
    /// The marker turns grey when `isUnreliable`.
    func update(heading: Double?, isUnreliable: Bool) {
        let color = isUnreliable ? Theme.staleUserUI : Theme.userUI
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        halo.backgroundColor = color.withAlphaComponent(0.22).cgColor
        circle.backgroundColor = color.cgColor
        triangle.fillColor = color.cgColor
        CATransaction.commit()
        accessibilityValue = if isUnreliable { "Position is not current or not accurate" } else if heading != nil { "Moving" } else { "Stationary" }

        guard heading != self.heading else { return }
        let wasHidden = self.heading == nil
        self.heading = heading

        if let heading {
            let rotation = CGAffineTransform(rotationAngle: heading * .pi / 180)
            // Appear already pointing the right way instead of swinging around from north.
            if wasHidden { pointer.transform = rotation }
            UIView.animate(withDuration: 0.4, delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
                self.pointer.transform = rotation
                self.pointer.alpha = 1
            }
        } else {
            UIView.animate(withDuration: 0.3, delay: 0, options: .beginFromCurrentState) {
                self.pointer.alpha = 0
            }
        }
    }
}
