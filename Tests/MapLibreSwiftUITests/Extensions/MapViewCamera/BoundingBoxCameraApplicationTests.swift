import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct BoundingBoxCameraApplicationTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let bounds = MLNCoordinateBounds.arrange()

    @Test("A bounding box forwards its bounds, padding, and animation to MapLibre", arguments: [false, true])
    func forwardBounds(animated: Bool) {
        // Prepare the camera update state.
        let bounds = MLNCoordinateBounds.arrange(
            sw: .init(latitude: 40, longitude: 10),
            ne: .init(latitude: 50, longitude: 20)
        )
        let padding = UIEdgeInsets(top: 10, left: 20, bottom: 30, right: 40)

        // Apply the camera configuration.
        map.apply(camera: .boundingBox(bounds, edgePadding: padding), animated: animated)

        // Verify the native camera updates.
        verify(map).setVisibleCoordinateBounds(
            .value(bounds), edgePadding: .value(padding), animated: .value(animated), completionHandler: .any
        ).called(1)
    }

    @Test("A bounding box does not install a native completion handler")
    func omitCompletion() {
        // Prepare the camera update state.
        var hasNoCompletion = false
        given(map).setVisibleCoordinateBounds(.any, edgePadding: .any, animated: .any, completionHandler: .any)
            .willProduce { _, _, _, completion in hasNoCompletion = completion == nil }

        // Apply the camera configuration.
        map.apply(camera: .boundingBox(bounds), animated: false)

        // Verify the native camera updates.
        #expect(hasNoCompletion)
    }

    @Test("A bounding box resets the minimum pitch to zero")
    func resetMinimumPitch() {
        // Apply the camera configuration.
        map.apply(camera: .boundingBox(bounds), animated: false)

        // Verify the native camera updates.
        verify(map).minimumPitch(newValue: .value(0)).setCalled(1)
    }

    @Test("A bounding box resets the maximum pitch to zero")
    func resetMaximumPitch() {
        // Apply the camera configuration.
        map.apply(camera: .boundingBox(bounds), animated: false)

        // Verify the native camera updates.
        verify(map).maximumPitch(newValue: .value(0)).setCalled(1)
    }

    @Test("A bounding box resets the direction to zero")
    func resetDirection() {
        // Apply the camera configuration.
        map.apply(camera: .boundingBox(bounds), animated: false)

        // Verify the native camera updates.
        verify(map).direction(newValue: .value(0)).setCalled(1)
    }
}
