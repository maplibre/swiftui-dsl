#if MapLibreDeveloper
    import Mockable
#endif

/// Determines which idle event can complete a deferred camera update.
enum CameraUpdateCompletion: Equatable, Sendable {
    /// Requires an idle event after the update starts native camera movement.
    case idleAfterStart

    /// Requires completed execution and an idle event, in either order.
    case idleAndExecution
}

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
    ///   - completion: Which idle event can release the update.
    ///   - update: The camera update operation.
    @MainActor func run(
        unlock: Bool,
        completion: CameraUpdateCompletion,
        _ update: @escaping @MainActor () -> Void
    )

    /// Records map idle and opens the gate when the completion policy permits it.
    ///
    /// Queued native camera movement ignores idle until execution starts.
    /// Gesture feedback preserves idle until its binding write completes.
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
    private var pending: PendingUpdate?

    @MainActor
    private final class PendingUpdate {
        let completion: CameraUpdateCompletion
        var hasExecuted = false
        var hasIdled = false

        init(completion: CameraUpdateCompletion) {
            self.completion = completion
        }
    }

    var isClosed: Bool {
        task != nil
    }

    func run(
        unlock: Bool,
        completion: CameraUpdateCompletion,
        _ update: @escaping @MainActor () -> Void
    ) {
        guard unlock || !isClosed else {
            return
        }

        cancel()
        let pending = PendingUpdate(completion: completion)
        self.pending = pending
        task = Task {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume()
                    return
                }
                self.continuation = continuation
                update()
                pending.hasExecuted = true
                // An earlier idle can release this update only if the operation did not replace it.
                if self.pending === pending, pending.hasIdled {
                    finish()
                }
            }
        }
    }

    func finish() {
        guard let pending else { return }

        switch pending.completion {
        case .idleAfterStart:
            // Ignore idle until the queued camera operation starts.
            guard continuation != nil else { return }
        case .idleAndExecution:
            // Remember idle, but keep the gate closed until the binding write completes.
            pending.hasIdled = true
            guard pending.hasExecuted else { return }
        }

        // Release the suspended task and open the gate before returning to the map callback.
        continuation?.resume()
        continuation = nil
        self.pending = nil
        task = nil
    }

    func cancel() {
        task?.cancel()
        task = nil
        pending = nil
        continuation?.resume()
        continuation = nil
    }
}
