import Foundation
import MapLibre
import MapLibreSwiftDSL

#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol SourcesManaging: AnyObject {
    @MainActor var managedSources: [String: ManagedSource] { get }
    @MainActor func reset()
    @MainActor func isRetired(_ source: MLNSource) -> Bool
    @MainActor func apply(_ changes: SourceChanges, additions: [String: MLNSource], in style: any MLNStyleRepresentable)
}

@MainActor
final class SourcesDataSource: SourcesManaging {
    private let callerSources = NSHashTable<MLNSource>.weakObjects()
    private let retiredSources = NSHashTable<MLNSource>.weakObjects()
    private(set) var managedSources: [String: ManagedSource] = [:]

    func reset() {
        for source in callerSources.allObjects + managedSources.values.map(\.native) {
            retiredSources.add(source)
        }
        callerSources.removeAllObjects()
        managedSources = [:]
    }

    func isRetired(_ source: MLNSource) -> Bool {
        retiredSources.contains(source)
    }

    func apply(_ changes: SourceChanges, additions: [String: MLNSource], in style: any MLNStyleRepresentable) {
        for source in changes.removals.values {
            style.removeSource(source)
        }
        for (id, declaration) in changes.updates {
            if let native = changes.retained[id]?.native as? MLNShapeSource {
                declaration.apply(to: native)
            }
        }
        managedSources = changes.retained
        for (id, native) in additions {
            style.addSource(native)
            if case let .source(declaration)? = changes.additions[id] {
                managedSources[id] = ManagedSource(native: native, declaration: declaration as? ShapeSource)
            }
        }
        for source in changes.callerSources {
            callerSources.add(source)
        }
    }
}
