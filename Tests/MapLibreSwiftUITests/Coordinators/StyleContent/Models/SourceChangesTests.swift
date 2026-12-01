import MapLibre
import MapLibreSwiftDSL
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct SourceChangesTests {
    @Test("Unchanged declarations retain their native source without planning a data update")
    func retainUnchangedSource() {
        let declaration = shape(id: "route")
        let before = current(declaration)

        let changes = SourceChanges(declarations: ["route": .source(declaration)], current: before)

        #expect(changes.retained["route"]?.native === before.sources["route"])
        #expect(changes.updates.isEmpty)
        #expect(changes.removals.isEmpty)
        #expect(changes.additions.isEmpty)
    }

    @Test("Changed geometry plans a data update on the retained native source")
    func updateRetainedSource() {
        let before = current(shape(id: "route"))
        let replacement = shape(id: "route", latitude: 12)

        let changes = SourceChanges(declarations: ["route": .source(replacement)], current: before)

        #expect(changes.retained["route"]?.native === before.sources["route"])
        #expect(Set(changes.updates.keys) == ["route"])
        #expect(changes.updates["route"]?.matches(replacement) == true)
        #expect(changes.retained["route"]?.declaration?.matches(replacement) == true)
        #expect(changes.removals.isEmpty)
        #expect(changes.additions.isEmpty)
    }

    @Test("Constructor option changes plan source replacement instead of a data update")
    func replaceSourceOptions() {
        let before = current(shape(id: "route"))
        let replacement = shape(id: "route", options: [.lineDistanceMetrics: true])

        let changes = SourceChanges(declarations: ["route": .source(replacement)], current: before)

        #expect(changes.removals["route"] === before.sources["route"])
        #expect(Set(changes.additions.keys) == ["route"])
        #expect(changes.retained.isEmpty)
        #expect(changes.updates.isEmpty)
    }

    @Test("Additions capture comparison data before reused feature objects mutate")
    func captureAddedDeclaration() throws {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        let declaration = ShapeSource(identifier: "route") { point }
        let changes = SourceChanges(declarations: ["route": .source(declaration)], current: StyleContentSnapshot())
        let addition = try #require(changes.additions["route"])
        guard case let .source(source) = addition else {
            Issue.record("Expected a managed source declaration.")
            return
        }
        let captured = try #require(source as? ShapeSource)

        point.coordinate = .init(latitude: 12, longitude: 2)

        #expect(!captured.hasSameData(as: declaration))
        #expect(changes.removals.isEmpty)
        #expect(changes.updates.isEmpty)
        #expect(changes.retained.isEmpty)
    }

    @Test("Removed declarations schedule only DSL-owned sources for removal")
    func removeObsoleteSource() {
        var before = current(shape(id: "route"))
        before.sources["external"] = MLNShapeSource(identifier: "external", shapes: [], options: nil)

        let changes = SourceChanges(declarations: [:], current: before)

        #expect(Set(changes.removals.keys) == ["route"])
        #expect(changes.removals["route"] === before.sources["route"])
        #expect(changes.additions.isEmpty)
        #expect(changes.retained.isEmpty)
        #expect(changes.updates.isEmpty)
    }

    @Test("Diffing custom sources plans replacement without calling their factory")
    func customSourceReplacement() {
        let source = FactorySource()
        let native = source.makeMGLSource()
        let before = StyleContentSnapshot(
            sources: ["route": native], managedSources: ["route": ManagedSource(native: native, declaration: nil)]
        )

        let changes = SourceChanges(declarations: ["route": .source(source)], current: before)

        #expect(source.constructions == 1)
        #expect(changes.removals["route"] === native)
        #expect(Set(changes.additions.keys) == ["route"])
        #expect(changes.retained.isEmpty)
    }

    @Test("Native references transfer managed sources to caller ownership without replacement")
    func transferOwnership() throws {
        let before = current(shape(id: "route"))
        let native = try #require(before.sources["route"])

        let changes = SourceChanges(declarations: ["route": .mglSource(native)], current: before)

        #expect(changes.removals.isEmpty)
        #expect(changes.additions.isEmpty)
        #expect(changes.retained.isEmpty)
        #expect(changes.callerSources.count == 1)
        #expect(changes.callerSources.first === native)
    }

    @Test("Existing caller sources remain outside DSL ownership")
    func preserveCallerSource() {
        let native = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        let before = StyleContentSnapshot(sources: ["route": native])

        let changes = SourceChanges(declarations: ["route": .mglSource(native)], current: before)

        #expect(changes.additions.isEmpty)
        #expect(changes.removals.isEmpty)
        #expect(changes.retained.isEmpty)
        #expect(changes.callerSources.count == 1)
        #expect(changes.callerSources.first === native)
    }

    @Test("Missing caller sources are scheduled for addition without DSL ownership")
    func addCallerSource() {
        let native = MLNShapeSource(identifier: "route", shapes: [], options: nil)

        let changes = SourceChanges(declarations: ["route": .mglSource(native)], current: StyleContentSnapshot())

        #expect(Set(changes.additions.keys) == ["route"])
        #expect(changes.removals.isEmpty)
        #expect(changes.retained.isEmpty)
        #expect(changes.callerSources.count == 1)
        #expect(changes.callerSources.first === native)
    }

    private func current(_ declaration: ShapeSource) -> StyleContentSnapshot {
        let native = declaration.makeMGLSource()
        return StyleContentSnapshot(
            sources: [declaration.identifier: native],
            managedSources: [declaration.identifier: ManagedSource(
                native: native, declaration: declaration.capturedForComparison()
            )]
        )
    }

    private func shape(id: String, latitude: Double = 1, options: [MLNShapeSourceOption: Any]? = nil) -> ShapeSource {
        ShapeSource(identifier: id, options: options) {
            MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
        }
    }
}

private final class FactorySource: Source {
    let identifier = "route"
    var constructions = 0

    func makeMGLSource() -> MLNSource {
        constructions += 1
        return MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}
