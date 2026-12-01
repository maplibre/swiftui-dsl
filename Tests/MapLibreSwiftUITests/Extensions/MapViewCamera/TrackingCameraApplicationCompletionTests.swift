import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct TrackingCameraApplicationCompletionTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)

    init() {
        given(map).frame.willReturn(CGRect(x: 0, y: 0, width: 320, height: 240))
        given(map).setUserTrackingMode(.any, animated: .any, completionHandler: .any)
            .willProduce { _, _, completion in completion?() }
    }

    @Test("When the follow transition finishes, location tracking applies the requested zoom")
    func followZoom() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.follow)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("When the follow transition finishes, a changed tracking mode prevents the zoom update")
    func skipChangedFollowMode() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .any).setCalled(0)
    }

    @Test("When the heading transition finishes, heading tracking applies the requested zoom")
    func headingZoom() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithHeading)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithHeading(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("When the heading transition finishes, a changed tracking mode prevents the zoom update")
    func skipChangedHeadingMode() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithHeading(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .any).setCalled(0)
    }

    @Test("When the course transition finishes, course tracking applies the requested zoom")
    func courseZoom() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithCourse)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithCourse(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .value(8)).setCalled(1)
    }

    @Test("When the course transition finishes, a changed tracking mode prevents the zoom update")
    func skipChangedCourseMode() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithCourse(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).zoomLevel(newValue: .any).setCalled(0)
    }

    @Test("When the follow transition finishes, location tracking applies the requested direction")
    func followDirection() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.follow)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocation(zoom: 8, direction: 82), animated: true)

        // Verify the native camera updates.
        verify(map).direction(newValue: .value(82)).setCalled(1)
    }

    @Test("When the follow transition finishes, location tracking restores the requested minimum pitch")
    func followMinimumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.follow)
        let camera = MapViewCamera.trackUserLocation(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).minimumPitch(newValue: .value(5)).setCalled(1)
    }

    @Test("When the follow transition finishes, location tracking restores the requested maximum pitch")
    func followMaximumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.follow)
        let camera = MapViewCamera.trackUserLocation(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).maximumPitch(newValue: .value(45)).setCalled(1)
    }

    @Test("When the heading transition finishes, heading tracking restores the requested minimum pitch")
    func headingMinimumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithHeading)
        let camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).minimumPitch(newValue: .value(5)).setCalled(1)
    }

    @Test("When the heading transition finishes, heading tracking restores the requested maximum pitch")
    func headingMaximumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithHeading)
        let camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).maximumPitch(newValue: .value(45)).setCalled(1)
    }

    @Test("When the course transition finishes, course tracking restores the requested minimum pitch")
    func courseMinimumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithCourse)
        let camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).minimumPitch(newValue: .value(5)).setCalled(1)
    }

    @Test("When the course transition finishes, course tracking restores the requested maximum pitch")
    func courseMaximumPitch() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithCourse)
        let camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: 8,
            pitch: 30,
            pitchRange: .freeWithinRange(minimum: 5, maximum: 45)
        )

        // Apply the camera configuration.
        map.apply(camera: camera, animated: true)

        // Verify the native camera updates.
        verify(map).maximumPitch(newValue: .value(45)).setCalled(1)
    }

    @Test("When the heading transition finishes, heading tracking preserves the native direction")
    func preserveHeading() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithHeading)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithHeading(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).direction(newValue: .any).setCalled(0)
    }

    @Test("When the course transition finishes, course tracking preserves the native direction")
    func preserveCourse() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.followWithCourse)

        // Apply the camera configuration.
        map.apply(camera: .trackUserLocationWithCourse(zoom: 8), animated: true)

        // Verify the native camera updates.
        verify(map).direction(newValue: .any).setCalled(0)
    }
}
