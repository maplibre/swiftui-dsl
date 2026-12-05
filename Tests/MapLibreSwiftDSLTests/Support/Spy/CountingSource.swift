import MapLibre
import MapLibreSwiftDSL

final class CountingSource: Source {
    let identifier = "route"
    var constructions = 0

    func makeMGLSource() -> MLNSource {
        constructions += 1
        return MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}
