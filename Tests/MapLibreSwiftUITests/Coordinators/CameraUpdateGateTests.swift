import Testing
@testable import MapLibreSwiftUI

@Suite(.timeLimit(.minutes(1)))
@MainActor
final class CameraUpdateGateTests {
    private let gate = CameraUpdateGate()

    isolated deinit {
        gate.cancel()
    }

    @Test("An update runs and keeps the gate closed until finish", arguments: [false, true])
    func updateRequiresFinish(unlock: Bool) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: unlock, update.run)

        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Finish the update to release the gate.
        gate.finish()

        #expect(!gate.isClosed)
    }

    @Test("Cancellation releases the gate")
    func cancellationReleasesGate() async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, update.run)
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
        gate.run(unlock: false, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Replace the active update with unlock.
        gate.run(unlock: true, update.run)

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
        gate.run(unlock: false, update.run)
        #expect(await update.currentCount == 1)
        #expect(gate.isClosed)

        // Attempt another update without unlock.
        gate.run(unlock: false, update.run)

        // Finish the active update to confirm the replacement was rejected.
        gate.finish()

        #expect(!gate.isClosed)
        #expect(update.callCount == 1)
    }

    @Test("The gate accepts another update after release", arguments: [false, true])
    func reuseAfterRelease(cancelling: Bool) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, update.run)
        #expect(await update.currentCount == 1)

        // Release the gate.
        if cancelling {
            gate.cancel()
        } else {
            gate.finish()
        }
        #expect(!gate.isClosed)

        // Run another update without unlock.
        gate.run(unlock: false, update.run)

        #expect(await update.currentCount == 2)
        #expect(gate.isClosed)
    }

    @Test("Repeated release leaves the gate open", arguments: [false, true])
    func repeatedRelease(cancelling: Bool) async {
        // Run a first update.
        let update = CameraUpdateSpy()
        gate.run(unlock: false, update.run)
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
