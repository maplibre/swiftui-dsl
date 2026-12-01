import Foundation
import SwiftUI
@testable import MapLibreSwiftUI

@MainActor
extension MapView where T == MLNMapViewController {
    static func arrange(
        camera: Binding<MapViewCamera> = .constant(.default())
    ) -> MapView<MLNMapViewController> {
        MapView(styleURL: URL(fileURLWithPath: "/map-style.json"), camera: camera)
    }
}
