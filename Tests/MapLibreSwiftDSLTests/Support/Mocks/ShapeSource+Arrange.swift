import MapLibre
import MapLibreSwiftDSL

extension ShapeSource {
    static func arrange(latitude: Double = 1, options: [MLNShapeSourceOption: Any]? = nil) -> ShapeSource {
        ShapeSource(identifier: "route", options: options) {
            MLNPointFeature(coordinate: .init(latitude: latitude, longitude: 2))
        }
    }
}
