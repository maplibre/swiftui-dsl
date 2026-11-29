import Foundation
import MapLibre
import MapLibreSwiftDSL
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol SourcesCoordinating: AnyObject {
    @MainActor func updateSources(
        in style: any MLNStyleRepresentable,
        layers: [StyleLayerDefinition],
        replacing managedLayers: [MLNStyleLayer]
    ) -> Bool
}

/// Reconciles source identity and data before the map creates replacement layers.
@MainActor
final class SourcesCoordinator: SourcesCoordinating {
    private weak var contentStyle: (any MLNStyleRepresentable)?
    private let callerSources = NSHashTable<MLNSource>.weakObjects()
    private let retiredSources = NSHashTable<MLNSource>.weakObjects()
    private struct ManagedSource {
        let native: MLNSource
        var shape: ShapeSourceState?
    }

    private var managedSources: [String: ManagedSource] = [:]

    /// Returns false without changing style content if declarations conflict or a source cannot be replaced safely.
    func updateSources(
        in mglStyle: any MLNStyleRepresentable,
        layers: [StyleLayerDefinition],
        replacing managedLayers: [MLNStyleLayer]
    ) -> Bool {
        if contentStyle !== mglStyle {
            for source in callerSources.allObjects + managedSources.values.map(\.native) {
                retiredSources.add(source)
            }
            callerSources.removeAllObjects()
            contentStyle = mglStyle
            managedSources = [:]
        }

        var declarations: [String: StyleLayerSource] = [:]
        var shapes: [String: ShapeSourceState] = [:]
        var layerIDs = Set<String>()
        for layer in layers {
            guard layerIDs.insert(layer.identifier).inserted else {
                NSLog("Duplicate managed layer identifier: \(layer.identifier). Keeping the previous content.")
                return false
            }
            guard let bound = layer as? SourceBoundStyleLayerDefinition else { continue }
            let id = bound.source.identifier
            let shape: ShapeSourceState? = if case let .source(source) = bound.source,
                                              let source = source as? ShapeSource
            {
                ShapeSourceState(source)
            } else {
                nil
            }
            if let previous = declarations[id] {
                let matches: Bool = switch (previous, bound.source) {
                case let (.mglSource(lhs), .mglSource(rhs)):
                    lhs === rhs
                case let (.source(lhs), .source(rhs)):
                    if let lhs = shapes[id], let rhs = shape {
                        lhs.options == rhs.options && lhs.hasSameData(as: rhs)
                    } else {
                        type(of: lhs) is AnyClass && (lhs as AnyObject) === (rhs as AnyObject)
                    }
                default:
                    false
                }
                guard matches else {
                    NSLog("Conflicting source declarations: \(id). Keeping the previous content.")
                    return false
                }
            } else {
                declarations[id] = bound.source
                shapes[id] = shape
            }
        }

        for (id, declaration) in declarations {
            if case let .mglSource(native) = declaration, retiredSources.contains(native),
               mglStyle.source(withIdentifier: id) !== native
            {
                NSLog("Source belongs to a previous style: \(id). Supply a fresh native source.")
                return false
            }
            if case .source = declaration, let native = mglStyle.source(withIdentifier: id),
               managedSources[id]?.native !== native
            {
                NSLog("Unmanaged source identifier conflict: \(id). Keeping the previous content.")
                return false
            }
        }

        var removals = Set<String>()
        for (id, old) in managedSources {
            guard mglStyle.source(withIdentifier: id) === old.native else { continue }
            if case .source? = declarations[id], let previous = old.shape, let next = shapes[id],
               previous.options == next.options, old.native is MLNShapeSource
            {
                continue
            }
            // Native references transfer ownership to the caller.
            if case .mglSource? = declarations[id] {
                continue
            }
            removals.insert(id)
        }

        let oldLayerIDs = Set(managedLayers.filter {
            mglStyle.layer(withIdentifier: $0.identifier) === $0
        }.map(\.identifier))
        for layer in mglStyle.layers where !oldLayerIDs.contains(layer.identifier) {
            if let bound = layer as? MLNForegroundStyleLayer, let id = bound.sourceIdentifier, removals.contains(id) {
                NSLog("Unmanaged layer still uses source: \(id). Keeping the previous content.")
                return false
            }
        }
        for layer in layers where !oldLayerIDs.contains(layer.identifier) {
            guard mglStyle.layer(withIdentifier: layer.identifier) == nil else {
                NSLog("Unmanaged layer identifier conflict: \(layer.identifier). Keeping the previous content.")
                return false
            }
        }

        var additions: [String: MLNSource] = [:]
        for (id, declaration) in declarations {
            guard case let .source(source) = declaration,
                  removals.contains(id) || mglStyle.source(withIdentifier: id) == nil else { continue }
            let native = source.makeMGLSource()
            guard native.identifier == id, !retiredSources.contains(native) else {
                NSLog(
                    "Invalid native source for declaration: \(id). Supply a fresh source with the declared identifier."
                )
                return false
            }
            additions[id] = native
        }

        for layer in managedLayers where mglStyle.layer(withIdentifier: layer.identifier) === layer {
            mglStyle.removeLayer(layer)
        }
        managedSources = managedSources.filter { mglStyle.source(withIdentifier: $0.key) === $0.value.native }
        for id in removals {
            if let old = managedSources[id], mglStyle.source(withIdentifier: id) === old.native {
                mglStyle.removeSource(old.native)
            }
            managedSources[id] = nil
        }
        for (id, declaration) in declarations {
            guard case .source = declaration else {
                managedSources[id] = nil
                continue
            }
            if let old = managedSources[id], mglStyle.source(withIdentifier: id) === old.native,
               let shape = shapes[id], let native = old.native as? MLNShapeSource
            {
                if old.shape?.hasSameData(as: shape) != true {
                    shape.apply(to: native)
                }
                managedSources[id] = ManagedSource(native: native, shape: shape)
            } else if let native = additions[id] {
                mglStyle.addSource(native)
                managedSources[id] = ManagedSource(native: native, shape: shapes[id])
            }
        }
        for (id, declaration) in declarations {
            if case let .mglSource(native) = declaration {
                if mglStyle.source(withIdentifier: id) == nil {
                    mglStyle.addSource(native)
                }
                if let source = mglStyle.source(withIdentifier: id) {
                    callerSources.add(source)
                }
            }
        }
        return true
    }
}
