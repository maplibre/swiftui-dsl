import MapLibre
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct TrackingCameraLayoutTests {
    let map = MockMLNMapViewRepresentable(policy: .relaxedVoid)
    nonisolated static let cameras: [MapViewCamera] = [
        .trackUserLocation(pitch: 30, pitchRange: .freeWithinRange(minimum: 5, maximum: 45)),
        .trackUserLocationWithHeading(pitch: 30, pitchRange: .freeWithinRange(minimum: 5, maximum: 45)),
        .trackUserLocationWithCourse(pitch: 30, pitchRange: .freeWithinRange(minimum: 5, maximum: 45)),
    ]

    init() {
        given(map).frame.willReturn(.zero)
    }

    @Test("Before layout, tracking does not center the map independently of tracking",
          arguments: TrackingCameraLayoutTests.cameras)
    func omitCenter(camera: MapViewCamera) {
        map.apply(camera: camera, animated: false)

        verify(map).setCenter(.any, zoomLevel: .any, direction: .any, animated: .any).called(0)
    }

    @Test("Before layout, tracking applies pitch before restoring the minimum pitch limit",
          arguments: TrackingCameraLayoutTests.cameras)
    func restoreMinimum(camera: MapViewCamera) {
        var values: [Double] = []
        when(map).minimumPitch(newValue: .value(30)).performOnSet { values.append(30) }
        when(map).minimumPitch(newValue: .value(5)).performOnSet { values.append(5) }

        map.apply(camera: camera, animated: false)

        #expect(values == [30, 5])
        verify(map).minimumPitch(newValue: .any).setCalled(2)
    }

    @Test("Before layout, tracking applies pitch before restoring the maximum pitch limit",
          arguments: TrackingCameraLayoutTests.cameras)
    func restoreMaximum(camera: MapViewCamera) {
        var values: [Double] = []
        when(map).maximumPitch(newValue: .value(30)).performOnSet { values.append(30) }
        when(map).maximumPitch(newValue: .value(45)).performOnSet { values.append(45) }

        map.apply(camera: camera, animated: false)

        #expect(values == [30, 45])
        verify(map).maximumPitch(newValue: .any).setCalled(2)
    }
}
