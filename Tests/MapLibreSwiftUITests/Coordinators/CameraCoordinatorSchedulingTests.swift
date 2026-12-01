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
        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("An unchanged camera state does not schedule another map update", arguments: [
        MapViewCamera.default(), .showcase(shapeCollection: .arrange()),
    ])
    func skipUnchangedCamera(camera: MapViewCamera) {
        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("A changed camera state schedules a replacement update")
    func replaceChangedCamera() {
        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("A viewport change reapplies an unchanged camera")
    func reframeUnchangedCamera() {
        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), reframing: true)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("A viewport change preserves camera tracking that MapLibre already handles")
    func preserveNativeTracking() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.follow)

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("A viewport change restarts tracking when the native map has stopped tracking")
    func restartStoppedTracking() {
        // Prepare the camera update state.
        given(map).userTrackingMode.willReturn(.none)

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .trackUserLocation(), reframing: true)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("The latest suppressed gesture reports the final camera after idle")
    func reportAfterIdle() {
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

        // Verify the scheduled camera work.
        #expect(camera.writes.isEmpty)
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)

        // Report idle after the gate can accept the final gesture report.
        coordinate = .init(latitude: 12, longitude: 23)
        gateIsClosed = false
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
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

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            camera.binding.wrappedValue = $0
        }

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // SwiftUI returns the reported camera through its state update.
        camera.value.animated = animated
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera.value, reframing: reframing)

        // Verify the scheduled camera work.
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

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Accept native feedback while the gesture is still moving.
        let binding = BindingSpy(MapViewCamera.default())

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            binding.binding.wrappedValue = $0
        }

        // Verify the scheduled camera work.
        #expect(binding.writes.count == 1)

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: binding.value)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // Both the original camera and a different mode can replace active feedback.
        gateIsClosed = true
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("An ignored camera report preserves the previous state request")
    func preserveIgnoredState() {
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

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Ignore the report as a constant binding does.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // An unchanged state update must not reset the panned map.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("A newer state request discards suppressed gesture feedback")
    func discardBeforeRequest() {
        // Keep a gesture report pending behind camera work.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Replace that movement with an explicit state request.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // Idle must not revive the earlier gesture report.
        gateIsClosed = false
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("A state operation discards gesture feedback from the movement it replaces")
    func discardBeforeExecution() throws {
        // Queue a state operation without executing it.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }
        given(map).frame.willReturn(.zero)
        var update: (@MainActor () -> Void)?
        given(runner).run(unlock: .any, completion: .any, .any)
            .willProduce { _, _, operation in update = operation }

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // Report a gesture before the queued state reaches the native map.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Prepare the camera update state.
        let applyUpdate = try #require(update)

        // Execute the captured camera update.
        applyUpdate()

        // Idle for the applied state must not revive the previous movement.
        gateIsClosed = false
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Map removal discards suppressed gesture feedback")
    func discardGestureOnRemoval() {
        // Keep a gesture report pending behind camera work.
        var gateIsClosed = true
        given(runner).isClosed.willProduce { gateIsClosed }

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Remove the map before the pending report can execute.
        coordinator.mapWasRemoved()

        // Verify the scheduled camera work.
        verify(runner).cancel().called(1)

        // A late idle event must not schedule a binding write.
        gateIsClosed = false
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Camera movement requires both camera and caller animation permission",
          arguments: [false, true], [false, true])
    func applyScheduledCamera(cameraAnimated: Bool, allowsAnimation: Bool) {
        // Prepare the camera update state.
        given(map).frame.willReturn(.zero)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(
            map, camera: .default(animated: cameraAnimated), animated: allowsAnimation
        )

        // Verify the scheduled camera work.
        verify(map).setCenter(.any, zoomLevel: .any, direction: .any,
                              animated: .value(cameraAnimated && allowsAnimation)).called(1)
    }

    @Test("Changing only the animation preference does not schedule camera movement")
    func skipAnimationChange() {
        // Request the initial camera.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)

        // Clear the recorded calls.
        runner.reset([.verify])

        // Change animation permission without changing the viewpoint.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(animated: false))

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("The gesture operation reports the native camera values and change reason")
    func writeGestureCamera() {
        // Prepare the camera update state.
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

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { camera = $0 }

        // Verify the scheduled camera work.
        #expect(camera == .center(coordinate, zoom: 14, pitch: 30,
                                  pitchRange: .freeWithinRange(minimum: 5, maximum: 45), direction: 20,
                                  reason: .gesturePan))
    }

    @Test("Map removal preserves the last requested camera for duplicate suppression")
    func preserveSnapshotAfterRemoval() {
        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())
        coordinator.mapWasRemoved()
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Verify the scheduled camera work.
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
        // Prepare the camera update state.
        given(runner).isClosed.willReturn(false)

        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: reason) { _ in }

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .value(false), completion: .value(.idleAndExecution), .any).called(1)
    }

    @Test(
        "Other map changes do not schedule binding feedback",
        arguments: [
            CameraChangeReason.programmatic, .resetNorth, .transitionCancelled,
        ]
    )
    func ignoreOtherMapChanges(_ reason: CameraChangeReason) {
        // Report the native camera change.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: reason) { _ in }

        // Verify the scheduled camera work.
        verify(runner).run(unlock: .any, completion: .any, .any).called(0)
    }
}
