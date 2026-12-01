import MapLibre
import MapLibreSwiftDSL
import Testing

@MainActor
struct ShapeSourceComparisonTests {
    @Test("Source matching compares identifiers, constructor options, and feature data")
    func compareDeclarations() {
        let source = pointSource()

        #expect(source.matches(pointSource(options: [:])))
        #expect(!source.matches(pointSource(id: "other")))
        #expect(!source.hasSameData(as: pointSource(latitude: 12)))
        #expect(source.hasSameOptions(as: pointSource(latitude: 12)))
        #expect(!source.hasSameOptions(as: pointSource(options: [.lineDistanceMetrics: true])))
    }

    @Test("Captured declarations detect mutations to reused feature objects")
    func compareMutableFeatures() {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        point.attributes = ["value": true]
        let source = ShapeSource(identifier: "route") { point }
        let previous = source.capturedForComparison()
        point.coordinate = .init(latitude: 12, longitude: 2)
        point.attributes = ["value": 1]
        let current = source.capturedForComparison()

        #expect(!previous.hasSameData(as: current))
        #expect(!previous.matches(current))
        #expect(previous.hasSameOptions(as: current))
        #expect(source.matches(current))
    }

    @Test("Capturing an already captured declaration records later geometry mutations")
    func recaptureDeclaration() {
        let point = MLNPointFeature(coordinate: .init(latitude: 1, longitude: 2))
        let captured = ShapeSource(identifier: "route") { point }.capturedForComparison()
        point.coordinate = .init(latitude: 12, longitude: 2)

        let recaptured = captured.capturedForComparison()

        #expect(!captured.hasSameData(as: recaptured))
        #expect(recaptured.matches(pointSource(latitude: 12)))
    }

    private func pointSource(
        id: String = "route", latitude: Double = 1, options: [MLNShapeSourceOption: Any]? = nil
    ) -> ShapeSource {
        ShapeSource(identifier: id, options: options) {
            MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
        }
    }
}
