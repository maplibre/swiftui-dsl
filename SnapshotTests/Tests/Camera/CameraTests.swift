import Testing
@testable import MapLibreSwiftUI

@MainActor
struct CameraTests {
    @Test("A centered camera renders Switzerland at the requested zoom")
    func centered() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            MapView(
                styleURL: demoTilesURL,
                camera: .constant(.center(switzerland, zoom: 6))
            )
            .ignoresSafeArea(.all)
        }, testName: "centeredCamera()")
    }

    @Test("A showcase camera fits the polyline in the visible map")
    func showcase() async throws {
        // Compare the rendered map with its reference image.
        try await assertView(content: {
            CameraShowcasePolylinePreview(styleURL: demoTilesURL)
                .ignoresSafeArea(.all)
        }, testName: "showcasePolyline()")
    }
}
