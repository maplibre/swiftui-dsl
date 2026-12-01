import MapLibre

@MainActor
extension MLNMapViewRepresentable {
    var cameraPitchRange: CameraPitchRange {
        if minimumPitch == 0 && maximumPitch > 59.9 {
            .free
        } else if minimumPitch == maximumPitch {
            .fixed(minimumPitch)
        } else {
            .freeWithinRange(minimum: minimumPitch, maximum: maximumPitch)
        }
    }
}
