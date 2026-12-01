import MapLibre

package extension StyleLayerSource {
    /// Returns whether two declarations can share one native source.
    ///
    /// Declarations must use the same case and identifier.
    /// Shape sources require equal options and current data.
    /// Native sources and custom class sources require the same instance.
    /// Custom value sources do not match.
    func matches(_ other: Self) -> Bool {
        guard identifier == other.identifier else { return false }
        switch (self, other) {
        case let (.mglSource(lhs), .mglSource(rhs)):
            return lhs === rhs
        case let (.source(lhs), .source(rhs)):
            if let lhs = lhs as? ShapeSource, let rhs = rhs as? ShapeSource {
                return lhs.matches(rhs)
            }
            return type(of: lhs) is AnyClass && (lhs as AnyObject) === (rhs as AnyObject)
        default:
            return false
        }
    }
}
