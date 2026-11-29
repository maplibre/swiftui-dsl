import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct CameraCoordinatorSchedulingTests {
    let runner = MockCameraUpdateGating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let coordinator: CameraCoordinator

    init() {
        coordinator = CameraCoordinator(updates: runner)
    }

    @Test("The first camera state schedules one map update")
    func scheduleFirstCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        verify(runner).run(unlock: .value(true), .any).called(1)
    }

    @Test("An unchanged camera state does not schedule another map update")
    func skipUnchangedCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        verify(runner).run(unlock: .value(true), .any).called(1)
    }

    @Test("A changed camera state schedules a replacement update")
    func replaceChangedCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())

        verify(runner).run(unlock: .value(true), .any).called(2)
    }

    @Test("A viewport change reapplies an unchanged camera")
    func reframeUnchangedCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), reframing: true)

        verify(runner).run(unlock: .value(true), .any).called(2)
    }

    @Test("A viewport change preserves camera tracking that MapLibre already handles")
    func preserveNativeTracking() {
        given(map).userTrackingMode.willReturn(.follow)

        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        verify(runner).run(unlock: .value(true), .any).called(1)
    }

    @Test("A viewport change restarts tracking when the native map has stopped tracking")
    func restartStoppedTracking() {
        given(map).userTrackingMode.willReturn(.none)

        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        verify(runner).run(unlock: .value(true), .any).called(2)
    }

    @Test("Map removal cancels the pending runner update")
    func cancelOnMapRemoval() {
        coordinator.mapWasRemoved()

        verify(runner).cancel().called(1)
    }

    @Test("A gesture does not schedule camera work while an update is pending")
    func skipGestureWhileClosed() {
        given(runner).isClosed.willReturn(true)

        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        verify(runner).run(unlock: .any, .any).called(0)
    }

    @Test("The scheduled operation applies the camera with the requested animation setting")
    func applyScheduledCamera() {
        given(map).frame.willReturn(.zero)
        given(runner).run(unlock: .any, .any).willProduce { _, update in update() }

        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), animated: false)

        verify(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .value(false)).called(1)
    }

    @Test("An unchanged showcase camera does not schedule another map update")
    func skipUnchangedShowcase() {
        let camera = MapViewCamera.showcase(shapeCollection: .arrange())

        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        verify(runner).run(unlock: .value(true), .any).called(1)
    }

    @Test("The gesture operation reports the native camera values and change reason")
    func writeGestureCamera() {
        var camera = MapViewCamera.default()
        let coordinate = CLLocationCoordinate2D(latitude: 12, longitude: 23)
        given(runner).isClosed.willReturn(false)
        given(runner).run(unlock: .any, .any).willProduce { _, update in update() }
        given(map).minimumPitch.willReturn(5)
        given(map).maximumPitch.willReturn(45)
        given(map).centerCoordinate.willReturn(coordinate)
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera(lookingAtCenter: coordinate, altitude: 100, pitch: 30, heading: 20))
        given(map).direction.willReturn(20)

        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { camera = $0 }

        #expect(camera == .center(coordinate, zoom: 14, pitch: 30,
                                  pitchRange: .freeWithinRange(minimum: 5, maximum: 45), direction: 20,
                                  reason: .gesturePan))
    }

    @Test("Map removal preserves the last requested camera for duplicate suppression")
    func preserveSnapshotAfterRemoval() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.mapWasRemoved()
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        verify(runner).run(unlock: .value(true), .any).called(1)
    }

    @Test(
        "Only gesture changes schedule binding feedback",
        arguments: [
            CameraChangeReason.gesturePan, .gesturePinch, .gestureRotate, .gestureZoomIn,
            .gestureZoomOut, .gestureOneFingerZoom, .gestureTilt,
        ]
    )
    func scheduleGestureFeedback(_ reason: CameraChangeReason) {
        given(runner).isClosed.willReturn(false)

        coordinator.applyCameraChangeFromMapUpdate(map, reason: reason) { _ in }

        verify(runner).run(unlock: .value(false), .any).called(1)
    }

    @Test(
        "Other map changes do not schedule binding feedback",
        arguments: [
            CameraChangeReason.programmatic, .resetNorth, .transitionCancelled,
        ]
    )
    func ignoreOtherMapChanges(_ reason: CameraChangeReason) {
        coordinator.applyCameraChangeFromMapUpdate(map, reason: reason) { _ in }

        verify(runner).run(unlock: .any, .any).called(0)
    }
}
