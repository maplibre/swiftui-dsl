import Foundation
import MapLibre
import MapLibreSwiftDSL
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol StyleContentCoordinating: AnyObject {
    @MainActor
    func styleDidLoad(_ style: any MLNStyleRepresentable, layers: [StyleLayerDefinition])

    @MainActor
    func updateLayers(_ layers: [StyleLayerDefinition], in style: any MLNStyleRepresentable)
}

/// Coordinates source and layer changes for the loaded style.
@MainActor
final class StyleContentCoordinator: StyleContentCoordinating {
    private weak var loadedStyle: (any MLNStyleRepresentable)?
    private let sources: any SourcesManaging
    private let layers: any LayersManaging
    private let filter: any StyleContentFiltering

    init(
        sources: any SourcesManaging = SourcesDataSource(), layers: any LayersManaging = LayersDataSource(),
        filter: any StyleContentFiltering = StyleContentFilter()
    ) {
        self.sources = sources
        self.layers = layers
        self.filter = filter
    }

    func styleDidLoad(_ style: any MLNStyleRepresentable, layers definitions: [StyleLayerDefinition]) {
        if loadedStyle !== style {
            sources.reset()
            layers.reset()
            loadedStyle = style
        }
        updateLayers(definitions, in: style)
    }

    func updateLayers(_ definitions: [StyleLayerDefinition], in style: any MLNStyleRepresentable) {
        guard loadedStyle === style,
              let declarations = collectDeclarations(from: definitions),
              let current = filter.snapshot(declarations: declarations, sources: sources, layers: layers, in: style)
        else { return }
        let changes = SourceChanges(declarations: declarations, current: current)
        guard filter.validate(changes, layers: definitions, current: current, in: style) else { return }
        let additions = makeSources(for: changes)
        guard filter.validateNewSources(additions, sources: sources) else { return }

        layers.removeLayers(current.managedLayers, from: style)
        sources.apply(changes, additions: additions, in: style)
        layers.addLayers(definitions, to: style)
    }

    private func collectDeclarations(from layers: [StyleLayerDefinition]) -> [String: StyleLayerSource]? {
        var declarations: [String: StyleLayerSource] = [:]
        var layerIDs = Set<String>()
        for layer in layers {
            guard layerIDs.insert(layer.identifier).inserted else {
                NSLog("Duplicate managed layer identifier: \(layer.identifier). Keeping the previous content.")
                return nil
            }
            guard let bound = layer as? SourceBoundStyleLayerDefinition else { continue }
            let id = bound.source.identifier
            let declaration = bound.source
            if let previous = declarations[id] {
                guard previous.matches(declaration) else {
                    NSLog("Conflicting source declarations: \(id). Keeping the previous content.")
                    return nil
                }
            } else {
                declarations[id] = declaration
            }
        }

        return declarations
    }

    private func makeSources(for changes: SourceChanges) -> [String: MLNSource] {
        changes.additions.mapValues { declaration in
            switch declaration {
            case let .source(source): source.makeMGLSource()
            case let .mglSource(native): native
            }
        }
    }
}
