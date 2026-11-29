@testable import MapLibreSwiftUI

enum MapLifecycleEvent: Sendable {
    // TODO: Add other lifecycle events as needed
    case cameraCoordinatorIdle
    case mapIdleObserver
    case proxyUpdated(MapViewProxy)
    case cameraCoordinatorRegionChange

    enum Kind: Equatable, Sendable {
        case cameraCoordinatorIdle
        case mapIdleObserver
        case proxyUpdated
        case cameraCoordinatorRegionChange
    }

    var kind: Kind {
        switch self {
        case .cameraCoordinatorIdle:
            .cameraCoordinatorIdle
        case .mapIdleObserver:
            .mapIdleObserver
        case .proxyUpdated:
            .proxyUpdated
        case .cameraCoordinatorRegionChange:
            .cameraCoordinatorRegionChange
        }
    }
}

@MainActor
final class MapEventForwardingSpy {
    private let calls = AsyncStream.makeStream(of: MapLifecycleEvent.self)
    private(set) var events: [MapLifecycleEvent] = []

    var currentEvent: MapLifecycleEvent? {
        get async {
            var iterator = calls.stream.makeAsyncIterator()
            return await iterator.next()
        }
    }

    func record(_ event: MapLifecycleEvent) {
        events.append(event)
        calls.continuation.yield(event)
    }
}
