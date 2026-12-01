@testable import MapLibreSwiftUI

enum MapLifecycleEvent: Sendable {
    // TODO: Add other lifecycle events as needed
    case cameraCoordinatorIdle
    case mapIdleObserver
    case proxyUpdated(MapViewProxy)

    enum Kind: Equatable, Sendable {
        case cameraCoordinatorIdle
        case mapIdleObserver
        case proxyUpdated
    }

    var kind: Kind {
        switch self {
        case .cameraCoordinatorIdle:
            .cameraCoordinatorIdle
        case .mapIdleObserver:
            .mapIdleObserver
        case .proxyUpdated:
            .proxyUpdated
        }
    }
}

@MainActor
final class MapEventForwardingSpy {
    private(set) var events: [MapLifecycleEvent] = []

    func record(_ event: MapLifecycleEvent) {
        events.append(event)
    }
}
