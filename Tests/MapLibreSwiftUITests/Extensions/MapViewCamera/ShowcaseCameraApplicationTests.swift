import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct ShowcaseCameraApplicationTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    let fittedCamera = MLNMapCamera()
    let shape = MLNShapeCollection(shapes: [])

    init() {
        given(map).cameraThatFitsShape(.any, direction: .any, edgePadding: .any).willReturn(fittedCamera)
    }

    @Test("A showcase forwards its shape and padding to native camera fitting")
    func fitShape() {
        let padding = UIEdgeInsets(top: 10, left: 20, bottom: 30, right: 40)

        map.apply(camera: .showcase(shapeCollection: shape, edgePadding: padding), animated: false)

        verify(map).cameraThatFitsShape(.value(shape), direction: .value(0), edgePadding: .value(padding)).called(1)
    }

    @Test("A showcase applies the fitted native camera with the requested animation", arguments: [false, true])
    func applyFittedCamera(animated: Bool) {
        map.apply(camera: .showcase(shapeCollection: shape), animated: animated)

        verify(map).setCamera(.value(fittedCamera), animated: .value(animated)).called(1)
    }

    @Test("A showcase stops user tracking")
    func stopTracking() {
        map.apply(camera: .showcase(shapeCollection: shape), animated: false)

        verify(map).userTrackingMode(newValue: .value(.none)).setCalled(1)
    }

    @Test("A showcase resets the minimum pitch to zero")
    func resetMinimumPitch() {
        map.apply(camera: .showcase(shapeCollection: shape), animated: false)

        verify(map).minimumPitch(newValue: .value(0)).setCalled(1)
    }

    @Test("A showcase resets the maximum pitch to zero")
    func resetMaximumPitch() {
        map.apply(camera: .showcase(shapeCollection: shape), animated: false)

        verify(map).maximumPitch(newValue: .value(0)).setCalled(1)
    }

    @Test("A showcase resets the direction to zero (north up)")
    func resetDirection() {
        map.apply(camera: .showcase(shapeCollection: shape), animated: false)

        verify(map).direction(newValue: .value(0)).setCalled(1)
    }

    @Test("A showcase fits its shape without setting visible coordinate bounds")
    func omitVisibleBounds() {
        map.apply(camera: .showcase(shapeCollection: shape), animated: false)

        verify(map).setVisibleCoordinateBounds(.any, edgePadding: .any, animated: .any, completionHandler: .any)
            .called(0)
    }
}
