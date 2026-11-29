import MapLibre
import MapLibreSwiftDSL
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct SourcesCoordinatorTests {
    let style = MockMLNStyleRepresentable(policy: .relaxedVoid)
    let coordinator = SourcesCoordinator()
    private let contents = StyleContents()

    init() {
        given(style).layers.willProduce { [contents] in contents.layers }
        given(style).layer(withIdentifier: .any).willProduce { [contents] id in
            contents.layers.first { $0.identifier == id }
        }
        given(style).source(withIdentifier: .any).willProduce { [contents] in contents.sources[$0] }
        given(style).addSource(.any).willProduce { [contents] in contents.sources[$0.identifier] = $0 }
        given(style).removeSource(.any).willProduce { [contents] in contents.sources[$0.identifier] = nil }
        given(style).removeLayer(.any).willProduce { [contents] layer in
            contents.layers.removeAll { $0 === layer }
        }
    }

    @Test("Identical declarations do not construct or remove another source")
    func retainSource() throws {
        let declaration = source()
        let original = try #require(install(declaration) as? MLNShapeSource)
        let shape = original.shape

        #expect(update([line(declaration)]))

        #expect(original.shape === shape)

        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
        #expect(style.source(withIdentifier: "route") === original)
    }

    @Test("Changed data updates geometry and attributes on the retained source")
    func updateFeatureData() throws {
        let original = try #require(install(source()) as? MLNShapeSource)

        #expect(update([line(source(latitude: 12, name: "replacement"))]))

        let collection = try #require(original.shape as? MLNShapeCollectionFeature)
        let point = try #require(collection.shapes.first as? MLNPointFeature)
        #expect(point.coordinate.latitude == 12)
        #expect(point.attributes["name"] as? String == "replacement")
        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Two layers share one source construction")
    func shareSource() {
        let declaration = CountingSource()

        #expect(update([line(declaration, id: "first"), line(declaration, id: "second")]))

        #expect(declaration.constructions == 1)
        verify(style).addSource(.any).called(1)
    }

    @Test("Removing one declaration preserves a source used by another layer")
    func preserveSharedSource() throws {
        let declaration = source()
        _ = try install(declaration)
        #expect(update([line(declaration, id: "first"), line(declaration, id: "second")]))

        #expect(update([line(declaration, id: "second")]))

        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
    }

    @Test("Obsolete sources are removed after their managed layers")
    func removeObsoleteSource() throws {
        let original = try install(source())
        let layer = MLNLineStyleLayer(identifier: "line", source: original)
        contents.layers = [layer]
        var operations: [String] = []
        when(style).removeLayer(.any).perform { operations.append("layer") }
        when(style).removeSource(.any).perform { operations.append("source") }

        #expect(update([], replacing: [layer]))

        #expect(operations == ["layer", "source"])
    }

    @Test(
        "Constructor option changes replace the source",
        arguments: [MLNShapeSourceOption.clustered, .lineDistanceMetrics]
    )
    func replaceOptions(option: MLNShapeSourceOption) throws {
        let original = try install(source())

        #expect(update([line(source(options: [option: true]))]))

        verify(style).removeSource(.matching { $0 === original }).called(1)
        verify(style).addSource(.matching { $0 !== original }).called(1)
    }

    @Test("URL changes update the retained source")
    func updateURL() throws {
        let original = try #require(install(source()) as? MLNShapeSource)
        for name in ["first", "second"] {
            let url = URL(fileURLWithPath: "/tmp/\(name).geojson")
            let declaration = ShapeSource(identifier: "route") {
                // swiftformat:disable:next redundantReturn
                return .geoJSONURL(url)
            }

            #expect(update([line(declaration)]))
            #expect(original.url == url)
        }
        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
    }

    @Test("Geometry data replaces URL data without source replacement")
    func replaceURLWithShapes() throws {
        let declaration = ShapeSource(identifier: "route") {
            // swiftformat:disable:next redundantReturn
            return .geoJSONURL(URL(fileURLWithPath: "/tmp/route.geojson"))
        }
        let original = try #require(install(declaration) as? MLNShapeSource)
        let shapes = ShapeSource(identifier: "route") {
            MLNPolyline(coordinates: [.init(latitude: 7, longitude: 8), .init(latitude: 7, longitude: 9)])
        }

        #expect(update([line(shapes)]))

        #expect(original.shape is MLNShapeCollection)
        #expect(!(original.shape is MLNShapeCollectionFeature))
        verify(style).removeSource(.any).called(0)
    }

    @Test("Conflicting source declarations leave the previous content intact")
    func rejectConflictingSources() throws {
        _ = try install(source())

        #expect(!update([line(source(latitude: 1), id: "first"), line(source(latitude: 2), id: "second")]))

        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
        verify(style).removeLayer(.any).called(0)
    }

    @Test("Unknown custom source compatibility requires replacement")
    func replaceCustomSource() throws {
        let declaration = CountingSource()
        let original = try install(declaration)

        #expect(update([line(declaration)]))

        #expect(declaration.constructions == 2)
        verify(style).removeSource(.matching { $0 === original }).called(1)
        verify(style).addSource(.any).called(2)
    }

    @Test("Native source references transfer ownership to the caller")
    func preserveCallerSource() throws {
        let original = try install(source())
        let layer = LineStyleLayer(identifier: "line", source: original)
        #expect(update([layer]))

        #expect(update([]))

        verify(style).removeSource(.any).called(0)
    }

    @Test("A new caller source is added once and remains unmanaged")
    func addCallerSource() {
        let native = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        let layer = LineStyleLayer(identifier: "line", source: native)
        #expect(update([layer]))
        #expect(update([layer]))

        #expect(update([]))

        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Unmanaged sources cannot become DSL-owned sources")
    func rejectUnmanagedSource() {
        let external = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        contents.sources["route"] = external

        #expect(!update([line(source())]))

        verify(style).addSource(.any).called(0)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Unmanaged layers prevent removal of a required source")
    func protectUnmanagedLayer() throws {
        let original = try install(source())
        contents.layers = [MLNLineStyleLayer(identifier: "external", source: original)]

        #expect(!update([]))

        verify(style).removeSource(.any).called(0)
        verify(style).removeLayer(.any).called(0)
    }

    @Test("A different style receives fresh sources from the latest declarations")
    func reloadStyle() throws {
        let original = try install(source())
        let nextStyle = MockMLNStyleRepresentable(policy: .relaxedVoid)
        given(nextStyle).layers.willReturn([])
        given(nextStyle).layer(withIdentifier: .any).willReturn(nil)
        given(nextStyle).source(withIdentifier: .any).willReturn(nil)

        #expect(coordinator.updateSources(in: nextStyle, layers: [line(source(latitude: 22))], replacing: []))

        verify(nextStyle).addSource(.matching { $0 !== original }).called(1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Sources from a previous style cannot be reused")
    func rejectRetiredSource() throws {
        let original = try install(source())
        let nextStyle = MockMLNStyleRepresentable(policy: .relaxedVoid)
        given(nextStyle).layers.willReturn([])
        given(nextStyle).layer(withIdentifier: .any).willReturn(nil)
        given(nextStyle).source(withIdentifier: .any).willReturn(nil)
        let layer = LineStyleLayer(identifier: "line", source: original)

        #expect(!coordinator.updateSources(in: nextStyle, layers: [layer], replacing: []))

        verify(nextStyle).addSource(.any).called(0)
    }

    @Test("Custom source factories cannot return sources from a previous style")
    func rejectRetiredCustomSource() throws {
        let original = try install(source())
        let nextStyle = MockMLNStyleRepresentable(policy: .relaxedVoid)
        given(nextStyle).layers.willReturn([])
        given(nextStyle).layer(withIdentifier: .any).willReturn(nil)
        given(nextStyle).source(withIdentifier: .any).willReturn(nil)

        #expect(!coordinator.updateSources(
            in: nextStyle,
            layers: [line(CachedSource(native: original))],
            replacing: []
        ))

        verify(nextStyle).addSource(.any).called(0)
    }

    @Test("Duplicate layer identifiers leave style content intact")
    func rejectDuplicateLayers() throws {
        _ = try install(source())

        #expect(!update([line(source()), line(source())]))

        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
    }

    @Test("Mutations to an existing feature update its source")
    func updateMutableFeature() throws {
        let point = MLNPointFeature(coordinate: .init(latitude: 4, longitude: 5))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let original = try #require(install(declaration) as? MLNShapeSource)
        let shape = original.shape
        point.coordinate = .init(latitude: 9, longitude: 5)
        point.attributes = ["value": 1]

        #expect(update([line(declaration)]))

        let collection = try #require(original.shape as? MLNShapeCollectionFeature)
        let updated = try #require(collection.shapes.first as? MLNPointFeature)
        #expect(original.shape !== shape)
        #expect(updated.coordinate.latitude == 9)
        #expect((updated.attributes["value"] as? NSNumber)?.intValue == 1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Boolean and numeric attributes require different source data")
    func distinguishAttributeTypes() throws {
        let point = MLNPointFeature(coordinate: .init(latitude: 4, longitude: 5))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let original = try #require(install(declaration) as? MLNShapeSource)
        let shape = original.shape
        point.attributes = ["value": 1]

        #expect(update([line(declaration)]))

        #expect(original.shape !== shape)
        let collection = try #require(original.shape as? MLNShapeCollectionFeature)
        let updated = try #require(collection.shapes.first as? MLNPointFeature)
        let value = try #require(updated.attributes["value"] as? NSNumber)
        #expect(CFGetTypeID(value) != CFBooleanGetTypeID())
    }

    private func install(_ source: Source) throws -> MLNSource {
        #expect(update([line(source)]))
        return try #require(contents.sources[source.identifier])
    }

    private func update(_ layers: [StyleLayerDefinition], replacing managedLayers: [MLNStyleLayer] = []) -> Bool {
        coordinator.updateSources(in: style, layers: layers, replacing: managedLayers)
    }

    private func line(_ source: Source, id: String = "line") -> LineStyleLayer {
        LineStyleLayer(identifier: id, source: source)
    }

    private func source(latitude: Double = 1, name: String = "original",
                        options: [MLNShapeSourceOption: Any]? = nil) -> ShapeSource
    {
        ShapeSource(identifier: "route", options: options) {
            let point = MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
            point.attributes = ["name": name]
            point
        }
    }
}

private final class CountingSource: Source {
    let identifier = "route"
    var constructions = 0

    func makeMGLSource() -> MLNSource {
        constructions += 1
        return MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}

@MainActor
private final class StyleContents {
    var sources: [String: MLNSource] = [:]
    var layers: [MLNStyleLayer] = []
}

private struct CachedSource: Source {
    let identifier = "route"
    let native: MLNSource

    func makeMGLSource() -> MLNSource {
        native
    }
}
