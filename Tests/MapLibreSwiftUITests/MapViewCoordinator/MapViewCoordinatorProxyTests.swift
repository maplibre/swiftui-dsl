import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapViewCoordinatorProxyTests {
    let cameraCoordinator = MockCameraCoordinating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let mapCoordinator: MapViewCoordinator<MLNMapViewController>

    init() {
        mapCoordinator = .arrange(cameraCoordinator: cameraCoordinator)
    }

    @Test("Region changes report an updated map proxy")
    func reportProxyAfterRegionChange() {
        // Capture the proxy notification and its reported map state.
        let forwarding = MapEventForwardingSpy()
        given(map).zoomLevel.willReturn(14)

        // Forward the map event.
        mapCoordinator.onViewProxyChanged = { forwarding.record(.proxyUpdated($0)) }

        // Report a region change caused by a pan gesture.
        mapCoordinator.handleRegionChange(map, reason: .gesturePan)

        // Verify synchronous proxy delivery with the map state and change reason.
        #expect(forwarding.events.count == 1)
        guard case let .proxyUpdated(reportedProxy)? = forwarding.events.first else {
            Issue.record("The region change did not report a map proxy.")
            return
        }
        #expect(reportedProxy.zoomLevel == 14)
        #expect(reportedProxy.lastReasonForChange == .gesturePan)
    }
}
