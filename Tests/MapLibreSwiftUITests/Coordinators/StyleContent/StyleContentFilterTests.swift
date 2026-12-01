import MapLibre
import MapLibreSwiftDSL
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct StyleContentFilterTests {
    let style = MockMLNStyleRepresentable(policy: .relaxedVoid)
    let sources = MockSourcesManaging()
    let layers = MockLayersManaging()
    let filter = StyleContentFilter()
    private let contents = FilterContents()

    init() {
        given(style).source(withIdentifier: .any).willProduce { [contents] in contents.sources[$0] }
        given(style).layer(withIdentifier: .any).willProduce { [contents] id in
            contents.layers.first { $0.identifier == id }
        }
        given(style).layers.willProduce { [contents] in contents.layers }
        given(sources).managedSources.willProduce { [contents] in contents.managedSources }
        given(sources).isRetired(.any).willProduce { [contents] native in
            contents.retired.contains { $0 === native }
        }
        given(layers).managedLayers.willProduce { [contents] in contents.managedLayers }
    }

    @Test("Ownership filtering excludes native instances replaced by external code")
    func filterOwnership() throws {
        let kept = native("kept")
        let replaced = native("replaced")
        let replacement = native("replaced")
        let ownedLayer = MLNLineStyleLayer(identifier: "owned", source: kept)
        let replacedLayer = MLNLineStyleLayer(identifier: "replaced-layer", source: kept)
        let replacementLayer = MLNLineStyleLayer(identifier: "replaced-layer", source: kept)
        contents.sources = ["kept": kept, "replaced": replacement]
        contents.layers = [ownedLayer, replacementLayer]
        contents.managedSources = [
            "kept": ManagedSource(native: kept, declaration: nil),
            "replaced": ManagedSource(native: replaced, declaration: nil),
        ]
        contents.managedLayers = [ownedLayer, replacedLayer]

        let current = try #require(filter.snapshot(declarations: [:], sources: sources, layers: layers, in: style))

        #expect(Set(current.managedSources.keys) == ["kept"])
        #expect(current.sources["replaced"] === replacement)
        #expect(current.managedLayers.count == 1)
        #expect(current.managedLayers.first === ownedLayer)
        verify(style).layers.called(0)
        verify(style).removeLayer(.any).called(0)
        verify(style).removeSource(.any).called(0)
        verify(style).addLayer(.any).called(0)
        verify(style).addSource(.any).called(0)
    }

    @Test("Managed declarations cannot claim an unmanaged source identifier")
    func rejectSourceCollision() {
        contents.sources["route"] = native("route")

        let current = filter.snapshot(
            declarations: ["route": .source(ShapeSource(identifier: "route") {})],
            sources: sources, layers: layers, in: style
        )

        #expect(current == nil)
    }

    @Test("Plans without source removals do not scan style layers")
    func skipDependencyScan() {
        let current = StyleContentSnapshot()
        let changes = SourceChanges(declarations: [:], current: current)

        #expect(filter.validate(changes, layers: [line()], current: current, in: style))

        verify(style).layers.called(0)
        verify(style).layer(withIdentifier: .value("line")).called(1)
    }

    @Test("Only layers that depend on a removed source block the plan", arguments: [true, false])
    func protectSourceDependencies(isDependent: Bool) {
        let removed = native("route")
        let current = StyleContentSnapshot(
            sources: ["route": removed], managedSources: ["route": ManagedSource(native: removed, declaration: nil)]
        )
        let changes = SourceChanges(declarations: [:], current: current)
        contents.layers = [MLNLineStyleLayer(identifier: "external", source: isDependent ? removed : native("other"))]

        #expect(filter.validate(changes, layers: [], current: current, in: style) == !isDependent)

        verify(style).layers.called(1)
    }

    @Test("New layers cannot use unmanaged layer identifiers")
    func rejectLayerCollision() {
        contents.layers = [MLNLineStyleLayer(identifier: "line", source: native("route"))]
        let current = StyleContentSnapshot()
        let changes = SourceChanges(declarations: [:], current: current)

        #expect(!filter.validate(changes, layers: [line()], current: current, in: style))

        verify(style).layers.called(0)
    }

    @Test("Owned layers can reuse their identifiers")
    func retainManagedIdentifiers() {
        let ownedLayer = MLNLineStyleLayer(identifier: "line", source: native("route"))
        contents.layers = [ownedLayer]
        let current = StyleContentSnapshot(managedLayers: [ownedLayer])
        let changes = SourceChanges(declarations: [:], current: current)

        #expect(filter.validate(changes, layers: [line()], current: current, in: style))

        verify(style).layers.called(0)
        verify(style).layer(withIdentifier: .any).called(0)
    }

    @Test("Retired sources cannot enter a replacement style through declarations or factories")
    func rejectRetiredSources() {
        let retired = native("route")
        contents.retired = [retired]

        #expect(filter.snapshot(
            declarations: ["route": .mglSource(retired)], sources: sources, layers: layers, in: style
        ) == nil)
        #expect(!filter.validateNewSources(["route": retired], sources: sources))
    }

    private func native(_ id: String) -> MLNShapeSource {
        MLNShapeSource(identifier: id, shapes: [], options: nil)
    }

    private func line() -> LineStyleLayer {
        LineStyleLayer(identifier: "line", source: ShapeSource(identifier: "route") {})
    }
}

@MainActor
private final class FilterContents {
    var sources: [String: MLNSource] = [:]
    var layers: [MLNStyleLayer] = []
    var managedSources: [String: ManagedSource] = [:]
    var managedLayers: [MLNStyleLayer] = []
    var retired: [MLNSource] = []
}
