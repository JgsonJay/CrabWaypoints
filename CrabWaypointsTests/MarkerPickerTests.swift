import CoreGraphics
import Foundation
import Testing
@testable import CrabWaypoints

struct MarkerPickerTests {
    private let a = UUID(), b = UUID()

    @Test func nearestOfTwoOverlappingMarkersWins() {
        let markers = [(id: a, center: CGPoint(x: 100, y: 100)), (id: b, center: CGPoint(x: 115, y: 88))]
        #expect(MarkerPicker.pick(at: CGPoint(x: 92, y: 110), from: markers, selected: nil) == a)
        #expect(MarkerPicker.pick(at: CGPoint(x: 120, y: 80), from: markers, selected: nil) == b)
        #expect(MarkerPicker.pick(at: CGPoint(x: 120, y: 80), from: markers, selected: a) == b)
    }

    @Test func tapAwayFromMarkersSelectsNothing() {
        let markers = [(id: a, center: CGPoint(x: 100, y: 100))]
        #expect(MarkerPicker.pick(at: CGPoint(x: 200, y: 100), from: markers, selected: a) == nil)
        #expect(MarkerPicker.pick(at: .zero, from: [], selected: nil) == nil)
    }

    @Test func repeatedTapsCycleThroughStackedMarkers() {
        let spot = CGPoint(x: 100, y: 100)
        let markers = [(id: a, center: spot), (id: b, center: spot)]
        let first = MarkerPicker.pick(at: spot, from: markers, selected: nil)
        let second = MarkerPicker.pick(at: spot, from: markers, selected: first)
        #expect(Set([first, second]) == [a, b])
        #expect(MarkerPicker.pick(at: spot, from: markers, selected: second) == first)
    }

    @Test func tappingLoneSelectedMarkerKeepsItSelected() {
        let markers = [(id: a, center: CGPoint(x: 100, y: 100))]
        #expect(MarkerPicker.pick(at: CGPoint(x: 100, y: 100), from: markers, selected: a) == a)
    }
}
