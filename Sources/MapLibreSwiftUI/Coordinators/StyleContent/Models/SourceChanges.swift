import MapLibre
import MapLibreSwiftDSL

/// A source change plan that does not mutate the style or call native source factories.
struct SourceChanges {
    /// DSL-owned native sources that can serve the incoming declarations.
    private(set) var retained: [String: ManagedSource] = [:]

    /// DSL-owned native sources that are obsolete or require replacement.
    private(set) var removals: [String: MLNSource]

    /// Declarations whose native sources must be added to the style, including replacements.
    private(set) var additions: [String: StyleLayerSource] = [:]

    /// Captured shape declarations whose data must update a retained native source.
    private(set) var updates: [String: ShapeSource] = [:]

    /// Native instances used by caller-owned declarations, including sources already in the style.
    private(set) var callerSources: [MLNSource] = []

    /// Plans source changes from incoming declarations and the current style ownership.
    /// - Parameters:
    ///   - declarations: Source declarations keyed by their unique style identifier.
    ///   - current: The style contents after native instance identity and source ownership checks.
    init(declarations: [String: StyleLayerSource], current: StyleContentSnapshot) {
        // Sources remain scheduled for removal until an incoming declaration retains or claims them.
        removals = current.managedSources.mapValues(\.native)
        for (id, declaration) in declarations {
            switch declaration {
            case let .source(source):
                // Reused feature objects can mutate between refreshes, so comparison data must be captured here.
                let captured = (source as? ShapeSource)?.capturedForComparison()
                if let old = current.managedSources[id], let previous = old.declaration, let next = captured,
                   previous.hasSameOptions(as: next), old.native is MLNShapeSource
                {
                    retained[id] = ManagedSource(native: old.native, declaration: next)
                    removals[id] = nil
                    if !previous.hasSameData(as: next) {
                        updates[id] = next
                    }
                } else if let captured {
                    additions[id] = .source(captured)
                } else {
                    // Custom conformers do not provide a data comparison contract through Source.
                    additions[id] = declaration
                }
            case let .mglSource(native):
                // Native references transfer ownership to the caller, including previously managed sources.
                removals[id] = nil
                callerSources.append(current.sources[id] ?? native)
                if current.sources[id] == nil {
                    additions[id] = declaration
                }
            }
        }
    }
}
