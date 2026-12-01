import Testing
@testable import MapLibreSwiftUI

@MainActor
struct LayerTests {
    @Test("A fill layer renders the configured polygon")
    func fill() async throws {
        // Compare the rendered map with its reference image.
        try await assertView {
            FillStyleLayerPreview()
        }
    }

    @Test("A polyline layer renders the configured line")
    func polyline() async throws {
        // Compare the rendered map with its reference image.
        try await assertView {
            PolylineMapView(styleURL: demoTilesURL)
                .ignoresSafeArea(.all)
        }
    }
}
