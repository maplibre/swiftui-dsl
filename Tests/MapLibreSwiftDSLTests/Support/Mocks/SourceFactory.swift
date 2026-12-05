import MapLibre
import MapLibreSwiftDSL

enum SourceFactory: CaseIterable, Sendable {
    case declaration
    case snapshot

    @MainActor
    func makeSource(from declaration: ShapeSource) -> MLNSource {
        switch self {
        case .declaration: declaration.makeMGLSource()
        case .snapshot: declaration.snapshot().makeSource()
        }
    }
}
