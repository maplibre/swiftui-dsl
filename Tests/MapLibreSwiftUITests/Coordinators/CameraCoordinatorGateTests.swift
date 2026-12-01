import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
final class CameraCoordinatorGateTests {
    let gate = CameraUpdateGate()
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let coordinator: CameraCoordinator

    init() {
        coordinator = CameraCoordinator(updates: gate)
        given(map).frame.willReturn(.zero)
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        given(map).centerCoordinate.willReturn(.init())
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
    }

    @Test("Idle before a queued gesture report allows the next gesture report")
    func acceptGestureAfterEarlyIdle() async throws {
        // Prepare the camera update state.
        let reported = UpdateCountSpy()

        // Report idle before the queued binding write can execute.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in reported.run() }
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        #expect(await reported.currentCount == 1)
        try #require(!gate.isClosed)

        // Report another gesture after the completed idle event.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in reported.run() }

        // Verify the scheduled camera work.
        #expect(await reported.currentCount == 2)
        #expect(gate.isClosed)

        // Finish the second gesture.
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        #expect(!gate.isClosed)
    }

    @Test("A state request replaces an active camera update and keeps the gate closed")
    func replaceActiveCamera() async {
        // Prepare the camera update state.
        let applied = UpdateCountSpy()
        given(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .any)
            .willProduce { _, _, _, _ in applied.run() }

        // Apply the first camera request.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), animated: false)

        // Verify the scheduled camera work.
        #expect(await applied.currentCount == 1)
        #expect(gate.isClosed)

        // Replace the active request with a different camera.
        let replacement = MapViewCamera.center(.init(), zoom: 14)

        // Request the camera change.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: replacement, animated: false)

        // Verify the scheduled camera work.
        #expect(await applied.currentCount == 2)
        verify(map).setCenter(.any, zoomLevel: .value(14), direction: .any, animated: .value(false)).called(1)
        #expect(gate.isClosed)

        // Report map idle to release the replacement update.
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        #expect(!gate.isClosed)
    }

    @Test("Gesture feedback during camera movement waits for idle")
    func suppressFeedbackUntilIdle() async {
        // Prepare the camera update state.
        let applied = UpdateCountSpy()
        let reported = UpdateCountSpy()
        var reportedCameras: [MapViewCamera] = []
        given(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .any)
            .willProduce { _, _, _, _ in applied.run() }

        // Apply a camera request and keep its gate closed.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .center(.init(), zoom: 14))

        // Verify the scheduled camera work.
        #expect(await applied.currentCount == 1)
        #expect(gate.isClosed)

        // Attempt gesture feedback while the camera update is active.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            reportedCameras.append($0)
            reported.run()
        }

        // Verify the scheduled camera work.
        #expect(reported.callCount == 0)
        #expect(reportedCameras.isEmpty)

        // Deliver the final camera report after the movement becomes idle.
        coordinator.mapHasIdled()

        // Verify the scheduled camera work.
        #expect(await reported.currentCount == 1)
        #expect(reportedCameras == [.center(.init(), zoom: 14, reason: .gesturePan)])
        #expect(!gate.isClosed)
    }
}
