import MapLibre
import Mockable
import SwiftUI
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapViewCoordinatorCameraTests {
    let cameraCoordinator = MockCameraCoordinating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let mapCoordinator: MapViewCoordinator<MLNMapViewController>

    init() {
        mapCoordinator = .arrange(cameraCoordinator: cameraCoordinator)
    }

    @Test("State updates forward camera and viewport settings")
    func forwardStateUpdate() {
        // Prepare a camera request with explicit viewport settings.
        let camera = MapViewCamera.trackUserLocation(zoom: 14)

        // Forward the state update.
        mapCoordinator.applyCameraChangeFromStateUpdate(map, camera: camera, animated: false, reframing: true)

        // Verify the camera coordinator receives the requested settings.
        verify(cameraCoordinator).applyCameraChangeFromStateUpdate(
            .any, camera: .value(camera), animated: .value(false), reframing: .value(true)
        ).called(1)
    }

    @Test("Deferred gesture feedback writes to the current parent binding")
    func writeCurrentBinding() throws {
        // Prepare the original camera binding.
        let original = BindingSpy(MapViewCamera.default())
        let current = BindingSpy(MapViewCamera.default())

        // Forward the map event.
        mapCoordinator.parent = .arrange(camera: original.binding)

        // Capture a camera report callback without invoking it.
        var onChange: (@MainActor (MapViewCamera) -> Void)?
        given(cameraCoordinator).applyCameraChangeFromMapUpdate(.any, reason: .any, onChange: .any)
            .willProduce { _, _, callback in onChange = callback }

        // Report the native camera change.
        mapCoordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan)

        // Replace the parent with a different camera binding.
        mapCoordinator.parent = .arrange(camera: current.binding)

        // Invoke the captured callback with a camera report.
        let camera = MapViewCamera.center(.init(latitude: 12, longitude: 23), zoom: 14, reason: .gesturePan)
        let reportChange = try #require(onChange)

        // Deliver the captured camera report.
        reportChange(camera)

        // Verify only the current binding receives the report.
        #expect(original.writes.isEmpty)
        #expect(current.writes == [camera])
        #expect(current.value == camera)
    }

    @Test("Gesture feedback preserves the current binding animation preference", arguments: [false, true])
    func preserveAnimation(animated: Bool) throws {
        // Capture feedback before the current binding preference changes.
        let camera = BindingSpy(MapViewCamera.default(animated: !animated))

        // Forward the map event.
        mapCoordinator.parent = .arrange(camera: camera.binding)

        // Prepare the camera update state.
        var onChange: (@MainActor (MapViewCamera) -> Void)?
        given(cameraCoordinator).applyCameraChangeFromMapUpdate(.any, reason: .any, onChange: .any)
            .willProduce { _, _, callback in onChange = callback }

        // Report the native camera change.
        mapCoordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan)

        // Update the preference before the callback writes the binding.
        camera.value.animated = animated

        // Prepare the camera update state.
        let reportChange = try #require(onChange)

        // Deliver the captured camera report.
        reportChange(.center(.init(latitude: 12, longitude: 23), zoom: 14, reason: .gesturePan))

        // Verify the coordinator calls and state.
        #expect(camera.writes == [.center(.init(latitude: 12, longitude: 23), zoom: 14,
                                          reason: .gesturePan, animated: animated)])
    }

    @Test("Region changes forward the map and reason to the camera coordinator")
    func forwardRegionChange() {
        // Report a region change caused by a pan gesture.
        mapCoordinator.handleRegionChange(map, reason: .gesturePan)

        // Verify the map and reason reach the camera coordinator.
        verify(cameraCoordinator).applyCameraChangeFromMapUpdate(
            .matching { $0 === map }, reason: .value(.gesturePan), onChange: .any
        ).called(1)
    }

    @Test("In-progress region changes forward the map and reason to the camera coordinator")
    func forwardRegionChanging() {
        // Report a pan while the map is still moving.
        mapCoordinator.handleRegionChanging(map, reason: .gesturePan)

        // Verify feedback does not wait for the final region callback.
        verify(cameraCoordinator).applyCameraChangeFromMapUpdate(
            .matching { $0 === map }, reason: .value(.gesturePan), onChange: .any
        ).called(1)
    }

    @Test("Resize forwards the current binding and style-dependent animation", arguments: [false, true])
    func forwardResize(hasStyle: Bool) {
        // Prepare the map style state and initial camera binding.
        let style = hasStyle ? MLNStyle() : nil
        given(map).style.willReturn(style)
        let camera = BindingSpy(MapViewCamera.default())

        // Forward the map event.
        mapCoordinator.parent = .arrange(camera: camera.binding)

        // Change the bound camera before the resize event.
        camera.value = .boundingBox(.arrange())

        // Report the map resize.
        mapCoordinator.handleMapResize(map)

        // Verify the current camera and animation flag reach the camera coordinator.
        verify(cameraCoordinator).refitAfterResize(
            .matching { $0 === map }, camera: .value(camera.value), disabled: .value(false),
            animated: .value(style != nil)
        ).called(1)
    }
}
