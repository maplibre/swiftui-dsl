import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct TrackingCameraCompletionGuardTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)

    init() {
        given(map).frame.willReturn(CGRect(x: 0, y: 0, width: 320, height: 240))
        given(map).setUserTrackingMode(.any, animated: .any, completionHandler: .any)
            .willProduce { _, _, completion in completion?() }
    }

    @Test("After tracking finishes, a changed native tracking mode prevents a minimum pitch write", arguments: [
        MapViewCamera.trackUserLocation(pitch: 30),
        .trackUserLocationWithHeading(pitch: 30),
        .trackUserLocationWithCourse(pitch: 30),
    ])
    func skipChangedMinimum(camera: MapViewCamera) {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).minimumPitch(newValue: .any).setCalled(0)
    }

    @Test("After tracking finishes, a changed native tracking mode prevents a maximum pitch write", arguments: [
        MapViewCamera.trackUserLocation(pitch: 30),
        .trackUserLocationWithHeading(pitch: 30),
        .trackUserLocationWithCourse(pitch: 30),
    ])
    func skipChangedMaximum(camera: MapViewCamera) {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).maximumPitch(newValue: .any).setCalled(0)
    }
}
