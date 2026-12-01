import Testing
@testable import MapLibreSwiftUI

@MainActor
struct TestGestureManager {
    @Test("The gesture manager registers and removes the requested gesture")
    func registerAndRemove() {
        // Prepare the gesture manager and gesture.
        let manager = MapViewGestureManager()
        let gesture = MapGesture(
            method: .tap(numberOfTaps: 1),
            onChange: .context { _ in }
        )

        // Register the gesture.
        manager.register(gesture)

        // Verify the registered gestures.
        #expect(manager.gestures.first == gesture)

        // Remove the gesture.
        manager.remove(gesture)

        // Verify the registered gestures.
        #expect(manager.gestures.isEmpty)
    }
}
