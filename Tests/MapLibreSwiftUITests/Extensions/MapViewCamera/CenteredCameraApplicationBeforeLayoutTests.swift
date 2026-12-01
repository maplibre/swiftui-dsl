import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct CenteredCameraApplicationBeforeLayoutTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)

    init() {
        given(map).frame.willReturn(.zero)
    }

    @Test(
        "Before layout, a centered camera forwards its coordinate, zoom, direction, and animation to MapLibre",
        arguments: [false, true]
    )
    func forwardCenter(animated: Bool) {
        // Prepare the camera update state.
        let coordinate = CLLocationCoordinate2D(latitude: 48, longitude: 16)

        // Apply the camera configuration.
        map.apply(camera: .center(coordinate, zoom: 12, direction: 82), animated: animated)

        // Verify the native camera updates.
        verify(map).setCenter(
            .value(coordinate),
            zoomLevel: .value(12),
            direction: .value(82),
            animated: .value(animated)
        )
        .called(1)
    }

    @Test("Before layout, a centered camera stops user tracking")
    func stopTracking() {
        // Apply the camera configuration.
        map.apply(camera: .default(), animated: false)

        // Verify the native camera updates.
        verify(map).userTrackingMode(newValue: .value(.none)).setCalled(1)
    }

    @Test("Before layout, a centered camera applies its pitch and then restores the minimum pitch")
    func restoreMinimumPitch() {
        // Prepare the camera update state.
        var pitches: [CGFloat] = []
        when(map).minimumPitch(newValue: .value(30)).performOnSet { pitches.append(30) }
        when(map).minimumPitch(newValue: .value(5)).performOnSet { pitches.append(5) }
        let camera = MapViewCamera.center(
            .init(),
            zoom: 10,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: false)

        // Verify the native camera updates.
        #expect(pitches == [30, 5])
        verify(map).minimumPitch(newValue: .any).setCalled(2)
    }

    @Test("Before layout, a centered camera applies its pitch and then restores the maximum pitch")
    func restoreMaximumPitch() {
        // Prepare the camera update state.
        var pitches: [CGFloat] = []
        when(map).maximumPitch(newValue: .value(30)).performOnSet { pitches.append(30) }
        when(map).maximumPitch(newValue: .value(45)).performOnSet { pitches.append(45) }
        let camera = MapViewCamera.center(
            .init(),
            zoom: 10,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: false)

        // Verify the native camera updates.
        #expect(pitches == [30, 45])
        verify(map).maximumPitch(newValue: .any).setCalled(2)
    }

    @Test("Before layout, a centered camera does not set zoom independently of its center")
    func omitZoomSetter() {
        // Apply the camera configuration.
        map.apply(camera: .default(), animated: true)

        // Verify the native camera updates.
        verify(map).setZoomLevel(.any, animated: .any).called(0)
    }
}
