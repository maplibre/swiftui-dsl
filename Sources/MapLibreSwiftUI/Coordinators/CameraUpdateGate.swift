#if MapLibreDeveloper
    import Mockable
#endif

/// Tracks pending camera work so the coordinator can suppress camera feedback into the binding.
#if MapLibreDeveloper
    @Mockable
#endif
protocol CameraUpdateGating: AnyObject {
    /// Whether an update is queued or awaits map idle.
    @MainActor var isClosed: Bool { get }

    /// Schedules a camera update on the main actor.
    ///
    /// The gate closes immediately and stays closed until `finish()` or `cancel()` opens it.
    /// If the gate is closed, only an update with `unlock: true` can replace the pending work.
    ///
    /// - Parameters:
    ///   - unlock: Whether this update can replace pending work.
    ///   - update: The camera update operation.
    @MainActor func run(
        unlock: Bool,
        _ update: @escaping @MainActor () -> Void
    )

    /// Opens the gate if the current update has started.
    ///
    /// If the task has not started, this call leaves the gate closed and the camera operation will still execute.
    @MainActor func finish()

    /// Opens the gate and releases its pending task.
    ///
    /// If the task has not started, cancellation prevents the camera operation.
    /// Does not stop a camera animation that has already started.
    @MainActor func cancel()
}

/// Holds the camera feedback gate across deferred execution and the wait for map idle.
@MainActor
final class CameraUpdateGate: CameraUpdateGating {
    /// The pending task, or `nil` when the gate is open.
    private(set) var task: Task<Void, Never>?
    private var continuation: CheckedContinuation<Void, Never>?

    var isClosed: Bool {
        task != nil
    }

    func run(
        unlock: Bool,
        _ update: @escaping @MainActor () -> Void
    ) {
        guard unlock || !isClosed else {
            return
        }

        cancel()
        task = Task {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume()
                    return
                }
                self.continuation = continuation
                update()
            }
        }
    }

    func finish() {
        guard continuation != nil else { return }
        continuation?.resume()
        continuation = nil
        task = nil
    }

    func cancel() {
        task?.cancel()
        task = nil
        continuation?.resume()
        continuation = nil
    }
}
