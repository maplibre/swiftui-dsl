import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct CameraCoordinatorLifetimeTests {
    let runner = MockCameraUpdateGating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)

    @Test("A state callback invoked after coordinator release cancels abandoned camera work")
    func stateCallbackAfterCoordinatorRelease() throws {
        // Capture a state update without executing it.
        var coordinator: CameraCoordinator? = CameraCoordinator(updates: runner)
        var update: (@MainActor () -> Void)?
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, operation in update = operation }
        coordinator?.applyCameraChangeFromStateUpdate(map, camera: .default())

        // Release the coordinator before the captured callback executes.
        coordinator = nil

        // Invoke the abandoned callback.
        let applyUpdate = try #require(update)
        applyUpdate()

        // Verify cancellation of the abandoned camera work.
        verify(runner).cancel().called(1)
        verify(runner).finish().called(0)
    }

    @Test("A gesture callback invoked after coordinator release cancels abandoned camera work")
    func gestureCallbackAfterCoordinatorRelease() throws {
        // Capture gesture feedback without executing it.
        var coordinator: CameraCoordinator? = CameraCoordinator(updates: runner)
        var update: (@MainActor () -> Void)?
        given(runner).isClosed.willReturn(false)
        given(runner).run(unlock: .any, completion: .any, .any).willProduce { _, _, operation in update = operation }
        coordinator?.applyCameraChangeFromMapUpdate(map, reason: .gesturePan) { _ in }

        // Release the coordinator before the captured callback executes.
        coordinator = nil

        // Invoke the abandoned callback.
        let applyUpdate = try #require(update)
        applyUpdate()

        // Verify cancellation of the abandoned camera work.
        verify(runner).cancel().called(1)
        verify(runner).finish().called(0)
    }
}
