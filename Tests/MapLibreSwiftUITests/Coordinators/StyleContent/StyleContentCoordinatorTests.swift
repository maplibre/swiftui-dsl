import MapLibre
import MapLibreSwiftDSL
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct StyleContentCoordinatorTests {
    let style = MockMLNStyleRepresentable(policy: .relaxedVoid)
    let coordinator = StyleContentCoordinator()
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
        given(style).makeLayer(from: .any).willProduce { [contents] definition in
            if let bound = definition as? SourceBoundStyleLayerDefinition,
               let source = contents.sources[bound.source.identifier]
            {
                return MLNLineStyleLayer(identifier: definition.identifier, source: source)
            }
            Issue.record("The layer requires an installed source.")
            return MLNBackgroundStyleLayer(identifier: definition.identifier)
        }
        given(style).addLayer(.any).willProduce { [contents] in contents.layers.append($0) }
        coordinator.styleDidLoad(style, layers: [])
    }

    @Test("Identical declarations do not construct or remove another source")
    func retainSource() throws {
        let declaration = source()
        let original = try #require(install(declaration) as? MLNShapeSource)
        let shape = original.shape

        update([line(declaration)])

        #expect(original.shape === shape)

        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
        #expect(style.source(withIdentifier: "route") === original)
    }

    @Test("Changed data updates geometry and attributes on the retained source")
    func updateFeatureData() throws {
        let original = try #require(install(source()) as? MLNShapeSource)

        update([line(source(latitude: 12, name: "replacement"))])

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

        update([line(declaration, id: "first"), line(declaration, id: "second")])

        #expect(declaration.constructions == 1)
        verify(style).addSource(.any).called(1)
    }

    @Test("Removing one declaration preserves a source used by another layer")
    func preserveSharedSource() throws {
        let declaration = source()
        _ = try install(declaration)
        update([line(declaration, id: "first"), line(declaration, id: "second")])

        update([line(declaration, id: "second")])

        #expect(contents.layers.map(\.identifier) == ["second"])
        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
    }

    @Test("Obsolete sources are removed after their managed layers")
    func removeObsoleteSource() throws {
        _ = try install(source())
        var operations: [String] = []
        when(style).removeLayer(.any).perform { operations.append("layer") }
        when(style).removeSource(.any).perform { operations.append("source") }

        update([])

        #expect(operations == ["layer", "source"])
    }

    @Test(
        "Constructor option changes replace the source",
        arguments: [MLNShapeSourceOption.clustered, .lineDistanceMetrics]
    )
    func replaceOptions(option: MLNShapeSourceOption) throws {
        let original = try install(source())

        update([line(source(options: [option: true]))])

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

            update([line(declaration)])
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

        update([line(shapes)])

        #expect(original.shape is MLNShapeCollection)
        #expect(!(original.shape is MLNShapeCollectionFeature))
        verify(style).removeSource(.any).called(0)
    }

    @Test("Conflicting source declarations leave the previous content intact")
    func rejectConflictingSources() throws {
        _ = try install(source())

        update([line(source(latitude: 1), id: "first"), line(source(latitude: 2), id: "second")])

        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
        verify(style).removeLayer(.any).called(0)
    }

    @Test("Unknown custom source compatibility requires replacement")
    func replaceCustomSource() throws {
        let declaration = CountingSource()
        let original = try install(declaration)

        update([line(declaration)])

        #expect(declaration.constructions == 2)
        verify(style).removeSource(.matching { $0 === original }).called(1)
        verify(style).addSource(.any).called(2)
    }

    @Test("Native source references transfer ownership to the caller")
    func preserveCallerSource() throws {
        let original = try install(source())
        let layer = LineStyleLayer(identifier: "line", source: original)
        update([layer])

        update([])

        #expect(contents.layers.isEmpty)
        #expect(contents.sources["route"] === original)
        verify(style).removeLayer(.any).called(2)
        verify(style).removeSource(.any).called(0)
    }

    @Test("A new caller source is added once and remains unmanaged")
    func addCallerSource() {
        let native = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        let layer = LineStyleLayer(identifier: "line", source: native)
        update([layer])
        update([layer])

        update([])

        #expect(contents.layers.isEmpty)
        #expect(contents.sources["route"] === native)
        verify(style).removeLayer(.any).called(2)
        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Unmanaged sources cannot become DSL-owned sources")
    func rejectUnmanagedSource() {
        let external = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        contents.sources["route"] = external

        update([line(source())])

        verify(style).addSource(.any).called(0)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Unmanaged layers prevent removal of a required source")
    func protectUnmanagedLayer() throws {
        let original = try install(source())
        contents.layers = [MLNLineStyleLayer(identifier: "external", source: original)]

        update([])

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

        given(nextStyle).makeLayer(from: .any).willProduce { MLNBackgroundStyleLayer(identifier: $0.identifier) }

        coordinator.styleDidLoad(nextStyle, layers: [line(source(latitude: 22))])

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

        coordinator.styleDidLoad(nextStyle, layers: [layer])

        verify(nextStyle).addSource(.any).called(0)
    }

    @Test("Custom source factories cannot return sources from a previous style")
    func rejectRetiredCustomSource() throws {
        let original = try install(source())
        let nextStyle = MockMLNStyleRepresentable(policy: .relaxedVoid)
        given(nextStyle).layers.willReturn([])
        given(nextStyle).layer(withIdentifier: .any).willReturn(nil)
        given(nextStyle).source(withIdentifier: .any).willReturn(nil)

        coordinator.styleDidLoad(nextStyle, layers: [line(CachedSource(native: original))])

        verify(nextStyle).addSource(.any).called(0)
    }

    @Test("Duplicate layer identifiers leave style content intact")
    func rejectDuplicateLayers() throws {
        _ = try install(source())

        update([line(source()), line(source())])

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

        update([line(declaration)])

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

        update([line(declaration)])

        #expect(original.shape !== shape)
        let collection = try #require(original.shape as? MLNShapeCollectionFeature)
        let updated = try #require(collection.shapes.first as? MLNPointFeature)
        let value = try #require(updated.attributes["value"] as? NSNumber)
        #expect(CFGetTypeID(value) != CFBooleanGetTypeID())
    }

    @Test("A refresh retains, updates, adds, and removes only the required sources")
    func reconcileMixedChanges() throws {
        update([
            line(source(id: "unchanged"), id: "unchanged-line"),
            line(source(id: "changed"), id: "changed-line"),
            line(source(id: "obsolete"), id: "obsolete-line"),
        ])
        let unchanged = try #require(contents.sources["unchanged"] as? MLNShapeSource)
        let unchangedShape = unchanged.shape
        let changed = try #require(contents.sources["changed"] as? MLNShapeSource)
        let changedShape = changed.shape
        let obsolete = try #require(contents.sources["obsolete"])
        style.reset([.verify])

        update([
            line(source(id: "unchanged"), id: "unchanged-line"),
            line(source(latitude: 12, id: "changed"), id: "changed-line"),
            line(source(id: "added"), id: "added-line"),
        ])

        #expect(contents.sources["unchanged"] === unchanged)
        #expect(unchanged.shape === unchangedShape)
        #expect(contents.sources["changed"] === changed)
        #expect(changed.shape !== changedShape)
        #expect(changed.shape?.coordinate.latitude == 12)
        #expect(contents.sources["obsolete"] == nil)
        #expect(contents.sources["added"] != nil)
        verify(style).removeSource(.matching { $0 === obsolete }).called(1)
        verify(style).removeSource(.any).called(1)
        verify(style).addSource(.matching { $0.identifier == "added" }).called(1)
        verify(style).addSource(.any).called(1)
    }

    @Test("A layer conflict prevents source data updates and managed layer removal")
    func rejectLayerConflictBeforeUpdatingSources() throws {
        let original = try #require(install(source()) as? MLNShapeSource)
        let shape = original.shape
        let managed = try #require(contents.layers.first)
        let external = MLNLineStyleLayer(identifier: "external", source: original)
        contents.layers = [managed, external]

        update([
            line(source(latitude: 12)),
            line(source(latitude: 12), id: "external"),
        ])

        #expect(original.shape === shape)
        #expect(contents.layers.count == 2)
        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
    }

    @Test("Updates before the style load callback leave content unchanged")
    func waitForInitialStyleLoad() {
        let pending = StyleContentCoordinator()

        pending.updateLayers([line(source())], in: style)

        verify(style).addSource(.any).called(0)
        verify(style).addLayer(.any).called(0)
    }

    @Test("Updates for an unloaded replacement style preserve the current content")
    func waitForReplacementStyleLoad() throws {
        let original = try install(source())
        let layer = try #require(contents.layers.first)
        let nextStyle = MockMLNStyleRepresentable(policy: .relaxedVoid)

        coordinator.updateLayers([line(source(latitude: 12))], in: nextStyle)

        #expect(contents.sources["route"] === original)
        #expect(contents.layers.first === layer)
        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(nextStyle).addSource(.any).called(0)
        verify(nextStyle).addLayer(.any).called(0)
    }

    @Test("Repeated load callbacks for the same style retain source ownership")
    func repeatStyleLoad() throws {
        let original = try install(source())

        coordinator.styleDidLoad(style, layers: [line(source(latitude: 12))])

        #expect(contents.sources["route"] === original)
        #expect(contents.layers.count == 1)
        verify(style).addSource(.any).called(1)
        verify(style).removeSource(.any).called(0)
    }

    @Test("Source replacement removes dependent layers before sources and adds sources before layers")
    func replaceSourcesBeforeAddingLayers() throws {
        _ = try install(source())
        var operations: [String] = []
        when(style).removeLayer(.any).perform { operations.append("remove layer") }
        when(style).removeSource(.any).perform { operations.append("remove source") }
        when(style).addSource(.any).perform { operations.append("add source") }
        when(style).addLayer(.any).perform { operations.append("add layer") }

        update([line(source(options: [.lineDistanceMetrics: true]))])

        #expect(operations == ["remove layer", "remove source", "add source", "add layer"])
        #expect(contents.layers.count == 1)
    }

    @Test("External source replacements survive removal of the managed declarations")
    func preserveExternalSourceReplacement() throws {
        _ = try install(source())
        let replacement = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        contents.sources["route"] = replacement

        update([])

        #expect(contents.sources["route"] === replacement)
        #expect(contents.layers.isEmpty)
        verify(style).removeSource(.any).called(0)
    }

    @Test("External layer replacements reject conflicting updates without changing content")
    func preserveExternalLayerReplacement() throws {
        let original = try install(source())
        let replacement = MLNLineStyleLayer(identifier: "line", source: original)
        contents.layers = [replacement]

        update([line(source(latitude: 12))])

        #expect(contents.layers.first === replacement)
        #expect(contents.sources["route"] === original)
        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(style).addLayer(.any).called(1)
    }

    @Test("An invalid factory identifier rejects the complete plan without removing current content")
    func rejectInvalidFactoryIdentifier() throws {
        let original = try install(source())
        let layer = try #require(contents.layers.first)
        let invalid = MLNShapeSource(identifier: "wrong", shapes: [], options: nil)

        update([line(CachedSource(native: invalid))])

        #expect(contents.sources["route"] === original)
        #expect(contents.sources["wrong"] == nil)
        #expect(contents.layers.first === layer)
        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(style).addSource(.any).called(1)
        verify(style).addLayer(.any).called(1)
    }

    private func install(_ source: Source) throws -> MLNSource {
        update([line(source)])
        return try #require(contents.sources[source.identifier])
    }

    private func update(_ layers: [StyleLayerDefinition]) {
        coordinator.updateLayers(layers, in: style)
    }

    private func line(_ source: Source, id: String = "line") -> LineStyleLayer {
        LineStyleLayer(identifier: id, source: source)
    }

    private func source(latitude: Double = 1, name: String = "original",
                        options: [MLNShapeSourceOption: Any]? = nil, id: String = "route") -> ShapeSource
    {
        ShapeSource(identifier: id, options: options) {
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
