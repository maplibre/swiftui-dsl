import CoreLocation
import MapLibreSwiftDSL
import SwiftUI
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct DataDrivenRotationTests {
    @Test("Symbol rotation follows feature data")
    func snapshot() async throws {
        // Prepare the map content and completion state.
        let kenya = CLLocationCoordinate2D(latitude: -1.286, longitude: 36.817)
        let source = symbolTestSource(around: kenya)

        // Compare the rendered map with its reference image.
        try await assertView {
            MapView(styleURL: demoTilesURL, camera: .constant(.center(kenya, zoom: 12))) {
                SymbolStyleLayer(identifier: "rotated-symbols", source: source)
                    .iconImage(previewSymbol(named: "location.north.circle.fill"))
                    .iconRotation(featurePropertyNamed: "heading")
            }
            .ignoresSafeArea(.all)
        }
    }
}
