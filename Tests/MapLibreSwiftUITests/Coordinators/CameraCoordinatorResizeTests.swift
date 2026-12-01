import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct CameraCoordinatorResizeTests {
    let updates = MockCameraUpdateGating(policy: .relaxedVoid)
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let coordinator: CameraCoordinator

    init() {
        coordinator = CameraCoordinator(updates: updates)
        given(map).frame
            .willReturn(CGRect(x: 0, y: 0, width: 320, height: 240))
    }

    @Test("Resize refits the last requested fitted camera", arguments: [
        MapViewCamera.boundingBox(.arrange()),
        .showcase(shapeCollection: .arrange()),
    ])
    func refit(camera: MapViewCamera) {
        // Request the initial camera.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        // Resize with the same camera.
        coordinator.refitAfterResize(map, camera: camera, disabled: false, animated: true)

        verify(updates).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(2)
    }

    @Test("Resize preserves centered and tracking cameras", arguments: [
        MapViewCamera.default(),
        .trackUserLocation(),
        .trackUserLocationWithHeading(),
        .trackUserLocationWithCourse(),
    ])
    func dontRefit(camera: MapViewCamera) {
        // Request the initial camera.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)

        // Resize with the same camera.
        coordinator.refitAfterResize(map, camera: camera, disabled: false, animated: true)

        verify(updates).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
    }

    @Test("Resize does not refit when .mapCameraDisabled(true) is set")
    func skipDisabledCamera() {
        let camera = MapViewCamera.boundingBox(.arrange())
        let mapCameraDisabled = true

        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        coordinator.refitAfterResize(map, camera: camera, disabled: mapCameraDisabled, animated: true)

        verify(updates).run(unlock: .any, completion: .any, .any).called(1)
    }

    @Test("Resize skips a map without a size")
    func skipZeroSize() {
        let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
        given(map).frame.willReturn(.zero)

        // Schedule the initial camera request.
        let camera = MapViewCamera.boundingBox(.arrange())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        verify(updates).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        updates.reset([.verify])

        // Resize must not schedule a refit before the map has a size.
        coordinator.refitAfterResize(map, camera: camera, disabled: false, animated: true)
        verify(updates).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Resize skips refitting when the binding differs from the last requested camera")
    func skipRefitForUnappliedBindingChange() {
        let lastRequestedCamera = MapViewCamera.boundingBox(.arrange())
        let currentBindingCamera = MapViewCamera.boundingBox(.arrange(ne: .init(latitude: 10, longitude: 20)))

        // Record the camera from the last state update.
        coordinator.applyCameraChangeFromStateUpdate(map, camera: lastRequestedCamera)
        verify(updates).run(unlock: .value(true), completion: .value(.idleAfterStart), .any).called(1)
        updates.reset([.verify])

        // Pass a changed binding value before scheduling its state update.
        coordinator.refitAfterResize(map, camera: currentBindingCamera, disabled: false, animated: true)
        verify(updates).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Resize without a previous camera request does not schedule work")
    func beforeSnapshotCameraSet() {
        coordinator.refitAfterResize(map, camera: .boundingBox(.arrange()), disabled: false, animated: true)
        verify(updates).run(unlock: .any, completion: .any, .any).called(0)
    }

    @Test("Resize forwards the requested animation setting to the map")
    func forwardAnimation() {
        let camera = MapViewCamera.boundingBox(.arrange())
        coordinator.applyCameraChangeFromStateUpdate(map, camera: camera)
        given(updates).run(unlock: .any, completion: .any, .any).willProduce { _, _, update in update() }

        coordinator.refitAfterResize(map, camera: camera, disabled: false, animated: false)
        verify(map).setVisibleCoordinateBounds(
            .any, edgePadding: .any, animated: .value(false), completionHandler: .any
        ).called(1)
    }
}
