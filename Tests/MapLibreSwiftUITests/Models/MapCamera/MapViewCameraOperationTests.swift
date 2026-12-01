import CarPlay
import CoreLocation
import MapLibre
import Mockable
import Numerics
import SnapshotTesting
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapViewCameraOperationTests {
    // MARK: - Test Data

    let maplibreMapView = MockMLNMapViewRepresentable()
    let testCoordinate = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
    let testZoom: Double = 15.0
    let testPitch: Double = 30.0
    let testDirection: Double = 90.0
    let testPitchRange: CameraPitchRange = .freeWithinRange(minimum: 0, maximum: 60)

    var mockProxy: MapViewProxy {
        MapViewProxy(
            mapView: maplibreMapView,
            lastReasonForChange: .programmatic
        )
    }

    init() {
        // Camera snapshots now read the native pitch as well as center/zoom/bearing.
        given(maplibreMapView).camera.willReturn(MLNMapCamera())
        given(maplibreMapView)
            .centerCoordinate
            .willReturn(testCoordinate)

        given(maplibreMapView)
            .zoomLevel
            .willReturn(testZoom)

        given(maplibreMapView)
            .direction
            .willReturn(testDirection)
    }

    // MARK: - setZoom Tests

    @Test("setZoom applies the requested value to a centered camera")
    func zoomCenter() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(
            testCoordinate,
            zoom: 10.0,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Set the camera zoom.
        camera.setZoom(testZoom)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "setZoom_centeredCamera_updatesZoomCorrectly()")
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setZoom applies the requested value to a location-tracking camera")
    func zoomFollow() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocation(
            zoom: 10.0,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Set the camera zoom.
        camera.setZoom(testZoom)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setZoom_trackingUserLocationCamera_updatesZoomCorrectly()"
        )
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setZoom applies the requested value to a heading-tracking camera")
    func zoomHeading() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: 10.0,
            pitch: testPitch,
            pitchRange: testPitchRange
        )

        // Set the camera zoom.
        camera.setZoom(testZoom)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setZoom_trackingUserLocationWithHeadingCamera_updatesZoomCorrectly()"
        )
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setZoom applies the requested value to a course-tracking camera")
    func zoomCourse() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: 10.0,
            pitch: testPitch,
            pitchRange: testPitchRange
        )

        // Set the camera zoom.
        camera.setZoom(testZoom)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setZoom_trackingUserLocationWithCourseCamera_updatesZoomCorrectly()"
        )
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setZoom converts a bounding box camera to a centered camera with proxy values")
    func zoomBounds() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Set the camera zoom.
        camera.setZoom(testZoom, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "setZoom_rectCamera_withProxy_convertsToCenteredCamera()")
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setZoom preserves a bounding box camera when no proxy is available")
    func zoomBoundsWithoutProxy() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)
        let originalState = camera.state

        // Set the camera zoom.
        camera.setZoom(testZoom)

        // Verify the camera state and change reason.
        #expect(camera.state == originalState)
        #expect(camera.lastReasonForChange == .programmatic) // Still set from constructor
    }

    // MARK: - incrementZoom Tests

    @Test("incrementZoom applies the requested value to a centered camera")
    func incrementCenter() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(
            testCoordinate,
            zoom: 10.0,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Increment the camera zoom.
        camera.incrementZoom(by: 2.5)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "incrementZoom_centeredCamera_incrementsZoomCorrectly()")
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("A negative zoom increment decreases the centered camera zoom")
    func incrementNegative() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(testCoordinate, zoom: 10.0)

        // Increment the camera zoom.
        camera.incrementZoom(by: -3.0)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "incrementZoom_negativeIncrement_decrementsZoom()")
    }

    @Test("incrementZoom applies the requested value to a location-tracking camera")
    func incrementFollow() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocation(
            zoom: 8.0,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Increment the camera zoom.
        camera.incrementZoom(by: 5.0)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "incrementZoom_trackingUserLocationCamera_incrementsZoomCorrectly()"
        )
    }

    @Test("incrementZoom applies the requested value to a heading-tracking camera")
    func incrementHeading() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: 12.0,
            pitch: testPitch,
            pitchRange: testPitchRange
        )

        // Increment the camera zoom.
        camera.incrementZoom(by: -2.0)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "incrementZoom_trackingUserLocationWithHeadingCamera_incrementsZoomCorrectly()"
        )
    }

    @Test("incrementZoom applies the requested value to a course-tracking camera")
    func incrementCourse() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: 14.0,
            pitch: testPitch,
            pitchRange: testPitchRange
        )

        // Increment the camera zoom.
        camera.incrementZoom(by: 1.5)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "incrementZoom_trackingUserLocationWithCourseCamera_incrementsZoomCorrectly()"
        )
    }

    @Test("incrementZoom converts a bounding box camera to a centered camera with proxy values")
    func incrementBounds() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Increment the camera zoom.
        camera.incrementZoom(by: 3.0, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "incrementZoom_rectCamera_withProxy_convertsToCenteredCamera()"
        )
    }

    @Test("incrementZoom preserves a bounding box camera when no proxy is available")
    func incrementBoundsWithoutProxy() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)
        let originalState = camera.state

        // Increment the camera zoom.
        camera.incrementZoom(by: 3.0)

        // Verify the camera state and change reason.
        #expect(camera.state == originalState)
    }

    // MARK: - setPitch Tests

    @Test("setPitch applies the requested value to a centered camera")
    func pitchCenter() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(
            testCoordinate,
            zoom: testZoom,
            pitch: 0.0,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Set the camera pitch.
        camera.setPitch(testPitch)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "setPitch_centeredCamera_updatesPitchCorrectly()")
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setPitch applies the requested value to a location-tracking camera")
    func pitchFollow() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocation(
            zoom: testZoom,
            pitch: 0.0,
            pitchRange: testPitchRange,
            direction: testDirection
        )

        // Set the camera pitch.
        camera.setPitch(testPitch)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setPitch_trackingUserLocationCamera_updatesPitchCorrectly()"
        )
    }

    @Test("setPitch applies the requested value to a heading-tracking camera")
    func pitchHeading() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: testZoom,
            pitch: 0.0,
            pitchRange: testPitchRange
        )

        // Set the camera pitch.
        camera.setPitch(testPitch)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setPitch_trackingUserLocationWithHeadingCamera_updatesPitchCorrectly()"
        )
    }

    @Test("setPitch applies the requested value to a course-tracking camera")
    func pitchCourse() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: testZoom,
            pitch: 0.0,
            pitchRange: testPitchRange
        )

        // Set the camera pitch.
        camera.setPitch(testPitch)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setPitch_trackingUserLocationWithCourseCamera_updatesPitchCorrectly()"
        )
    }

    @Test("setPitch converts a bounding box camera to a centered camera with proxy values")
    func pitchBounds() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Set the camera pitch.
        camera.setPitch(testPitch, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setPitch_rectCamera_withProxy_convertsToCenteredCamera()"
        )
    }

    @Test("setPitch preserves a bounding box camera when no proxy is available")
    func pitchBoundsWithoutProxy() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)
        let originalState = camera.state

        // Set the camera pitch.
        camera.setPitch(testPitch)

        // Verify the camera state and change reason.
        #expect(camera.state == originalState)
    }

    // MARK: - setDirection Tests

    @Test("setDirection applies the requested value to a centered camera")
    func directionCenter() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(
            testCoordinate,
            zoom: testZoom,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: 0.0
        )

        // Set the camera direction.
        camera.setDirection(testDirection)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "setDirection_centeredCamera_updatesDirectionCorrectly()")
        #expect(camera.lastReasonForChange == .programmatic)
    }

    @Test("setDirection applies the requested value to a location-tracking camera")
    func directionFollow() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocation(
            zoom: testZoom,
            pitch: testPitch,
            pitchRange: testPitchRange,
            direction: 0.0
        )

        // Set the camera direction.
        camera.setDirection(testDirection)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setDirection_trackingUserLocationCamera_updatesDirectionCorrectly()"
        )
    }

    @Test(
        "A direction change preserves a heading-tracking camera because tracking controls its direction"
    )
    func directionHeading() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithHeading(
            zoom: testZoom,
            pitch: testPitch,
            pitchRange: testPitchRange
        )
        let originalState = camera.state

        // Set the camera direction.
        camera.setDirection(testDirection)

        // Should remain unchanged for heading tracking
        #expect(camera.state == originalState)
    }

    @Test(
        "A direction change preserves a course-tracking camera because tracking controls its direction"
    )
    func directionCourse() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithCourse(
            zoom: testZoom,
            pitch: testPitch,
            pitchRange: testPitchRange
        )
        let originalState = camera.state

        // Set the camera direction.
        camera.setDirection(testDirection)

        // Should remain unchanged for course tracking
        #expect(camera.state == originalState)
    }

    @Test("setDirection converts a bounding box camera to a centered camera with proxy values")
    func directionBounds() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Set the camera direction.
        camera.setDirection(testDirection, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "setDirection_rectCamera_withProxy_convertsToCenteredCamera()"
        )
    }

    @Test("setDirection preserves a bounding box camera when no proxy is available")
    func directionBoundsWithoutProxy() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)
        let originalState = camera.state

        // Set the camera direction.
        camera.setDirection(testDirection)

        // Verify the camera state and change reason.
        #expect(camera.state == originalState)
    }

    // MARK: - CarPlay Pan Tests

    @Test("Panning up moves a centered camera in the requested direction")
    func panUp() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(testCoordinate, zoom: testZoom)

        // Pan the camera.
        camera.pan(.up)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_centeredCamera_upDirection_pansCameraUp()")

        // Verify the camera moved north (increased latitude)
        if case let .centered(onCoordinate: newCoordinate, _, _, _, _) = camera.state {
            #expect(newCoordinate.latitude > testCoordinate.latitude)
            #expect(newCoordinate.longitude == testCoordinate.longitude)
        }
    }

    @Test("Panning down moves a centered camera in the requested direction")
    func panDown() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(testCoordinate, zoom: testZoom)

        // Pan the camera.
        camera.pan(.down)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_centeredCamera_downDirection_pansCameraDown()")

        // Verify the camera moved south (decreased latitude)
        if case let .centered(onCoordinate: newCoordinate, _, _, _, _) = camera.state {
            #expect(newCoordinate.latitude < testCoordinate.latitude)
            #expect(newCoordinate.longitude == testCoordinate.longitude)
        }
    }

    @Test("Panning left moves a centered camera in the requested direction")
    func panLeft() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(testCoordinate, zoom: testZoom)

        // Pan the camera.
        camera.pan(.left)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_centeredCamera_leftDirection_pansCameraLeft()")

        // Verify the camera moved west (decreased longitude)
        if case let .centered(onCoordinate: newCoordinate, _, _, _, _) = camera.state {
            #expect(newCoordinate.latitude == testCoordinate.latitude)
            #expect(newCoordinate.longitude < testCoordinate.longitude)
        }
    }

    @Test("Panning right moves a centered camera in the requested direction")
    func panRight() {
        // Prepare the camera state.
        var camera = MapViewCamera.center(testCoordinate, zoom: testZoom)

        // Pan the camera.
        camera.pan(.right)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_centeredCamera_rightDirection_pansCameraRight()")

        // Verify the camera moved east (increased longitude)
        if case let .centered(onCoordinate: newCoordinate, _, _, _, _) = camera.state {
            #expect(newCoordinate.latitude == testCoordinate.latitude)
            #expect(newCoordinate.longitude > testCoordinate.longitude)
        }
    }

    @Test("pan converts a location-tracking camera to a centered camera with proxy values")
    func panFollow() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocation(zoom: testZoom)

        // Pan the camera.
        camera.pan(.up, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "pan_trackingUserLocationCamera_convertsToCenteredCamera()"
        )

        // Should convert to centered camera
        if case .centered = camera.state {
            // Expected behavior
        } else {
            Issue.record("Expected camera to convert to centered state")
        }
    }

    @Test("pan converts a heading-tracking camera to a centered camera with proxy values")
    func panHeading() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithHeading(zoom: testZoom)

        // Pan the camera.
        camera.pan(.down, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "pan_trackingUserLocationWithHeadingCamera_convertsToCenteredCamera()"
        )

        // Should convert to centered camera
        if case .centered = camera.state {
            // Expected behavior
        } else {
            Issue.record("Expected camera to convert to centered state")
        }
    }

    @Test("pan converts a course-tracking camera to a centered camera with proxy values")
    func panCourse() {
        // Prepare the camera state.
        var camera = MapViewCamera.trackUserLocationWithCourse(zoom: testZoom)

        // Pan the camera.
        camera.pan(.left, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(
            of: camera.state,
            as: .dump,
            testName: "pan_trackingUserLocationWithCourseCamera_convertsToCenteredCamera()"
        )

        // Should convert to centered camera
        if case .centered = camera.state {
            // Expected behavior
        } else {
            Issue.record("Expected camera to convert to centered state")
        }
    }

    @Test("pan converts a bounding box camera to a centered camera with proxy values")
    func panBounds() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Pan the camera.
        camera.pan(.right, proxy: mockProxy)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_rectCamera_withProxy_convertsToCenteredCamera()")

        // Should convert to centered camera
        if case .centered = camera.state {
            // Expected behavior
        } else {
            Issue.record("Expected camera to convert to centered state")
        }
    }

    @Test("Panning a bounding box camera without a proxy uses default camera values")
    func panBoundsWithoutProxy() {
        // Prepare the camera state.
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: 37.0, longitude: -123.0),
            ne: CLLocationCoordinate2D(latitude: 38.0, longitude: -122.0)
        )
        var camera = MapViewCamera.boundingBox(bounds)

        // Pan the camera.
        camera.pan(.up)

        // Compare the camera state with its reference.
        assertSnapshot(of: camera.state, as: .dump, testName: "pan_rectCamera_withoutProxy_usesDefaults()")

        // Should convert to centered camera using defaults
        if case let .centered(onCoordinate: coordinate, zoom: zoom, _, _, _) = camera.state {
            #expect(coordinate.latitude.isApproximatelyEqual(
                to: MapViewCamera.Defaults.coordinate.latitude,
                absoluteTolerance: 0.05
            ))
            #expect(coordinate.longitude.isApproximatelyEqual(
                to: MapViewCamera.Defaults.coordinate.longitude,
                absoluteTolerance: 0.05
            ))
            #expect(zoom == MapViewCamera.Defaults.zoom)
        } else {
            Issue.record("Expected camera to convert to centered state with defaults")
        }
    }

    @Test("Higher zoom reduces the movement from a camera pan")
    func panSensitivity() {
        // Prepare the camera state.
        let highZoomCamera = MapViewCamera.center(testCoordinate, zoom: 20.0)
        let lowZoomCamera = MapViewCamera.center(testCoordinate, zoom: 5.0)

        var highZoomCameraCopy = highZoomCamera
        var lowZoomCameraCopy = lowZoomCamera

        // Pan the camera.
        highZoomCameraCopy.pan(.up)
        lowZoomCameraCopy.pan(.up)

        // Get the new coordinates
        guard case let .centered(onCoordinate: highZoomCoord, _, _, _, _) = highZoomCameraCopy.state,
              case let .centered(onCoordinate: lowZoomCoord, _, _, _, _) = lowZoomCameraCopy.state
        else {
            Issue.record("Expected centered camera states")
            return
        }

        // Prepare the camera state.
        let highZoomDelta = highZoomCoord.latitude - testCoordinate.latitude
        let lowZoomDelta = lowZoomCoord.latitude - testCoordinate.latitude

        // Higher zoom should result in smaller movement
        #expect(highZoomDelta < lowZoomDelta)
        #expect(highZoomDelta > 0) // Still moved north
        #expect(lowZoomDelta > 0) // Still moved north
    }
}
