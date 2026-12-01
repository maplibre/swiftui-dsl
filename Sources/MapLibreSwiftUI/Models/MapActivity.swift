/// Identifies the map activity for debugging.
public enum MapActivity: Int, CustomStringConvertible {
    /// Navigation in a standard window. Default.
    case standard = 0
    /// Navigation in a CarPlay template.
    case carplay = 2025

    /// The name of the map activity.
    public var description: String {
        switch self {
        case .standard:
            "standard"
        case .carplay:
            "carplay"
        }
    }
}
