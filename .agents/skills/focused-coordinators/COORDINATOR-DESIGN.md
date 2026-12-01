# Coordinator design

## Choose one responsibility

Group state and decisions that serve one behavior.
Leave unrelated responsibilities with their existing owners.
For new behavior, define the required events, state transitions, and effects before implementation.
For an extraction, preserve existing behavior unless the task requests a behavior change.

Keep stored state with the decisions that use it.
When extracting behavior, transfer that state from its previous owner.
Give each value one owner.
If a snapshot tracks a requested, scheduled, or completed value, state which meaning it has.

## Access MapLibre through its protocol

Use `MLNMapViewRepresentable` for native map access in focused coordinators and their collaborators.
Expose raw MapLibre properties and methods through this protocol as needed.
Preserve their native names, types, and signatures.
For example, expose `style: MLNStyle?` rather than adding a `hasStyle` wrapper property.

Keep `extension MLNMapView: MLNMapViewRepresentable {}` empty.
The existing native API must satisfy the protocol requirements directly.
Do not use `MLNMapView` directly in focused coordinators or their collaborators.
Do not subclass, override, or overload native APIs to satisfy the protocol.
Put shared map operations in extensions of `MLNMapViewRepresentable`.

## Give each coordinator a protocol

Define a protocol for each focused coordinator.
Inject the coordinator through that protocol so callers can route events without depending on its implementation.
Use `CameraCoordinating` in `Sources/MapLibreSwiftUI/Coordinators/CameraCoordinator.swift` as the reference.
Follow the repository's conditional mock-generation convention.

Align protocol methods and parameters directly with `MapViewCoordinator` event terminology.
Expose domain events and requests rather than internal collaborator controls.
For example, `mapHasIdled()` lets the camera coordinator decide how to release pending work.

Keep `MapViewCoordinator` limited to forwarding events, current view inputs, and callback results.
Keep feature orchestration in the focused coordinator.
Inject its collaborators through protocols in the initializer.
Use the narrowest visibility the API permits.
Keep UI and native-map access on `@MainActor`.

## Scale with feature complexity

One feature coordinator can use several injected protocol collaborators.
Use as many as the feature's distinct behavior contracts require.
Collaborators can compute results, apply changes, or control execution.
Give each collaborator a focused contract and ownership of its state.
The coordinator combines their results and routes work between them.
Keep this orchestration behind the feature coordinator's protocol.

The camera feature shows this separation:

- `CameraCoordinator` interprets camera requests and map events and selects camera work.
- `CameraUpdateGating` defines acceptance, replacement, completion, and cancellation of pending work.
- `CameraUpdateGate` implements that contract and owns the pending task, continuation, and completion state.

Review `Sources/MapLibreSwiftUI/Coordinators/CameraUpdateGate.swift` alongside `CameraCoordinator.swift` before choosing similar boundaries.
The coordinator supplies the operation and completion policy without managing the gate's execution state.
A feature can add further protocol collaborators as more behaviors need separate ownership.
Each boundary must represent a distinct behavior, not an arbitrary division of methods.
Test each collaborator's contract with that collaborator real and its own dependencies controlled.

## Forward current inputs

A view can change before a deferred result arrives.
When the contract targets current state, resolve the destination inside the callback.
A captured binding can retain an earlier destination after a parent update.
Choose the callback capture policy from the resource contract.

Native delegate callbacks can receive concrete map objects.
Forward those objects through handlers that accept `MLNMapViewRepresentable`.
Use the same forwarding path in production and unit tests.
