import Foundation
import MapLibre
import MapLibreSwiftDSL

#if MapLibreDeveloper
    import Mockable
#endif

#if MapLibreDeveloper
    @Mockable
#endif
protocol LayersManaging: AnyObject {
    @MainActor var managedLayers: [MLNStyleLayer] { get }
    @MainActor func reset()
    @MainActor func removeLayers(_ layers: [MLNStyleLayer], from style: any MLNStyleRepresentable)
    @MainActor func addLayers(_ definitions: [StyleLayerDefinition], to style: any MLNStyleRepresentable)
}

@MainActor
final class LayersDataSource: LayersManaging {
    private(set) var managedLayers: [MLNStyleLayer] = []

    func reset() {
        managedLayers = []
    }

    func removeLayers(_ layers: [MLNStyleLayer], from style: any MLNStyleRepresentable) {
        for layer in layers {
            style.removeLayer(layer)
        }
        managedLayers = []
    }

    func addLayers(_ definitions: [StyleLayerDefinition], to mglStyle: any MLNStyleRepresentable) {
        let firstSymbolLayer = mglStyle.layers.first { layer in
            layer is MLNSymbolStyleLayer
        }

        for layerSpec in definitions {
            let newLayer = mglStyle.makeLayer(from: layerSpec)

            newLayer.isVisible = layerSpec.isVisible

            if let minZoom = layerSpec.minimumZoomLevel {
                newLayer.minimumZoomLevel = minZoom
            }

            if let maxZoom = layerSpec.maximumZoomLevel {
                newLayer.maximumZoomLevel = maxZoom
            }

            switch layerSpec.insertionPosition {
            case let .above(.layer(layerId: id)):
                if let layer = mglStyle.layer(withIdentifier: id) {
                    mglStyle.insertLayer(newLayer, above: layer)
                } else {
                    NSLog("Failed to find layer with ID \(id). Adding layer on top.")
                    mglStyle.addLayer(newLayer)
                }
            case .above(.all):
                mglStyle.addLayer(newLayer)
            case let .below(.layer(layerId: id)):
                if let layer = mglStyle.layer(withIdentifier: id) {
                    mglStyle.insertLayer(newLayer, below: layer)
                } else {
                    NSLog("Failed to find layer with ID \(id). Adding layer on top.")
                    mglStyle.addLayer(newLayer)
                }
            case .below(.all):
                mglStyle.insertLayer(newLayer, at: 0)
            case .below(.symbols):
                if let firstSymbolLayer {
                    mglStyle.insertLayer(newLayer, below: firstSymbolLayer)
                } else {
                    mglStyle.addLayer(newLayer)
                }
            }
            managedLayers.append(newLayer)
        }
    }
}
