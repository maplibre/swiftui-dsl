import MapLibre

struct StyleContentSnapshot {
    var sources: [String: MLNSource] = [:]
    var managedSources: [String: ManagedSource] = [:]
    var managedLayers: [MLNStyleLayer] = []
}
