import Testing
@testable import MapLibreSwiftUI

@MainActor
final class CameraUpdateGateTests {
    private let gate = CameraUpdateGate()

    @Test("An update runs and keeps the gate closed until finish", arguments: [false, true], [
        CameraUpdateCompletion.idleAfterStart, .idleAndExecution,
    ])
    func updateRequiresFinish(unlock: Bool, completion: CameraUpdateCompletion) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: unlock, completion: completion, update.run)

        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Finish the update to release the gate.
        gate.finish()

        #expect(!gate.isClosed)
    }

    @Test("Idle before queued camera movement does not release the gate")
    func preserveQueuedCameraMovement() async {
        // Report idle before the camera operation can start.
        let update = CameraUpdateSpy()
        gate.run(unlock: true, completion: .idleAfterStart, update.run)
        gate.finish()

        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Finish the movement after its operation starts.
        gate.finish()

        #expect(!gate.isClosed)
    }

    @Test("A gesture report cannot release a replacement update", arguments: [
        CameraUpdateCompletion.idleAfterStart, .idleAndExecution,
    ])
    func preserveReplacementDuringFeedback(completion: CameraUpdateCompletion) async {
        // Let the binding write request a replacement update.
        let replacement = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAndExecution) { [gate] in
            gate.run(unlock: true, completion: completion, replacement.run)
        }

        // Finish the gesture before its binding write executes.
        gate.finish()

        #expect(await replacement.currentCount == 1)
        #expect(gate.isClosed)

        // Release the replacement with its own idle event.
        gate.finish()

        #expect(!gate.isClosed)
    }

    @Test("Cancellation releases the gate")
    func cancellationReleasesGate() async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAfterStart, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Cancel the update to release the gate.
        gate.cancel()

        #expect(!gate.isClosed)
    }

    @Test("Unlock permits another update while the gate is closed")
    func unlockReplacesUpdate() async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAfterStart, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Replace the active update with unlock.
        gate.run(unlock: true, completion: .idleAfterStart, update.run)

        #expect(await update.currentCount == 2)
        #expect(gate.isClosed)

        // Finish the replacement update.
        gate.finish()

        #expect(!gate.isClosed)
    }

    @Test("Without unlock, another update does not replace the active update")
    func closedGateRejectsUpdate() async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAfterStart, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Attempt another update without unlock.
        gate.run(unlock: false, completion: .idleAfterStart, update.run)

        // Finish the active update to confirm the replacement was rejected.
        gate.finish()

        #expect(!gate.isClosed)
        #expect(update.callCount == 1)
    }

    @Test("The gate accepts another update after release", arguments: [false, true])
    func reuseAfterRelease(cancelling: Bool) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAfterStart, update.run)
        #expect(await update.currentCount == 1)

        // Release the gate.
        if cancelling {
            gate.cancel()
        } else {
            gate.finish()
        }
        #expect(!gate.isClosed)

        // Run another update without unlock.
        gate.run(unlock: false, completion: .idleAfterStart, update.run)

        #expect(await update.currentCount == 2)
        #expect(gate.isClosed)
    }

    @Test("Repeated release leaves the gate open", arguments: [false, true])
    func repeatedRelease(cancelling: Bool) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, completion: .idleAfterStart, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Release the gate twice.
        if cancelling {
            gate.cancel()
            gate.cancel()
        } else {
            gate.finish()
            gate.finish()
        }

        #expect(!gate.isClosed)
    }
}
