import CoreLocation
import MapLibre
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapCameraAnimationTests {
    @Test("Every camera factory preserves the explicit animation preference", arguments: [true, false])
    func factoryAnimation(animated: Bool) {
        // Prepare the camera update state.
        let coordinate = CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522)
        let cameras: [MapViewCamera] = [
            .default(animated: animated),
            .center(coordinate, zoom: 12, animated: animated),
            .trackUserLocation(animated: animated),
            .trackUserLocationWithHeading(animated: animated),
            .trackUserLocationWithCourse(animated: animated),
            .boundingBox(MLNCoordinateBounds(sw: coordinate, ne: coordinate), animated: animated),
            .showcase(shapeCollection: MLNShapeCollection(shapes: []), animated: animated),
        ]

        // Verify the animation preference.
        #expect(cameras.allSatisfy { $0.animated == animated })
    }

    @Test(
        "Camera factories default to animation and camera operations preserve an explicit disabled preference"
    )
    func operationAnimation() {
        // Verify the animation preference.
        #expect(MapViewCamera.default().animated)
        #expect(MapViewCamera.center(.init(latitude: 0, longitude: 0), zoom: 12).animated)
        #expect(MapViewCamera.trackUserLocation().animated)
        #expect(MapViewCamera.trackUserLocationWithHeading().animated)
        #expect(MapViewCamera.trackUserLocationWithCourse().animated)
        #expect(MapViewCamera.boundingBox(.init()).animated)
        #expect(MapViewCamera.showcase(shapeCollection: MLNShapeCollection(shapes: [])).animated)

        // Prepare the camera update state.
        var camera = MapViewCamera.default(animated: false)

        // Change the camera state.
        camera.setZoom(14)
        camera.setPitch(30)

        // Verify the animation preference.
        #expect(!camera.animated)

        // Change the camera state.
        camera.pan(.right)

        // Verify the animation preference.
        #expect(!camera.animated)
    }
}
