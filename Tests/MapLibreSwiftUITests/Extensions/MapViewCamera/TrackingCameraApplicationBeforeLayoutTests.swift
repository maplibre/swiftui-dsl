import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct TrackingCameraApplicationBeforeLayoutTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)

    init() {
        given(map).frame.willReturn(.zero)
    }

    @Test("Before layout, location tracking sets the native tracking mode to follow")
    func follow() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).userTrackingMode(newValue: .value(.follow)).setCalled(1)
    }

    @Test("Before layout, location tracking sets the requested zoom")
    func followZoom() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("Before layout, heading tracking sets the native tracking mode to follow with heading")
    func heading() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithHeading(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).userTrackingMode(newValue: .value(.followWithHeading)).setCalled(1)
    }

    @Test("Before layout, heading tracking sets the requested zoom")
    func headingZoom() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithHeading(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("Before layout, course tracking sets the native tracking mode to follow with course")
    func course() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithCourse(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).userTrackingMode(newValue: .value(.followWithCourse)).setCalled(1)
    }

    @Test("Before layout, course tracking sets the requested zoom")
    func courseZoom() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithCourse(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("Before layout, location tracking sets the requested direction")
    func followDirection() {
        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8, direction: 82), animated: true)

        // Verify the native camera updates.
        verify(map).direction(newValue: .value(82)).setCalled(1)
    }
}
