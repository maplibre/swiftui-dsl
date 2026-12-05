import MapLibre

/// Captured source data for comparison across map updates.
/// Capture a separate value for each update and each style.
@MainActor
public struct SourceSnapshot {
    package enum Ownership {
        case managed
        case caller
    }

    package enum Change {
        case retain
        case update(@MainActor () -> Void)
        case replace
    }

    package let identifier: String
    package let ownership: Ownership
    private let sourceType: ObjectIdentifier
    private let nativeType: ObjectIdentifier?
    private let state: Any
    private let matchesState: (Any) -> Bool
    private let planChange: (Any, MLNSource) -> Change
    private let factory: () -> MLNSource

    /// Captures the configuration and data of a managed source.
    /// All captured values must preserve their comparison state after later source mutations.
    /// - Parameters:
    ///   - source: The declaration whose identifier and concrete type define the source.
    ///   - configuration: Constructor values whose changes require source replacement.
    ///   - data: Values whose changes permit an update to the existing native source.
    ///   - makeSource: Creates a fresh native source from the captured values for each style.
    ///   - updateSource: Applies the captured data to a compatible native source.
    public init<S: Source, Configuration: Equatable, Data: Equatable, Native: MLNSource>(
        source: S,
        configuration: Configuration,
        data: Data,
        makeSource: @escaping @MainActor () -> Native,
        updateSource: @escaping @MainActor (Native) -> Void
    ) {
        identifier = source.identifier
        ownership = .managed
        sourceType = ObjectIdentifier(S.self)
        nativeType = ObjectIdentifier(Native.self)
        state = (configuration, data)
        matchesState = { previous in
            guard let previous = previous as? (Configuration, Data) else { return false }
            return configuration == previous.0 && data == previous.1
        }
        planChange = { previous, native in
            guard let previous = previous as? (Configuration, Data),
                  configuration == previous.0, let native = native as? Native
            else { return .replace }
            return data == previous.1 ? .retain : .update { updateSource(native) }
        }
        factory = makeSource
    }

    package init(replacing source: any Source) {
        identifier = source.identifier
        ownership = .managed
        sourceType = ObjectIdentifier(type(of: source))
        nativeType = nil
        state = source
        matchesState = { previous in
            type(of: source) is AnyClass && (source as AnyObject) === (previous as AnyObject)
        }
        planChange = { _, _ in .replace }
        factory = source.makeMGLSource
    }

    package init(callerSource source: MLNSource) {
        identifier = source.identifier
        ownership = .caller
        sourceType = ObjectIdentifier(type(of: source))
        nativeType = ObjectIdentifier(type(of: source))
        state = source
        matchesState = { ($0 as? MLNSource) === source }
        planChange = { _, native in native === source ? .retain : .replace }
        factory = { source }
    }

    package func matches(_ other: Self) -> Bool {
        identifier == other.identifier && ownership == other.ownership
            && sourceType == other.sourceType && nativeType == other.nativeType && matchesState(other.state)
    }

    package func change(from previous: Self, appliedTo native: MLNSource) -> Change {
        guard identifier == previous.identifier, identifier == native.identifier,
              ownership == previous.ownership, sourceType == previous.sourceType, nativeType == previous.nativeType
        else { return .replace }
        return planChange(previous.state, native)
    }

    package func makeSource() -> MLNSource {
        factory()
    }
}
