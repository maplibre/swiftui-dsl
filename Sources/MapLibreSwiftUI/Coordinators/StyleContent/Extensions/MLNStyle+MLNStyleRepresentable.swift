import MapLibre
import MapLibreSwiftDSL

extension MLNStyle: MLNStyleRepresentable {
    func makeLayer(from definition: StyleLayerDefinition) -> MLNStyleLayer {
        definition.makeStyleLayer(style: self)
            .makeMLNStyleLayer()
    }
}
