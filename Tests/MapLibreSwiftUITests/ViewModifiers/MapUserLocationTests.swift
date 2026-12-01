import CoreLocation
import Foundation
import MapLibre
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapUserLocationTests {
    @Test("Showing location uses the installed manager without starting tracking")
    func showLocation() throws {
        // Prepare the map and location manager.
        let manager = RecordingLocationManager()
        let map = MLNMapView()
        map.locationManager = manager
        let coordinator = try makeCoordinator()

        // Update location visibility.
        coordinator.updateUserLocationVisibility(true, on: map)

        // Verify visibility without camera tracking.
        #expect(map.showsUserLocation)
        #expect(map.userTrackingMode == .none)

        // Verify the installed manager handles location updates.
        #expect(map.locationManager === manager)
        #expect(manager.locationStarts == 1)
        #expect(map.shouldRequestAuthorizationToUseLocationServices)
    }

    @Test("Unchanged visibility respects Native shutdown after a location error")
    func preserveShutdown() throws {
        // Prepare the map and location manager.
        let map = MLNMapView()
        let manager = RecordingLocationManager()
        map.locationManager = manager
        let coordinator = try makeCoordinator()

        // Update location visibility.
        coordinator.updateUserLocationVisibility(true, on: map)

        // Simulate Native disabling location after an authorization error.
        manager.delegate?.locationManager(manager, didFailWithError: CLError(.denied))

        // Verify location visibility and manager activity.
        #expect(!map.showsUserLocation)

        // Prepare the map and location manager.
        let starts = manager.locationStarts

        // Repeat the unchanged visibility request.
        coordinator.updateUserLocationVisibility(true, on: map)

        // Verify location visibility and manager activity.
        #expect(!map.showsUserLocation)
        #expect(manager.locationStarts == starts)

        // Toggle visibility to restart location updates.
        coordinator.updateUserLocationVisibility(false, on: map)
        coordinator.updateUserLocationVisibility(true, on: map)

        // Verify location visibility and manager activity.
        #expect(map.showsUserLocation)
        #expect(manager.locationStarts == starts + 1)
    }

    private func makeCoordinator() throws -> MapViewCoordinator<MLNMapViewController> {
        let url = try #require(URL(string: "https://maplibre.org"))
        return MapViewCoordinator(parent: MapView(styleURL: url), onGesture: { _, _ in },
                                  onViewProxyChanged: { _ in }, proxyUpdateMode: .onFinish)
    }
}

@MainActor
private final class RecordingLocationManager: NSObject, @preconcurrency MLNLocationManager {
    weak var delegate: (any MLNLocationManagerDelegate)?
    var headingOrientation: CLDeviceOrientation = .portrait
    var authorizationStatus: CLAuthorizationStatus = .authorizedWhenInUse
    var locationStarts = 0
    func requestWhenInUseAuthorization() {}
    func requestAlwaysAuthorization() {}
    func startUpdatingLocation() {
        locationStarts += 1
    }

    func stopUpdatingLocation() {}
    func startUpdatingHeading() {}
    func stopUpdatingHeading() {}
    func dismissHeadingCalibrationDisplay() {}
}
