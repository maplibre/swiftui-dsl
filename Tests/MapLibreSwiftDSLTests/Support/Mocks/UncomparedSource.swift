import MapLibre
import MapLibreSwiftDSL

struct UncomparedSource: Source {
    let identifier = "route"

    func makeMGLSource() -> MLNSource {
        MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}
