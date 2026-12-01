import MapLibre
import MapLibreSwiftDSL
#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol MLNStyleRepresentable: AnyObject {
    @MainActor var layers: [MLNStyleLayer] { get }
    @MainActor func layer(withIdentifier identifier: String) -> MLNStyleLayer?
    @MainActor func makeLayer(from definition: StyleLayerDefinition) -> MLNStyleLayer
    @MainActor func addLayer(_ layer: MLNStyleLayer)
    @MainActor func insertLayer(_ layer: MLNStyleLayer, above sibling: MLNStyleLayer)
    @MainActor func insertLayer(_ layer: MLNStyleLayer, below sibling: MLNStyleLayer)
    @MainActor func insertLayer(_ layer: MLNStyleLayer, at index: UInt)
    @MainActor func removeLayer(_ layer: MLNStyleLayer)
    @MainActor func source(withIdentifier identifier: String) -> MLNSource?
    @MainActor func addSource(_ source: MLNSource)
    @MainActor func removeSource(_ source: MLNSource)
}
