import CoreLocation
import MapLibre
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapCameraAnimationTests {
    /// Every camera factory must expose the same explicit animation choice.
    @Test(arguments: [true, false])
    func factoriesPreserveAnimationPreference(animated: Bool) {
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
        #expect(cameras.allSatisfy { $0.animated == animated })
    }

    /// Existing factory calls keep Native animation enabled, and editing a camera retains the user's preference.
    @Test func defaultsAndCameraOperations() {
        #expect(MapViewCamera.default().animated)
        #expect(MapViewCamera.center(.init(latitude: 0, longitude: 0), zoom: 12).animated)
        #expect(MapViewCamera.trackUserLocation().animated)
        #expect(MapViewCamera.trackUserLocationWithHeading().animated)
        #expect(MapViewCamera.trackUserLocationWithCourse().animated)
        #expect(MapViewCamera.boundingBox(.init()).animated)
        #expect(MapViewCamera.showcase(shapeCollection: MLNShapeCollection(shapes: [])).animated)

        var camera = MapViewCamera.default(animated: false)
        camera.setZoom(14)
        camera.setPitch(30)
        #expect(!camera.animated)
        camera.pan(.right)
        #expect(!camera.animated)
    }
}
