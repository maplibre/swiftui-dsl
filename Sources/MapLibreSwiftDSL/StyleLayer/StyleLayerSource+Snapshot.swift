import MapLibre

@MainActor
package extension StyleLayerSource {
    func snapshot() -> SourceSnapshot {
        switch self {
        case let .source(source): source.snapshot()
        case let .mglSource(source): SourceSnapshot(callerSource: source)
        }
    }
}
