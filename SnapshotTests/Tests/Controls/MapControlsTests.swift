import CoreLocation
import MapLibreSwiftDSL
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct MapControlsTests {
    // NOTE: The map views in this test intentionally have a non-north orientation
    // so that the compass will be rendered if present.

    @Test("An empty control collection hides the default map controls")
    func empty() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                // No controls
            }
        }, testName: "emptyControls()")
    }

    @Test("A logo-only control collection shows only the logo")
    func logo() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                LogoView()
            }
        }, testName: "logoOnly()")
    }

    @Test("The logo follows its requested top-left position")
    func logoPosition() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                LogoView()
                    .position(.topLeft)
            }
        }, testName: "logoChangePosition()")
    }

    @Test("A compass-only control collection shows only the compass")
    func compass() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                CompassView()
            }
        }, testName: "compassOnly()")
    }

    @Test("The compass follows its requested top-left position")
    func compassPosition() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                CompassView()
                    .position(.topLeft)
            }
        }, testName: "compassChangePosition()")
    }

    @Test("An attribution-only control collection shows only attribution")
    func attribution() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                AttributionButton()
            }
        }, testName: "attributionOnly()")
    }

    @Test("Attribution follows its requested top-left position")
    func attributionPosition() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(CLLocationCoordinate2D(), zoom: 4, direction: 45))
            )
            .mapControls {
                AttributionButton()
                    .position(.topLeft)
            }
        }, testName: "attributionChangePosition()")
    }
}
