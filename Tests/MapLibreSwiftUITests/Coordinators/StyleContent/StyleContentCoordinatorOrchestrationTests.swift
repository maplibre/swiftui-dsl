import MapLibre
import MapLibreSwiftDSL
import Mockable
import Testing
@testable import MapLibreSwiftUI

@MainActor
struct StyleContentCoordinatorOrchestrationTests {
    let style = MockMLNStyleRepresentable(policy: .relaxedVoid)
    let sources = MockSourcesManaging(policy: .relaxedVoid)
    let layers = MockLayersManaging(policy: .relaxedVoid)
    let filter = MockStyleContentFiltering()
    let coordinator: StyleContentCoordinator

    init() {
        coordinator = StyleContentCoordinator(sources: sources, layers: layers, filter: filter)
        configureFilter()
    }

    @Test("A style load filters ownership and applies sources before dependent layers")
    func loadContent() {
        let obsolete = MLNShapeSource(identifier: "obsolete", shapes: [], options: nil)
        let oldLayer = MLNLineStyleLayer(identifier: "old-line", source: obsolete)
        configureFilter(snapshot: StyleContentSnapshot(
            sources: ["obsolete": obsolete],
            managedSources: ["obsolete": ManagedSource(native: obsolete, declaration: nil)],
            managedLayers: [oldLayer]
        ))
        var operations: [String] = []
        when(sources).reset().perform { operations.append("reset sources") }
        when(layers).reset().perform { operations.append("reset layers") }
        when(layers).removeLayers(.any, from: .any).perform { operations.append("remove layers") }
        when(sources).apply(.any, additions: .any, in: .any).perform { operations.append("apply sources") }
        when(layers).addLayers(.any, to: .any).perform { operations.append("add layers") }

        coordinator.styleDidLoad(style, layers: definitions)

        #expect(operations == ["reset sources", "reset layers", "remove layers", "apply sources", "add layers"])
        verify(filter).snapshot(
            declarations: .matching { Set($0.keys) == ["route"] },
            sources: .matching { $0 === sources }, layers: .matching { $0 === layers },
            in: .matching { $0 === style }
        ).called(1)
        verify(filter).validate(
            .matching { Set($0.removals.keys) == ["obsolete"] },
            layers: .matching { $0.map(\.identifier) == ["line"] }, current: .any,
            in: .matching { $0 === style }
        ).called(1)
        verify(layers).removeLayers(
            .matching { $0.count == 1 && $0.first === oldLayer }, from: .matching { $0 === style }
        ).called(1)
        verify(sources).apply(
            .matching { Set($0.removals.keys) == ["obsolete"] && Set($0.additions.keys) == ["route"] },
            additions: .matching { $0.count == 1 && $0["route"]?.identifier == "route" },
            in: .matching { $0 === style }
        ).called(1)
        verify(layers).addLayers(
            .matching { $0.map(\.identifier) == ["line"] }, to: .matching { $0 === style }
        ).called(1)
    }

    @Test("A refresh keeps ownership and forwards the latest definitions")
    func refreshContent() {
        loadEmptyStyle()

        coordinator.updateLayers(definitions, in: style)

        verify(sources).reset().called(0)
        verify(layers).reset().called(0)
        verify(sources).apply(.any, additions: .any, in: .matching { $0 === style }).called(1)
        verify(layers).addLayers(
            .matching { $0.map(\.identifier) == ["line"] }, to: .matching { $0 === style }
        ).called(1)
    }

    @Test("A replacement style resets both data sources")
    func reloadStyle() {
        loadEmptyStyle()
        let replacement = MockMLNStyleRepresentable(policy: .relaxedVoid)

        coordinator.styleDidLoad(replacement, layers: definitions)

        verify(sources).reset().called(1)
        verify(layers).reset().called(1)
        verify(sources).apply(.any, additions: .any, in: .matching { $0 === replacement }).called(1)
        verify(layers).addLayers(.any, to: .matching { $0 === replacement }).called(1)
    }

    @Test("Updates before a style load do not reach the filter or data sources")
    func waitForStyleLoad() {
        coordinator.updateLayers(definitions, in: style)

        verify(sources).reset().called(0)
        verify(layers).reset().called(0)
        verify(filter).snapshot(declarations: .any, sources: .any, layers: .any, in: .any).called(0)
        verifyNoMutations()
    }

    @Test("Preflight failures prevent all content mutations", arguments: ValidationStage.allCases)
    func rejectContent(stage: ValidationStage) {
        loadEmptyStyle()
        switch stage {
        case .ownership:
            configureFilter(snapshot: nil)
        case .plan:
            configureFilter(acceptsPlan: false)
        case .construction:
            configureFilter(acceptsAdditions: false)
        }

        coordinator.updateLayers(definitions, in: style)

        verifyNoMutations()
        if stage == .ownership {
            verify(filter).validate(.any, layers: .any, current: .any, in: .any).called(0)
        }
        if stage != .construction {
            verify(filter).validateNewSources(.any, sources: .any).called(0)
        }
    }

    enum ValidationStage: CaseIterable, Sendable {
        case ownership, plan, construction
    }

    private var definitions: [StyleLayerDefinition] {
        [LineStyleLayer(identifier: "line", source: ShapeSource(identifier: "route") {
            MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        })]
    }

    private func configureFilter(
        snapshot: StyleContentSnapshot? = StyleContentSnapshot(), acceptsPlan: Bool = true,
        acceptsAdditions: Bool = true
    ) {
        filter.reset([.given])
        given(filter).snapshot(declarations: .any, sources: .any, layers: .any, in: .any).willReturn(snapshot)
        given(filter).validate(.any, layers: .any, current: .any, in: .any).willReturn(acceptsPlan)
        given(filter).validateNewSources(.any, sources: .any).willReturn(acceptsAdditions)
    }

    private func loadEmptyStyle() {
        coordinator.styleDidLoad(style, layers: [])
        sources.reset([.verify])
        layers.reset([.verify])
        filter.reset([.verify])
    }

    private func verifyNoMutations() {
        verify(layers).removeLayers(.any, from: .any).called(0)
        verify(sources).apply(.any, additions: .any, in: .any).called(0)
        verify(layers).addLayers(.any, to: .any).called(0)
    }
}
