import Foundation
import MapLibre
import MapLibreSwiftDSL
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol StyleContentFiltering: AnyObject {
    @MainActor func snapshot(
        declarations: [String: StyleLayerSource], sources: any SourcesManaging, layers: any LayersManaging,
        in style: any MLNStyleRepresentable
    ) -> StyleContentSnapshot?
    @MainActor func validate(
        _ changes: SourceChanges, layers: [StyleLayerDefinition], current: StyleContentSnapshot,
        in style: any MLNStyleRepresentable
    ) -> Bool
    @MainActor func validateNewSources(_ additions: [String: MLNSource], sources: any SourcesManaging) -> Bool
}

/// Filters current ownership and rejects changes that conflict with unmanaged content.
@MainActor
final class StyleContentFilter: StyleContentFiltering {
    func snapshot(
        declarations: [String: StyleLayerSource], sources: any SourcesManaging, layers: any LayersManaging,
        in style: any MLNStyleRepresentable
    ) -> StyleContentSnapshot? {
        let managedSources = sources.managedSources
        let identifiers = Set(declarations.keys).union(managedSources.keys)
        var current = StyleContentSnapshot()
        for id in identifiers {
            current.sources[id] = style.source(withIdentifier: id)
        }
        current.managedSources = managedSources.filter { current.sources[$0.key] === $0.value.native }
        current.managedLayers = layers.managedLayers.filter { style.layer(withIdentifier: $0.identifier) === $0 }

        for (id, declaration) in declarations {
            switch declaration {
            case let .mglSource(native):
                if sources.isRetired(native), current.sources[id] !== native {
                    NSLog("Source belongs to a previous style: \(id). Supply a fresh native source.")
                    return nil
                }
            case .source:
                if current.sources[id] != nil, current.managedSources[id] == nil {
                    NSLog("Unmanaged source identifier conflict: \(id). Keeping the previous content.")
                    return nil
                }
            }
        }
        return current
    }

    func validate(
        _ changes: SourceChanges, layers: [StyleLayerDefinition], current: StyleContentSnapshot,
        in style: any MLNStyleRepresentable
    ) -> Bool {
        let managedIDs = Set(current.managedLayers.map(\.identifier))
        if !changes.removals.isEmpty {
            for layer in style.layers where !managedIDs.contains(layer.identifier) {
                if let bound = layer as? MLNForegroundStyleLayer, let id = bound.sourceIdentifier,
                   changes.removals[id] != nil
                {
                    NSLog("Unmanaged layer still uses source: \(id). Keeping the previous content.")
                    return false
                }
            }
        }
        for layer in layers where !managedIDs.contains(layer.identifier) {
            guard style.layer(withIdentifier: layer.identifier) == nil else {
                NSLog("Unmanaged layer identifier conflict: \(layer.identifier). Keeping the previous content.")
                return false
            }
        }
        return true
    }

    func validateNewSources(_ additions: [String: MLNSource], sources: any SourcesManaging) -> Bool {
        for (id, native) in additions {
            guard native.identifier == id, !sources.isRetired(native) else {
                NSLog(
                    "Invalid native source for declaration: \(id). Supply a fresh source with the declared identifier."
                )
                return false
            }
        }
        return true
    }
}
