import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapViewCoordinatorLifecycleForwardingTests {
    let cameraCoordinator = MockCameraCoordinating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let mapCoordinator: MapViewCoordinator<MLNMapViewController>

    init() {
        mapCoordinator = .arrange(cameraCoordinator: cameraCoordinator)
    }

    @Test("Map idle reaches the camera coordinator before any observer", arguments: [false, true])
    func forwardMapIdle(hasObserver: Bool) {
        // Record camera and observer notifications.
        let forwarding = MapEventForwardingSpy()
        when(cameraCoordinator).mapHasIdled().perform { forwarding.record(.cameraCoordinatorIdle) }

        // Install the optional idle observer.
        if hasObserver {
            mapCoordinator.onMapIdle = { _ in forwarding.record(.mapIdleObserver) }
        }

        mapCoordinator.handleMapIdle(map)

        // Verify camera cleanup always occurs before the optional observer notification.
        #expect(forwarding.events.count == (hasObserver ? 2 : 1))
        #expect(forwarding.events.first?.kind == .cameraCoordinatorIdle)
        if hasObserver {
            #expect(forwarding.events.last?.kind == .mapIdleObserver)
        }
    }

    @Test("Map removal reaches the camera coordinator without an attached map")
    func forwardMapRemoval() {
        // Confirm cleanup does not depend on an attached map view.
        #expect(mapCoordinator.mapView == nil)

        // Report removal directly to the map coordinator.
        mapCoordinator.mapWasRemoved()

        // Verify the camera coordinator receives the removal event.
        verify(cameraCoordinator).mapWasRemoved().called(1)
    }

    @Test("SwiftUI dismantling reports map removal to the camera coordinator")
    func forwardRemovalOnDismantle() {
        // Prepare the map controller.
        let controller = MLNMapViewController(initialStyleURL: URL(fileURLWithPath: "/map-style.json"))

        // Dismantle the map controller.
        MapView<MLNMapViewController>.dismantleUIViewController(controller, coordinator: mapCoordinator)

        // Verify the camera coordinator receives the removal event.
        verify(cameraCoordinator).mapWasRemoved().called(1)
    }
}
