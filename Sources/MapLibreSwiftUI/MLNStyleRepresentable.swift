import MapLibre
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol MLNStyleRepresentable: AnyObject {
    @MainActor var layers: [MLNStyleLayer] { get }
    @MainActor func layer(withIdentifier identifier: String) -> MLNStyleLayer?
    @MainActor func removeLayer(_ layer: MLNStyleLayer)
    @MainActor func source(withIdentifier identifier: String) -> MLNSource?
    @MainActor func addSource(_ source: MLNSource)
    @MainActor func removeSource(_ source: MLNSource)
}

extension MLNStyle: MLNStyleRepresentable {}
