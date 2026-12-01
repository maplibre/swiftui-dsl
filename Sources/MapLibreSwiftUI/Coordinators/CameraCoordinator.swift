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
    // Tracks the last state request, including binding feedback that needs no native update.
    private var snapshotCamera: MapViewCamera?
    private var lastCameraWrittenToBinding: MapViewCamera?
    private var deferredCameraBindingUpdate: (@MainActor () -> Void)?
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
        // Return if this value came from the map and already describes its camera, unless reframing is needed.
        let matchesBindingFeedback = camera.state == lastCameraWrittenToBinding?.state
            && camera.lastReasonForChange == lastCameraWrittenToBinding?.lastReasonForChange
        if matchesBindingFeedback, !isReframing {
            snapshotCamera = camera
            lastCameraWrittenToBinding = nil
            return
        }
        // An animation preference change alone must not move the camera.
        let hasSameViewpoint = camera.state == snapshotCamera?.state
            && camera.lastReasonForChange == snapshotCamera?.lastReasonForChange
        guard !hasSameViewpoint || isReframing else {
            snapshotCamera = camera
            return
        }

        lastCameraWrittenToBinding = nil
        deferredCameraBindingUpdate = nil
        snapshotCamera = camera
        let animated = animated && camera.animated
        updates.run(unlock: true, completion: .idleAfterStart) { [weak self, weak updates] in
            guard let self else {
                updates?.cancel()
                return
            }
            deferredCameraBindingUpdate = nil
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
        deferredCameraBindingUpdate = { [weak self] in
            let reportedCamera = MapViewCamera.center(
                mapView.centerCoordinate,
                zoom: mapView.zoomLevel,
                pitch: mapView.camera.pitch,
                pitchRange: mapView.cameraPitchRange,
                direction: mapView.direction,
                reason: reason
            )
            self?.lastCameraWrittenToBinding = reportedCamera
            onChange(reportedCamera)
        }
        guard !updates.isClosed else { return }
        scheduleGestureReport()
    }

    private func scheduleGestureReport() {
        updates.run(unlock: false, completion: .idleAndExecution) { [weak self, weak updates] in
            guard let self else {
                updates?.cancel()
                return
            }
            let updateBinding = deferredCameraBindingUpdate
            deferredCameraBindingUpdate = nil
            updateBinding?()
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
        // Gesture changes during a closed gate still need to reach the camera binding.
        // Once the gate opens, queue a binding write with the map's final camera position.
        guard deferredCameraBindingUpdate != nil, !updates.isClosed else { return }
        scheduleGestureReport()
        updates.finish()
    }

    func mapWasRemoved() {
        deferredCameraBindingUpdate = nil
        updates.cancel()
    }
}
