import InternalUtils
import MapLibre
import MapLibreSwiftDSL
import SwiftUI

struct SourceRefreshMapView: View {
    let styleURL: URL
    @State private var refreshCount = 0
    @State private var isRefreshing = true

    var body: some View {
        MapView(styleURL: styleURL, camera: .constant(.center(
            CLLocationCoordinate2D(latitude: 0, longitude: 0), zoom: 12
        ))) {
            let offset = Double(refreshCount % 10) * 0.0002
            let source = ShapeSource(identifier: "refresh-route", options: [.lineDistanceMetrics: true]) {
                MLNPolylineFeature(coordinates: [
                    CLLocationCoordinate2D(latitude: -0.01, longitude: -0.02),
                    CLLocationCoordinate2D(latitude: 0.01 + offset, longitude: 0),
                    CLLocationCoordinate2D(latitude: -0.01, longitude: 0.02),
                ])
                MLNPointFeature(coordinate: CLLocationCoordinate2D(latitude: 0.01 + offset, longitude: 0))
            }
            LineStyleLayer(identifier: "refresh-casing", source: source)
                .lineColor(.white)
                .lineWidth(14)
            LineStyleLayer(identifier: "refresh-line", source: source)
                .lineWidth(8)
                .lineGradient(stops: [.init(progress: 0, color: .blue), .init(progress: 1, color: .red)])
            CircleStyleLayer(identifier: "refresh-waypoint", source: source)
                .color(.green)
                .radius(10)
        }
        .overlay(alignment: .top) {
            VStack {
                Text("Source refreshes: \(refreshCount)")
                Button(isRefreshing ? "Pause" : "Resume") { isRefreshing.toggle() }
            }
            .padding()
            .background(.regularMaterial)
        }
        .task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 200_000_000)
                } catch {
                    return
                }
                if isRefreshing {
                    refreshCount += 1
                }
            }
        }
    }
}

#Preview("Source refresh") {
    SourceRefreshMapView(styleURL: demoTilesURL)
}
