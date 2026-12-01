import MapLibre
import MapLibreSwiftDSL

/// A native source owned by the DSL
struct ManagedSource {
    /// The native instance whose identity defines ownership within a style.
    let native: MLNSource

    /// The captured ``ShapeSource`` declaration
    /// used to detect changes across refreshes.
    ///
    /// Present for all ``ShapeSource`` data and option configurations.
    /// Nil for custom ``Source`` conformers, even when they create an ``MLNShapeSource``.
    /// Custom conformers require native source replacement on refresh.
    let declaration: ShapeSource?
}
