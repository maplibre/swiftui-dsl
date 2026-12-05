import MapLibreSwiftDSL

extension SourceSnapshot.Change {
    var shouldRetain: Bool {
        if case .retain = self {
            true
        } else {
            false
        }
    }

    var needsReplace: Bool {
        if case .replace = self {
            true
        } else {
            false
        }
    }

    var needsUpdate: Bool {
        if case .update = self {
            true
        } else {
            false
        }
    }
}
