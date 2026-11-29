import MapLibre
import MapLibreSwiftDSL
import Mockable
import SwiftUI
import Testing
import XCTest
@testable import MapLibreSwiftUI

@MainActor
struct SourcesCoordinatorIntegrationTests {
    @Test func retainsIdentityAndUpdatesFeatureAttributes() async throws {
        try await withMap { map, coordinator, url in
            let original = try #require(map.style?.source(withIdentifier: "route") as? MLNShapeSource)
            for update in 0 ..< 5 {
                coordinator.parent = MapView(styleURL: url, camera: .constant(.center(
                    CLLocationCoordinate2D(latitude: Double(update), longitude: 0), zoom: 10
                ))) {
                    LineStyleLayer(identifier: "line", source: source())
                }
                coordinator.updateLayers(mapView: map)
                #expect(map.style?.source(withIdentifier: "route") === original)
            }
            coordinator.parent = view(url, source: source(latitude: 12, name: "replacement"))
            coordinator.updateLayers(mapView: map)
            #expect(map.style?.source(withIdentifier: "route") === original)
            let collection = try #require(original.shape as? MLNShapeCollectionFeature)
            let point = try #require(collection.shapes.first as? MLNPointFeature)
            #expect(point.coordinate.latitude == 12)
            #expect(point.attributes["name"] as? String == "replacement")
        }
    }

    @Test func styleReloadUsesLatestDeclarations() async throws {
        try await withMap { map, coordinator, url in
            let original = try #require(map.style?.source(withIdentifier: "route"))
            let nextURL = url.deletingLastPathComponent().appendingPathComponent("next.json")
            try FileManager.default.copyItem(at: url, to: nextURL)
            let loaded = XCTestExpectation(description: "Replacement style loaded")
            coordinator.onStyleLoaded = { _ in loaded.fulfill() }
            coordinator.parent = view(nextURL, source: source(latitude: 22))
            coordinator.updateStyleSource(.url(nextURL), mapView: map)
            coordinator.updateLayers(mapView: map)
            await XCTestCase().fulfillment(of: [loaded], timeout: 10)
            let replacement = try #require(map.style?.source(withIdentifier: "route") as? MLNShapeSource)
            #expect(replacement !== original)
            #expect(replacement.shape?.coordinate.latitude == 22)
            coordinator.updateLayers(mapView: map)
            #expect(map.style?.source(withIdentifier: "route") === replacement)
        }
    }

    @Test func updateDuringNativeAttributionHTMLParsingRetainsSource() async throws {
        try await withMap { map, coordinator, _ in
            let original = try #require(map.style?.source(withIdentifier: "route"))
            let tile = MLNVectorTileSource(
                identifier: "attribution",
                tileURLTemplates: ["https://example.com/{z}/{x}/{y}.pbf"],
                options: [
                    .attributionHTMLString: "<a href='https://example.com'>Source reconciliation test</a>",
                ]
            )
            map.style?.addSource(tile)
            var isParsing = true
            var updatedDuringParsing = false
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated {
                    guard isParsing else { return }
                    coordinator.updateLayers(mapView: map)
                    updatedDuringParsing = true
                    #expect(map.style?.source(withIdentifier: "route") === original)
                }
            }
            let attributions = tile.attributionInfos
            isParsing = false
            #expect(!attributions.isEmpty)
            #expect(updatedDuringParsing)
            #expect(map.style?.source(withIdentifier: "route") === original)
        }
    }

    @Test func forwardsLatestDeclarationsToInjectedCoordinator() async throws {
        let sources = MockSourcesCoordinating()
        given(sources).updateSources(in: .any, layers: .any, replacing: .any).willReturn(false)
        try await withMap(sourcesCoordinator: sources) { map, coordinator, url in
            sources.reset([.verify])
            coordinator.parent = MapView(styleURL: url) {
                LineStyleLayer(identifier: "latest", source: source(latitude: 12))
            }

            coordinator.updateLayers(mapView: map)

            verify(sources).updateSources(
                in: .matching { $0 === map.style },
                layers: .matching { $0.map(\.identifier) == ["latest"] },
                replacing: .matching { $0.isEmpty }
            ).called(1)
            #expect(map.style?.layer(withIdentifier: "latest") == nil)
        }
    }

    private func source(latitude: Double = 1, name: String = "original",
                        options: [MLNShapeSourceOption: Any]? = nil) -> ShapeSource
    {
        ShapeSource(identifier: "route", options: options) {
            let point = MLNPointFeature(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: 2))
            point.attributes = ["name": name]
            point
        }
    }

    private func view(_ url: URL, source: Source) -> MapView<MLNMapViewController> {
        MapView(styleURL: url) { LineStyleLayer(identifier: "line", source: source) }
    }

    private func withMap(
        sourcesCoordinator: any SourcesCoordinating = SourcesCoordinator(),
        body: @MainActor (MLNMapView, MapViewCoordinator<MLNMapViewController>, URL) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("style.json")
        try #"{"version":8,"sources":{},"layers":[]}"#.write(to: url, atomically: true, encoding: .utf8)
        let coordinator = MapViewCoordinator(
            parent: view(url, source: source()),
            onGesture: { _, _ in },
            onViewProxyChanged: { _ in },
            proxyUpdateMode: .onFinish,
            sourcesCoordinator: sourcesCoordinator
        )
        let loaded = XCTestExpectation(description: "Local style loaded")
        coordinator.onStyleLoaded = { _ in loaded.fulfill() }
        let map = MLNMapView(frame: CGRect(x: 0, y: 0, width: 320, height: 240), styleURL: url)
        coordinator.mapView = map
        map.delegate = coordinator
        defer { map.delegate = nil }
        coordinator.updateLayers(mapView: map)
        await XCTestCase().fulfillment(of: [loaded], timeout: 10)
        try await body(map, coordinator, url)
    }
}
