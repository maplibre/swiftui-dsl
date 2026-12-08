import MapLibre
import MapLibreSwiftDSL

struct CounterSource: Source {
    let identifier = "route"
    let value: Int

    func makeMGLSource() -> MLNSource {
        makeNative()
    }

    private func makeNative() -> MLNShapeSource {
        MLNShapeSource(
            identifier: identifier,
            shape: MLNPointFeature(coordinate: .init(latitude: Double(value), longitude: 0)),
            options: nil
        )
    }

    @MainActor func snapshot() -> SourceSnapshot {
        SourceSnapshot(
            source: self,
            configuration: "counter",
            data: value,
            makeSource: makeNative,
            updateSource: { (native: MLNShapeSource) in
                native.shape = MLNPointFeature(coordinate: .init(latitude: Double(value), longitude: 0))
            }
        )
    }
}
