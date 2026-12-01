import Foundation
import MapLibre

package extension ShapeSource {
    /// Returns a source value with comparison data captured from the current declaration.
    /// Geometry references remain shared.
    /// Capture the source again to record later mutations.
    func capturedForComparison() -> Self {
        var captured = self
        captured.comparisonSnapshot = Snapshot(self)
        return captured
    }

    /// Returns whether both declarations have the same constructor options.
    func hasSameOptions(as other: Self) -> Bool {
        let capturedOptions = comparisonSnapshot?.options ?? NSDictionary(dictionary: options ?? [:])
        let otherOptions = other.comparisonSnapshot?.options ?? NSDictionary(dictionary: other.options ?? [:])
        return capturedOptions == otherOptions
    }

    /// Returns whether both declarations have the same URL or geometry data.
    /// Captured values compare the data recorded at capture time.
    func hasSameData(as other: Self) -> Bool {
        let captured = comparisonSnapshot ?? Snapshot(self)
        let otherCaptured = other.comparisonSnapshot ?? Snapshot(other)
        return captured.hasSameData(as: otherCaptured)
    }

    /// Returns whether identifiers, constructor options, and data match for both declarations.
    func matches(_ other: Self) -> Bool {
        identifier == other.identifier && hasSameOptions(as: other) && hasSameData(as: other)
    }

    /// Updates the data of an existing native shape source.
    /// Constructor options must match the declaration used to create the native source.
    @MainActor
    func apply(to source: MLNShapeSource) {
        let captured = comparisonSnapshot ?? Snapshot(self)
        captured.apply(to: source)
    }
}
