import MapLibre
import Testing
@testable import MapLibreSwiftDSL

@MainActor
struct SourceSnapshotTests {
    @Test func unchangedShapeRetainsNativeSource() {
        let previous = shape().snapshot()
        let next = shape().snapshot()
        #expect(next.matches(previous))
        expectRetain(next.change(from: previous, appliedTo: previous.makeSource()))
    }

    @Test func changedShapePlansAnUpdateWithoutApplyingIt() throws {
        let previous = shape().snapshot()
        let native = try #require(previous.makeSource() as? MLNShapeSource)
        let original = native.shape
        let next = shape(latitude: 12).snapshot()
        #expect(!next.matches(previous))
        guard case let .update(apply) = next.change(from: previous, appliedTo: native) else {
            Issue.record("Expected a data update.")
            return
        }
        #expect(native.shape === original)
        apply()
        #expect(native.shape?.coordinate.latitude == 12)
    }

    @Test func constructorChangesRequireReplacement() {
        let previous = shape().snapshot()
        let next = shape(options: [.lineDistanceMetrics: true]).snapshot()
        expectReplace(next.change(from: previous, appliedTo: previous.makeSource()))
    }

    @Test func capturesMutationOfTheSameFeature() {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()
        let native = previous.makeSource()
        point.coordinate.latitude = 9
        point.attributes = ["value": 1]
        let next = declaration.snapshot()
        #expect(!next.matches(previous))
        guard case let .update(apply) = next.change(from: previous, appliedTo: native) else {
            Issue.record("Expected an update after feature mutation.")
            return
        }
        apply()
        #expect((native as? MLNShapeSource)?.shape?.coordinate.latitude == 9)
    }

    @Test func distinguishesBooleanAndNumericAttributes() {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["value": true]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()
        point.attributes = ["value": 1]
        #expect(!declaration.snapshot().matches(previous))
    }

    @Test func nilAndEmptyOptionsMatch() {
        #expect(shape().snapshot().matches(shape(options: [:]).snapshot()))
    }

    @Test func attributeOrderDoesNotChangeComparison() {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["a": 1, "b": 2]
        let declaration = ShapeSource(identifier: "route") { point }
        let previous = declaration.snapshot()
        point.attributes = ["b": 2, "a": 1]
        #expect(declaration.snapshot().matches(previous))
    }

    @Test func differentConcreteSourceTypesRequireReplacement() {
        let previous = shape().snapshot()
        let next = CounterSource(value: 1).snapshot()
        #expect(!next.matches(previous))
        expectReplace(next.change(from: previous, appliedTo: previous.makeSource()))
    }

    @Test func customValueSourcesWithoutSnapshotsRequireReplacement() {
        let previous = UncomparedSource().snapshot()
        let next = UncomparedSource().snapshot()
        #expect(!next.matches(previous))
        expectReplace(next.change(from: previous, appliedTo: previous.makeSource()))
    }

    @Test func URLAndGeometryCanUpdateTheSameSource() throws {
        let url = try #require(URL(string: "https://example.com/route.geojson"))
        let makeData = { ShapeData.geoJSONURL(url) }
        let declaration = ShapeSource(identifier: "route", makeData)
        let previous = declaration.snapshot()
        #expect(declaration.snapshot().matches(previous))
        let native = previous.makeSource()
        let next = shape().snapshot()
        guard case let .update(apply) = next.change(from: previous, appliedTo: native) else {
            Issue.record("Expected a URL source to accept geometry.")
            return
        }
        apply()
        #expect((native as? MLNShapeSource)?.shape != nil)
        guard case let .update(restore) = previous.change(from: next, appliedTo: native) else {
            Issue.record("Expected a geometry source to accept a URL.")
            return
        }
        restore()
        #expect((native as? MLNShapeSource)?.url == url)
    }

    @Test func rejectsWrongNativeTypeAndIdentifier() {
        let previous = shape().snapshot()
        expectReplace(shape().snapshot().change(
            from: previous, appliedTo: MLNVectorTileSource(identifier: "route", tileURLTemplates: [], options: nil)
        ))
        expectReplace(shape().snapshot().change(
            from: previous, appliedTo: MLNShapeSource(identifier: "other", shapes: [], options: nil)
        ))
    }

    @Test func customSourceCanOptIntoSelectiveUpdates() {
        let previous = CounterSource(value: 1).snapshot()
        let native = previous.makeSource()
        let same = CounterSource(value: 1).snapshot()
        #expect(same.matches(previous))
        expectRetain(same.change(from: previous, appliedTo: native))
        let next = CounterSource(value: 5).snapshot()
        guard case let .update(apply) = next.change(from: previous, appliedTo: native) else {
            Issue.record("Expected a custom source data update.")
            return
        }
        apply()
        #expect((native as? MLNShapeSource)?.shape?.coordinate.latitude == 5)
    }

    @Test func customFactoriesRemainLazyAndDefaultToReplacement() {
        let declaration = CountingSource()
        let source: any Source = declaration
        let previous = source.snapshot()
        let next = source.snapshot()
        #expect(next.matches(previous))
        #expect(declaration.constructions == 0)
        let native = previous.makeSource()
        expectReplace(next.change(from: previous, appliedTo: native))
        #expect(declaration.constructions == 1)
    }

    @Test func callerSourcesPreserveIdentityAndOwnership() {
        let native = shape().makeMGLSource()
        let previous = StyleLayerSource.mglSource(native).snapshot()
        let next = StyleLayerSource.mglSource(native).snapshot()
        #expect(next.ownership == .caller)
        #expect(next.makeSource() === native)
        #expect(next.matches(previous))
        expectRetain(next.change(from: previous, appliedTo: native))
        #expect(!StyleLayerSource.mglSource(shape().makeMGLSource()).snapshot().matches(previous))
        let managed = StyleLayerSource.source(shape()).snapshot()
        #expect(managed.ownership == .managed)
        #expect(!managed.matches(previous))
        expectReplace(managed.change(from: previous, appliedTo: native))
        expectReplace(previous.change(from: managed, appliedTo: native))
    }

    @Test func managedFactoriesCreateFreshInstancesForEachStyle() {
        let captured = shape().snapshot()
        #expect(captured.makeSource() !== captured.makeSource())
    }

    @Test func bothFactoriesPreserveFeatureAttributes() throws {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["name": "route"]
        let declaration = ShapeSource(identifier: "route") { point }

        for source in [declaration.makeMGLSource(), declaration.snapshot().makeSource()] {
            let native = try #require(source as? MLNShapeSource)
            let collection = try #require(native.shape as? MLNShapeCollectionFeature)
            let feature = try #require(collection.shapes.first as? MLNPointFeature)
            #expect(feature.attributes["name"] as? String == "route")
            #expect(feature.coordinate.latitude == 1)
        }
    }

    @Test func bothFactoriesPreserveGeometryCollections() throws {
        let point = MLNPointAnnotation()
        point.coordinate = .init(latitude: 3, longitude: 4)
        let declaration = ShapeSource(identifier: "route") { point }

        for source in [declaration.makeMGLSource(), declaration.snapshot().makeSource()] {
            let native = try #require(source as? MLNShapeSource)
            let collection = try #require(native.shape as? MLNShapeCollection)
            #expect(!(collection is MLNShapeCollectionFeature))
            #expect(collection.shapes.count == 1)
            #expect(collection.shapes.first?.coordinate.latitude == 3)
        }
    }

    @Test func bothFactoriesPreserveURLs() throws {
        let url = try #require(URL(string: "https://example.com/route.geojson"))
        let makeData = { ShapeData.geoJSONURL(url) }
        let declaration = ShapeSource(identifier: "route", makeData)

        for source in [declaration.makeMGLSource(), declaration.snapshot().makeSource()] {
            let native = try #require(source as? MLNShapeSource)
            #expect(native.url == url)
            #expect(native.shape == nil)
        }
    }

    @Test func layersExposeSourcesThroughTheBaseProtocol() {
        let layers: [any StyleLayerDefinition] = [
            LineStyleLayer(identifier: "line", source: shape()),
            CircleStyleLayer(identifier: "circle", source: shape()),
            FillStyleLayer(identifier: "fill", source: shape()),
            SymbolStyleLayer(identifier: "symbol", source: shape()),
            LineStyleLayer(identifier: "native", source: shape().makeMGLSource()),
            BackgroundLayer(identifier: "background"),
        ]
        #expect(layers.map { $0.sourceReference?.identifier } == ["route", "route", "route", "route", "route", nil])
    }

    private func shape(latitude: Double = 1, options: [MLNShapeSourceOption: Any]? = nil) -> ShapeSource {
        ShapeSource(identifier: "route", options: options) {
            MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
        }
    }

    private func expectRetain(_ change: SourceSnapshot.Change, sourceLocation: SourceLocation = #_sourceLocation) {
        guard case .retain = change else {
            Issue.record("Expected source retention.", sourceLocation: sourceLocation)
            return
        }
    }

    private func expectReplace(_ change: SourceSnapshot.Change, sourceLocation: SourceLocation = #_sourceLocation) {
        guard case .replace = change else {
            Issue.record("Expected source replacement.", sourceLocation: sourceLocation)
            return
        }
    }
}

private struct UncomparedSource: Source {
    let identifier = "route"

    func makeMGLSource() -> MLNSource {
        MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}

private struct CounterSource: Source {
    let identifier = "route"
    let value: Int

    func makeMGLSource() -> MLNSource {
        makeNative()
    }

    private func makeNative() -> MLNShapeSource {
        MLNShapeSource(
            identifier: identifier,
            shape: MLNPointFeature(coordinate: .init(latitude: Double(value), longitude: 0)),
            options: nil
        )
    }

    @MainActor func snapshot() -> SourceSnapshot {
        SourceSnapshot(
            source: self,
            configuration: "counter",
            data: value,
            makeSource: makeNative,
            updateSource: { (native: MLNShapeSource) in
                native.shape = MLNPointFeature(coordinate: .init(latitude: Double(value), longitude: 0))
            }
        )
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
