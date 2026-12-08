import MapLibre
import Testing
@testable import MapLibreSwiftDSL

@MainActor
struct SourceSnapshotTests {
    @Test("Equal shape declarations retain the native source")
    func retainShape() {
        // Prepare the source declarations.
        let previous = ShapeSource.arrange().snapshot()
        let next = ShapeSource.arrange().snapshot()

        // Verify the comparison and change decision.
        #expect(next.matches(previous))
        #expect(next.change(from: previous, appliedTo: previous.makeSource()).shouldRetain)
    }

    @Test("Changed shape data produces an update without applying it during planning")
    func planUpdate() throws {
        // Prepare the source declarations.
        let previous = ShapeSource.arrange().snapshot()
        let native = try #require(previous.makeSource() as? MLNShapeSource)
        let original = native.shape
        let next = ShapeSource.arrange(latitude: 12).snapshot()

        // Verify the comparison and change decision.
        #expect(!next.matches(previous))

        // Plan the source data update.
        let change = next.change(from: previous, appliedTo: native)

        // Verify the comparison and change decision.
        #expect(change.needsUpdate)
        guard case let .update(apply) = change else { return }
        #expect(native.shape === original)

        // Apply the planned source update.
        apply()

        // Verify the native source data.
        #expect(native.shape?.coordinate.latitude == 12)
    }

    @Test("Changed constructor options require source replacement")
    func replaceOptions() {
        // Prepare the source declarations.
        let previous = ShapeSource.arrange().snapshot()
        let next = ShapeSource.arrange(options: [.lineDistanceMetrics: true]).snapshot()

        // Verify the comparison and change decision.
        #expect(next.change(from: previous, appliedTo: previous.makeSource()).needsReplace)
    }

    @Test("Capturing a reused feature detects its later geometry and attribute mutations")
    func captureMutation() {
        // Prepare the source declarations.
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()
        let native = previous.makeSource()

        // Mutate the existing feature.
        point.coordinate.latitude = 9
        point.attributes = ["value": 1]

        // Capture the changed source declaration.
        let next = declaration.snapshot()

        // Verify the comparison and change decision.
        #expect(!next.matches(previous))

        // Plan the source data update.
        let change = next.change(from: previous, appliedTo: native)

        // Verify the comparison and change decision.
        #expect(change.needsUpdate)
        guard case let .update(apply) = change else { return }

        // Apply the planned source update.
        apply()

        // Verify the native source data.
        #expect((native as? MLNShapeSource)?.shape?.coordinate.latitude == 9)
    }

    @Test("Boolean and numeric feature attributes compare differently")
    func attributeTypes() {
        // Prepare the source declarations.
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()

        // Mutate the existing feature.
        point.attributes = ["value": 1]

        // Verify the comparison and change decision.
        #expect(!declaration.snapshot().matches(previous))
    }

    @Test("Nil and empty constructor options compare equally")
    func emptyOptions() {
        // Verify the comparison and change decision.
        #expect(ShapeSource.arrange().snapshot().matches(ShapeSource.arrange(options: [:]).snapshot()))
    }

    @Test("Feature attribute order does not affect comparison")
    func attributeOrder() {
        // Prepare the source declarations.
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["a": 1, "b": 2]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()

        // Mutate the existing feature.
        point.attributes = ["b": 2, "a": 1]

        // Verify the comparison and change decision.
        #expect(declaration.snapshot().matches(previous))
    }

    @Test("Different concrete source types require replacement")
    func replaceType() {
        // Prepare the source declarations.
        let previous = ShapeSource.arrange().snapshot()
        let next = CounterSource(value: 1).snapshot()

        // Verify the comparison and change decision.
        #expect(!next.matches(previous))
        #expect(next.change(from: previous, appliedTo: previous.makeSource()).needsReplace)
    }

    @Test("Custom value sources without comparison support require replacement")
    func replaceCustomValue() {
        // Prepare the source declarations.
        let previous = UncomparedSource().snapshot()
        let next = UncomparedSource().snapshot()

        // Verify the comparison and change decision.
        #expect(!next.matches(previous))
        #expect(next.change(from: previous, appliedTo: previous.makeSource()).needsReplace)
    }

    @Test("URL and geometry declarations can update the same native source")
    func switchData() throws {
        // Prepare the source declarations.
        let url = try #require(URL(string: "https://example.com/route.geojson"))
        let makeData = { ShapeData.geoJSONURL(url) }
        let declaration = ShapeSource(identifier: "route", makeData)
        let previous = declaration.snapshot()

        // Verify the comparison and change decision.
        #expect(declaration.snapshot().matches(previous))

        // Prepare the source declarations.
        let native = previous.makeSource()
        let next = ShapeSource.arrange().snapshot()

        // Plan the source data update.
        let change = next.change(from: previous, appliedTo: native)

        // Verify the comparison and change decision.
        #expect(change.needsUpdate)
        guard case let .update(apply) = change else { return }

        // Apply the planned source update.
        apply()

        // Verify the native source data.
        #expect((native as? MLNShapeSource)?.shape != nil)

        // Plan the source data update.
        let restoration = previous.change(from: next, appliedTo: native)

        // Verify the comparison and change decision.
        #expect(restoration.needsUpdate)
        guard case let .update(restore) = restoration else { return }

        // Apply the planned source update.
        restore()

        // Verify the native source data.
        #expect((native as? MLNShapeSource)?.url == url)
    }

    @Test(
        "A mismatched native source type or identifier requires replacement",
        arguments: [("route", false), ("other", true)]
    )
    func rejectNative(identifier: String, isShapeSource: Bool) {
        // Prepare the source declarations.
        let previous = ShapeSource.arrange().snapshot()
        let native: MLNSource = isShapeSource
            ? MLNShapeSource(identifier: identifier, shapes: [], options: nil)
            : MLNVectorTileSource(identifier: identifier, tileURLTemplates: [], options: nil)

        // Verify the comparison and change decision.
        #expect(ShapeSource.arrange().snapshot().change(from: previous, appliedTo: native).needsReplace)
    }

    @Test("Custom source snapshots can retain matching data and update changed data")
    func updateCustom() {
        // Prepare the source declarations.
        let previous = CounterSource(value: 1).snapshot()
        let native = previous.makeSource()
        let same = CounterSource(value: 1).snapshot()

        // Verify the comparison and change decision.
        #expect(same.matches(previous))
        #expect(same.change(from: previous, appliedTo: native).shouldRetain)

        // Prepare the source declarations.
        let next = CounterSource(value: 5).snapshot()

        // Plan the source data update.
        let change = next.change(from: previous, appliedTo: native)

        // Verify the comparison and change decision.
        #expect(change.needsUpdate)
        guard case let .update(apply) = change else { return }

        // Apply the planned source update.
        apply()

        // Verify the native source data.
        #expect((native as? MLNShapeSource)?.shape?.coordinate.latitude == 5)
    }

    @Test("Custom source factories remain lazy and default to replacement")
    func deferFactory() {
        // Prepare the source declarations.
        let declaration = CountingSource()
        let source: any Source = declaration
        let previous = source.snapshot()
        let next = source.snapshot()

        // Verify the comparison and change decision.
        #expect(next.matches(previous))
        #expect(declaration.constructions == 0)

        // Prepare the source declarations.
        let native = previous.makeSource()

        // Verify the comparison and change decision.
        #expect(next.change(from: previous, appliedTo: native).needsReplace)
        #expect(declaration.constructions == 1)
    }

    @Test("Caller-owned sources preserve native identity and remain distinct from managed sources")
    func callerOwnership() {
        // Prepare the source declarations.
        let native = ShapeSource.arrange().makeMGLSource()
        let previous = StyleLayerSource.mglSource(native).snapshot()
        let next = StyleLayerSource.mglSource(native).snapshot()

        // Verify the comparison and change decision.
        #expect(next.ownership == .caller)
        #expect(next.makeSource() === native)
        #expect(next.matches(previous))
        #expect(next.change(from: previous, appliedTo: native).shouldRetain)
        #expect(!StyleLayerSource.mglSource(ShapeSource.arrange().makeMGLSource()).snapshot().matches(previous))

        // Prepare the source declarations.
        let managed = StyleLayerSource.source(ShapeSource.arrange()).snapshot()

        // Verify the comparison and change decision.
        #expect(managed.ownership == .managed)
        #expect(!managed.matches(previous))
        #expect(managed.change(from: previous, appliedTo: native).needsReplace)
        #expect(previous.change(from: managed, appliedTo: native).needsReplace)
    }

    @Test("Managed factories create a fresh native source for each style")
    func freshInstances() {
        // Prepare the source declarations.
        let captured = ShapeSource.arrange().snapshot()

        // Verify the comparison and change decision.
        #expect(captured.makeSource() !== captured.makeSource())
    }

    @Test(
        "Declaration and snapshot factories preserve feature attributes and coordinates",
        arguments: SourceFactory.allCases
    )
    func featureAttributes(factory: SourceFactory) throws {
        // Prepare the source declarations.
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["name": "route"]
        let declaration = ShapeSource(identifier: "route") { point }

        // Create the native source with the selected factory.
        let native = try #require(factory.makeSource(from: declaration) as? MLNShapeSource)

        // Verify the native source data.
        let collection = try #require(native.shape as? MLNShapeCollectionFeature)
        let feature = try #require(collection.shapes.first as? MLNPointFeature)
        #expect(feature.attributes["name"] as? String == "route")
        #expect(feature.coordinate.latitude == 1)
    }

    @Test(
        "Declaration and snapshot factories preserve geometry collections without feature semantics",
        arguments: SourceFactory.allCases
    )
    func geometryCollections(factory: SourceFactory) throws {
        // Prepare the source declarations.
        let point = MLNPointAnnotation()
        point.coordinate = .init(latitude: 3, longitude: 4)
        let declaration = ShapeSource(identifier: "route") { point }

        // Create the native source with the selected factory.
        let native = try #require(factory.makeSource(from: declaration) as? MLNShapeSource)

        // Verify the native source data.
        let collection = try #require(native.shape as? MLNShapeCollection)
        #expect(!(collection is MLNShapeCollectionFeature))
        #expect(collection.shapes.count == 1)
        #expect(collection.shapes.first?.coordinate.latitude == 3)
    }

    @Test("Declaration and snapshot factories preserve source URLs", arguments: SourceFactory.allCases)
    func sourceURL(factory: SourceFactory) throws {
        // Prepare the source declarations.
        let url = try #require(URL(string: "https://example.com/route.geojson"))
        let makeData = { ShapeData.geoJSONURL(url) }
        let declaration = ShapeSource(identifier: "route", makeData)

        // Create the native source with the selected factory.
        let native = try #require(factory.makeSource(from: declaration) as? MLNShapeSource)

        // Verify the native source data.
        #expect(native.url == url)
        #expect(native.shape == nil)
    }

    @Test(
        "The base layer protocol exposes managed and native sources and excludes source-free layers"
    )
    func layerSources() {
        // Prepare the source declarations.
        let layers: [any StyleLayerDefinition] = [
            LineStyleLayer(identifier: "line", source: ShapeSource.arrange()),
            CircleStyleLayer(identifier: "circle", source: ShapeSource.arrange()),
            FillStyleLayer(identifier: "fill", source: ShapeSource.arrange()),
            SymbolStyleLayer(identifier: "symbol", source: ShapeSource.arrange()),
            LineStyleLayer(identifier: "native", source: ShapeSource.arrange().makeMGLSource()),
            BackgroundLayer(identifier: "background"),
        ]

        // Verify the comparison and change decision.
        #expect(layers.map { $0.sourceReference?.identifier } == ["route", "route", "route", "route", "route", nil])
    }
}
