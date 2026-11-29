import MapLibre
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol CameraCoordinating: AnyObject {
    @MainActor func applyCameraChangeFromStateUpdate(
        _ mapView: MLNMapViewRepresentable,
        camera: MapViewCamera,
        animated: Bool,
        reframing: Bool
    )

    @MainActor func applyCameraChangeFromMapUpdate(
        _ mapView: MLNMapViewRepresentable,
        reason: CameraChangeReason,
        onChange: @escaping @MainActor (MapViewCamera) -> Void
    )

    @MainActor func refitAfterResize(
        _ mapView: MLNMapViewRepresentable,
        camera: MapViewCamera,
        disabled: Bool,
        animated: Bool
    )

    @MainActor func mapHasIdled()
    @MainActor func mapWasRemoved()
}

/// Coordinates camera requests and suppresses feedback until the map becomes idle.
@MainActor
final class CameraCoordinator: CameraCoordinating {
    // This records the last scheduled request, before the deferred map update executes.
    private var snapshotCamera: MapViewCamera?
    private let updates: any CameraUpdateGating

    init(updates: any CameraUpdateGating = CameraUpdateGate()) {
        self.updates = updates
    }

    func applyCameraChangeFromStateUpdate(
        _ mapView: MLNMapViewRepresentable,
        camera: MapViewCamera,
        animated: Bool = true,
        reframing: Bool = false
    ) {
        // Content inset changes interrupt animations. MapLibre reframes active tracking itself.
        let isReframing = reframing
            && !(camera.state.isTrackingUserLocation && mapView.userTrackingMode != .none)
        guard camera != snapshotCamera || isReframing else { return }

        snapshotCamera = camera
        updates.run(unlock: true) { [weak self, weak updates] in
            guard self != nil else {
                updates?.cancel()
                return
            }
            mapView.apply(camera: camera, animated: animated)
        }
    }

    func applyCameraChangeFromMapUpdate(
        _ mapView: MLNMapViewRepresentable,
        reason: CameraChangeReason,
        onChange: @escaping @MainActor (MapViewCamera) -> Void
    ) {
        switch reason {
        case .gesturePan, .gesturePinch, .gestureRotate, .gestureZoomIn,
             .gestureZoomOut, .gestureOneFingerZoom, .gestureTilt:
            break
        case .programmatic, .resetNorth, .transitionCancelled:
            return
        }
        guard !updates.isClosed else { return }
        updates.run(unlock: false) { [weak self, weak updates] in
            guard self != nil else {
                updates?.cancel()
                return
            }
            onChange(.center(
                mapView.centerCoordinate,
                zoom: mapView.zoomLevel,
                pitch: mapView.camera.pitch,
                pitchRange: mapView.cameraPitchRange,
                direction: mapView.direction,
                reason: reason
            ))
        }
    }

    func refitAfterResize(
        _ mapView: MLNMapViewRepresentable,
        camera: MapViewCamera,
        disabled: Bool,
        animated: Bool
    ) {
        guard !disabled, mapView.frame.size != .zero, camera == snapshotCamera else { return }
        switch camera.state {
        case .rect, .showcase:
            applyCameraChangeFromStateUpdate(mapView, camera: camera, animated: animated, reframing: true)
        case .centered, .trackingUserLocation, .trackingUserLocationWithHeading, .trackingUserLocationWithCourse:
            break
        }
    }

    func mapHasIdled() {
        updates.finish()
    }

    func mapWasRemoved() {
        updates.cancel()
    }
}
