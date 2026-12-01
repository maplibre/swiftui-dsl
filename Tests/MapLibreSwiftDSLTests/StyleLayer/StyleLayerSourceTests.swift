import MapLibre
import MapLibreSwiftDSL
import Testing

@MainActor
struct StyleLayerSourceTests {
    @Test("Shape declarations match identifiers, options, and current data")
    func matchShapeSources() {
        let original = shape()

        #expect(original.matches(shape()))
        #expect(!original.matches(shape(id: "other")))
        #expect(!original.matches(shape(latitude: 12)))
        #expect(!original.matches(shape(options: [.lineDistanceMetrics: true])))
    }

    @Test("Native sources require the same instance and declaration case")
    func matchNativeSources() {
        let native = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        let other = MLNShapeSource(identifier: "route", shapes: [], options: nil)
        let declaration = StyleLayerSource.mglSource(native)

        #expect(declaration.matches(.mglSource(native)))
        #expect(!declaration.matches(.mglSource(other)))
        #expect(!declaration.matches(.source(ValueSource(native: native))))
    }

    @Test("Custom class sources match by identity and custom value sources do not match")
    func matchCustomSources() {
        let reference = ReferenceSource()
        let declaration = StyleLayerSource.source(reference)
        let value = StyleLayerSource.source(ValueSource(native: reference.makeMGLSource()))

        #expect(declaration.matches(.source(reference)))
        #expect(!declaration.matches(.source(ReferenceSource())))
        #expect(!declaration.matches(value))
        #expect(!value.matches(value))
    }

    private func shape(
        id: String = "route", latitude: Double = 1, options: [MLNShapeSourceOption: Any]? = nil
    ) -> StyleLayerSource {
        .source(ShapeSource(identifier: id, options: options) {
            MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
        })
    }
}

private final class ReferenceSource: Source {
    let identifier = "route"

    func makeMGLSource() -> MLNSource {
        MLNShapeSource(identifier: identifier, shapes: [], options: nil)
    }
}

private struct ValueSource: Source {
    let native: MLNSource
    var identifier: String {
        native.identifier
    }

    func makeMGLSource() -> MLNSource {
        native
    }
}
