import Foundation
import MapLibre

/// A description of a data source for layers in a MapLibre style.
///
/// Map updates retain compatible `ShapeSource` instances and update their data.
/// Other conformers require native source replacement on each content update.
/// To share a custom source between layers, use the same class instance.
/// Conflicting declarations with one identifier leave the previous map content unchanged.
public protocol Source {
    /// A string that uniquely identifies the source in the style to which it is added.
    var identifier: String { get }

    func makeMGLSource() -> MLNSource
}

/// A description of the data underlying an ``MLNShapeSource``.
public enum ShapeData {
    /// A URL from which to load GeoJSON.
    case geoJSONURL(URL)
    /// Generic shapes. These will NOT preserve any attributes.
    case shapes([MLNShape])
    /// Features which retain attributes when styled, filtered via a predicate, etc.
    case features([MLNShape & MLNFeature])
}

public struct ShapeSource: Source {
    public let identifier: String
    public let options: [MLNShapeSourceOption: Any]?
    let data: ShapeData

    public init(
        identifier: String,
        options: [MLNShapeSourceOption: Any]? = nil,
        @ShapeDataBuilder _ makeShapeDate: () -> ShapeData
    ) {
        self.identifier = identifier
        self.options = options
        data = makeShapeDate()
    }

    public func makeMGLSource() -> MLNSource {
        // TODO: Options! These should be represented via modifiers like .clustered()
        switch data {
        case let .geoJSONURL(url):
            MLNShapeSource(identifier: identifier, url: url, options: options)
        case let .shapes(shapes):
            MLNShapeSource(identifier: identifier, shapes: shapes, options: options)
        case let .features(features):
            MLNShapeSource(identifier: identifier, features: features, options: options)
        }
    }
}

package struct ShapeSourceState {
    package let options: NSDictionary
    private let url: URL?
    private let shape: MLNShape?
    private let content: Data?

    package init(_ source: ShapeSource) {
        options = NSDictionary(dictionary: source.options ?? [:])
        switch source.data {
        case let .geoJSONURL(url):
            self.url = url
            shape = nil
            content = nil
        case let .shapes(shapes):
            url = nil
            shape = MLNShapeCollection(shapes: shapes)
            content = Self.content(of: shape)
        case let .features(features):
            url = nil
            shape = MLNShapeCollectionFeature(shapes: features)
            content = Self.content(of: shape)
        }
    }

    private static func content(of shape: MLNShape?) -> Data? {
        guard let shape,
              let object = try? JSONSerialization.jsonObject(
                  with: shape.geoJSONData(usingEncoding: String.Encoding.utf8.rawValue)
              ) else { return nil }
        // JSON preserves the distinction between Boolean and numeric feature attributes.
        return try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
    }

    package func hasSameData(as other: Self) -> Bool {
        if let url {
            return url == other.url
        }
        guard other.url == nil, let content, let otherContent = other.content else { return false }
        return content == otherContent
    }

    @MainActor
    package func apply(to source: MLNShapeSource) {
        if let url {
            source.url = url
        } else {
            source.shape = shape
        }
    }
}

@resultBuilder
public enum ShapeDataBuilder: DefaultResultBuilder {
    public static func buildExpression(_ expression: MLNShape) -> [MLNShape] {
        [expression]
    }

    public static func buildExpression(_ expression: [MLNShape]) -> [MLNShape] {
        expression
    }

    public static func buildExpression(_: Void) -> [MLNShape] {
        []
    }

    public static func buildBlock(_ components: [MLNShape]...) -> [MLNShape] {
        components.flatMap { $0 }
    }

    public static func buildArray(_ components: [MLNShape]) -> [MLNShape] {
        components
    }

    public static func buildArray(_ components: [[MLNShape]]) -> [MLNShape] {
        components.flatMap { $0 }
    }

    public static func buildEither(first components: [MLNShape]) -> [MLNShape] {
        components
    }

    public static func buildEither(second components: [MLNShape]) -> [MLNShape] {
        components
    }

    public static func buildOptional(_ components: [MLNShape]?) -> [MLNShape] {
        components ?? []
    }

    /// Convert the collected MLNShape array to ShapeData
    public static func buildFinalResult(_ components: [MLNShape]) -> ShapeData {
        let features = components.compactMap { $0 as? MLNShape & MLNFeature }
        if features.count == components.count {
            return .features(features)
        } else {
            return .shapes(components)
        }
    }
}
