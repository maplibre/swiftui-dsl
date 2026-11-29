import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@Suite(.timeLimit(.minutes(1)))
@MainActor
final class CameraCoordinatorGateTests {
    let gate = CameraUpdateGate()
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let coordinator: CameraCoordinator

    init() {
        coordinator = CameraCoordinator(updates: gate)
        given(map).frame.willReturn(.zero)
    }

    isolated deinit {
        // Not strictly necessary. Just helps clean up loose Tasks
        coordinator.mapWasRemoved()
    }

    @Test("A state request replaces an active camera update and keeps the gate closed")
    func replaceActiveCamera() async {
        let applied = CameraUpdateSpy()
        given(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .any)
            .willProduce { _, _, _, _ in applied.run() }

        // Apply the first camera request.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .default(), animated: false)
        #expect(await applied.currentCount == 1)
        #expect(gate.isClosed)

        // Replace the active request with a different camera.
        let replacement = MapViewCamera.center(.init(), zoom: 14)
        coordinator.applyCameraChangeFromStateUpdate(map, camera: replacement, animated: false)
        #expect(await applied.currentCount == 2)
        verify(map).setCenter(.any, zoomLevel: .value(14), direction: .any, animated: .value(false)).called(1)
        #expect(gate.isClosed)

        // Report map idle to release the replacement update.
        coordinator.mapHasIdled()
        #expect(!gate.isClosed)
    }

    @Test("Gesture feedback stays suppressed until the map becomes idle")
    func suppressFeedbackUntilIdle() async {
        // TODO: This test likely asserts a bug that you can explore on the
        // main camera control Example. If you throw the camera with a pan
        // (leading to a long tail animation), then you tap a new camera button,
        // the gate ignores the button change.
        //
        // Fix: we should instead override the gate and immediately apply the new
        // camera.

        let applied = CameraUpdateSpy()
        let reported = CameraUpdateSpy()
        var reportedCameras: [MapViewCamera] = []
        given(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .any)
            .willProduce { _, _, _, _ in applied.run() }

        // Apply a camera request and keep its gate closed.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: .center(.init(), zoom: 14))
        #expect(await applied.currentCount == 1)
        #expect(gate.isClosed)

        // Attempt gesture feedback while the camera update is active.
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            reportedCameras.append($0)
            reported.run()
        }
        coordinator.mapHasIdled()
        #expect(!gate.isClosed)
        #expect(reported.callCount == 0)
        #expect(reportedCameras.isEmpty)

        // Report gesture feedback after idle releases the gate.
        given(map).minimumPitch.willReturn(0)
        given(map).maximumPitch.willReturn(60)
        given(map).centerCoordinate.willReturn(.init())
        given(map).zoomLevel.willReturn(14)
        given(map).camera.willReturn(MLNMapCamera())
        given(map).direction.willReturn(0)
        coordinator.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) {
            reportedCameras.append($0)
            reported.run()
        }
        #expect(await reported.currentCount == 1)
        #expect(reported.callCount == 1)
        #expect(reportedCameras == [.center(.init(), zoom: 14, reason: .gesturePan)])
        #expect(gate.isClosed)

        // Report map idle to release the gesture update.
        coordinator.mapHasIdled()
        #expect(!gate.isClosed)
    }
}
