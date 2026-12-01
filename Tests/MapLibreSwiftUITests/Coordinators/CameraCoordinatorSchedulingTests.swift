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

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("An unchanged camera state does not schedule another map update", arguments: [
        MapViewCamera.default(), .showcase(shapeCollection: .arrange()),
    ])
    func skipUnchangedCamera(camera: MapViewCamera) {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("A changed camera state schedules a replacement update")
    func replaceChangedCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("A viewport change reapplies an unchanged camera")
    func reframeUnchangedCamera() {
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), reframing: true)

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("A viewport change preserves camera tracking that MapLibre already handles")
    func preserveNativeTracking() {
        given(map).userTrackingMode.willReturn(.follow)

        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("A viewport change restarts tracking when the native map has stopped tracking")
    func restartStoppedTracking() {
        given(map).userTrackingMode.willReturn(.none)

        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("The latest suppressed gesture reports the final camera after idle")
    func reportLatestSuppressedGestureAfterIdle() {
        // Keep feedback closed while the camera movement is active.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        var coordinate = CLLocationCoordinate2D()
        given(map).centerCoordinate.willProduce { coordinate }
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
        let camera = BindingSpy(MapViewCamera.default())

        // A pan must not write the binding during camera movement.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            camera.binding.wrappedValue = $0
        }
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePinch) {
            camera.binding.wrappedValue = $0
        }
        #expect(camera.writes.isEmpty)
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)

        // Report idle after the gate can accept the final gesture report.
        coordinate = .init(latitude: 12, longitude: 23)
        gateIsClosed = false
        coordinator.mapHasIdled()

        #expect(camera.writes == [.center(.init(latitude: 12, longitude: 23), zoom: 14, reason: .gesturePinch)])
    }

    @Test(
        "Native camera feedback only schedules another map update when reframing",
        arguments: [false, true],
        [false, true]
    )
    func reportedCameraState(reframing: Bool, animated: Bool) {
        // Report a camera value already present on the native map.
        given(runner).isClosed.willReturn(false)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }
        given(map).frame.willReturn(.zero)
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        given(map).centerCoordinate.willReturn(.init(latitude: 12, longitude: 23))
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
        let camera = BindingSpy(MapViewCamera.default())
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            camera.binding.wrappedValue = $0
        }
        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)
        runner.reset([.verify])

        // SwiftUI returns the reported camera through its state update.
        camera.value.animated = animated
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera.value, reframing: reframing)

        if reframing {
            verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        } else {
            verify(runner).run(unlock: .any, completion: .any, .any).called(0)
        }
    }

    @Test("A camera request interrupts gesture feedback before idle", arguments: [
        MapViewCamera.default(), .trackUserLocation(zoom: 14),
    ])
    func interruptGestureFeedback(camera: MapViewCamera) {
        // Request the original camera before the gesture starts.
        var gateIsClosed = false
        given(runner).isClosed.willProduce { gateIsClosed }
        given(runner).run(unlock: .value(false), completion: .any, .any)
            .willProduce { _, _, update in update() }
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        given(map).centerCoordinate.willReturn(.init(latitude: 12, longitude: 23))
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Accept native feedback while the gesture is still moving.
        let binding = BindingSpy(MapViewCamera.default())
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            binding.binding.wrappedValue = $0
        }
        #expect(binding.writes.count == 1)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: binding.value)
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        runner.reset([.verify])

        // Both the original camera and a different mode can replace active feedback.
        gateIsClosed = true
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("An ignored camera report preserves the previous state request")
    func preserveStateWhenBindingIgnoresReport() {
        // Apply the state request held by a constant binding.
        given(runner).isClosed.willReturn(false)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }
        given(map).frame.willReturn(.zero)
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        given(map).centerCoordinate.willReturn(.init(latitude: 12, longitude: 23))
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Ignore the report as a constant binding does.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }
        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)
        runner.reset([.verify])

        // An unchanged state update must not reset the panned map.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("A newer state request discards suppressed gesture feedback")
    func discardGestureBeforeStateRequest() {
        // Keep a gesture report pending behind camera work.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Replace that movement with an explicit state request.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        runner.reset([.verify])

        // Idle must not revive the earlier gesture report.
        gateIsClosed = false
        coordinator.mapHasIdled()

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("A state operation discards gesture feedback from the movement it replaces")
    func discardGestureBeforeStateExecution() throws {
        // Queue a state operation without executing it.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }
        given(map).frame.willReturn(.zero)
        var update: (@MainActor () -> Void)?
        given(runner).run(unlock: .any, completion: .any, .any)
            .willProduce { _, _, operation in update = operation }
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        runner.reset([.verify])

        // Report a gesture before the queued state reaches the native map.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }
        let applyUpdate = try #require(update)
        applyUpdate()

        // Idle for the applied state must not revive the previous movement.
        gateIsClosed = false
        coordinator.mapHasIdled()

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Map removal discards suppressed gesture feedback")
    func discardGestureOnRemoval() {
        // Keep a gesture report pending behind camera work.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Remove the map before the pending report can execute.
        coordinator.mapWasRemoved()
        verify(runner).cancel().called(1)

        // A late idle event must not schedule a binding write.
        gateIsClosed = false
        coordinator.mapHasIdled()

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Camera movement requires both camera and caller animation permission",
          arguments: [false, true], [false, true])
    func applyScheduledCamera(cameraAnimated: Bool, allowsAnimation: Bool) {
        given(map).frame.willReturn(.zero)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }

        coordinator.applyCameraChangeFromStateUpdate(
            map, camera: .default(animated: cameraAnimated), animated: allowsAnimation
        )

        verify(map).setCenter(.any, zoomLevel: .any, direction: .any,
                              animated: .value(cameraAnimated && allowsAnimation)).called(1)
    }

    @Test("Changing only the animation preference does not schedule camera movement")
    func skipAnimationPreferenceChange() {
        // Request the initial camera.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        runner.reset([.verify])

        // Change animation permission without changing the viewpoint.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(animated: false))

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("The gesture operation reports the native camera values and change reason")
    func writeGestureCamera() {
        var camera = MapViewCamera.default()
        let coordinate = CLLocationCoordinate2D(latitude: 12, longitude: 23)
        given(runner).isClosed.willReturn(false)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }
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

        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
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

        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)
    }

    @Test(
        "Other map changes do not schedule binding feedback",
        arguments: [
            CameraChangeReason.programmatic, .resetNorth, .transitionCancelled,
        ]
    )
    func ignoreOtherMapChanges(_ reason: CameraChangeReason) {
        coordinator.applyCameraChangeFromMapUpdate(map, reason: reason) { _ in }

        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }
}
