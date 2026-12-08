import Foundation
import MapLibre

@MainActor
public extension ShapeSource {
    /// Captures constructor options and data for selective source updates.
    /// Geometry references remain shared. Apply the result before those references change again.
    /// - Returns: A snapshot that compares the data recorded at capture time.
    func snapshot() -> SourceSnapshot {
        let captured = CapturedShapeData(data)
        return SourceSnapshot(
            source: self,
            configuration: CapturedShapeOptions(values: NSDictionary(dictionary: options ?? [:])),
            data: captured,
            makeSource: { makeNativeSource() },
            updateSource: { (native: MLNShapeSource) in captured.apply(to: native) }
        )
    }
}

private struct CapturedShapeOptions: Equatable {
    let values: NSDictionary
}

/// Records the source URL or GeoJSON for comparison. Geometry references remain shared for application.
private struct CapturedShapeData: Equatable {
    private let url: URL?
    private let geometry: MLNShape?
    private let comparisonData: Data?
    private let comparisonFailure = UUID()

    init(_ data: ShapeData) {
        switch data {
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

    static func == (lhs: Self, rhs: Self) -> Bool {
        if let url = lhs.url {
            return url == rhs.url
        }
        guard rhs.url == nil else { return false }
        guard let comparisonData = lhs.comparisonData, let otherData = rhs.comparisonData else {
            return lhs.comparisonFailure == rhs.comparisonFailure
        }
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
