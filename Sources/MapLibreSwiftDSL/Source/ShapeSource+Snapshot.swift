import Foundation
import MapLibre

extension ShapeSource {
    /// A captured ``ShapeSource`` declaration used to compare refreshes.
    ///
    /// Comparison data records the source URL or GeoJSON at capture time.
    /// Geometry references remain available for applying updates and can still contain mutable shapes.
    struct Snapshot {
        /// The constructor options captured with the declaration.
        let options: NSDictionary
        private let url: URL?
        private let geometry: MLNShape?
        private let comparisonData: Data?

        init(_ source: ShapeSource) {
            options = NSDictionary(dictionary: source.options ?? [:])
            switch source.data {
            case let .geoJSONURL(url):
                self.url = url
                geometry = nil
                comparisonData = nil
            case let .shapes(shapes):
                url = nil
                geometry = MLNShapeCollection(shapes: shapes)
                comparisonData = Self.comparisonData(of: geometry)
            case let .features(features):
                url = nil
                geometry = MLNShapeCollectionFeature(shapes: features)
                comparisonData = Self.comparisonData(of: geometry)
            }
        }

        private static func comparisonData(of geometry: MLNShape?) -> Data? {
            guard let geometry,
                  let object = try? JSONSerialization.jsonObject(
                      with: geometry.geoJSONData(usingEncoding: String.Encoding.utf8.rawValue)
                  ) else { return nil }
            // JSON preserves the distinction between Boolean and numeric feature attributes.
            return try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
        }

        func hasSameData(as other: Self) -> Bool {
            if let url {
                return url == other.url
            }
            guard other.url == nil, let comparisonData, let otherData = other.comparisonData else { return false }
            return comparisonData == otherData
        }

        @MainActor
        func apply(to source: MLNShapeSource) {
            if let url {
                source.url = url
            } else {
                source.shape = geometry
            }
        }
    }
}
