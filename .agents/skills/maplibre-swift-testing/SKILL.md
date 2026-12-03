---
name: maplibre-swift-testing
description: Specifies focused Swift tests with real subjects, controlled collaborators, and explicit observations. Use when designing unit coverage, reviewing test boundaries, or testing deferred callbacks and events.
---

# MapLibre Swift testing

## Review trusted tests

Modify only tests related to the behavior you add.

- Before writing tests, review `Tests/MapLibreSwiftUITests/Coordinators/CameraUpdateGateTests.swift` for setup verification, phase comments, parameterization, and synchronous negative assertions.
- Before adding spies, review `Tests/MapLibreSwiftUITests/Support/Spy/UpdateCountSpy.swift` for shared event observations through `AsyncStream`.
- Before adding arrange fixtures, review `Tests/MapLibreSwiftUITests/Support/Mocks/MapViewCoordinator+Arrange.swift` for reusable setup with injected collaborators and default inputs.
- Use the reference patterns where contracts match without copying feature-specific cases or helper names.

## Specify the behavior

Record each test's contract, input, real subject, collaborators, observation, and plausible defect in a behavior table.
Keep overlap with retained coverage only when it protects a distinct failure or boundary.
Test the real subject and mock its collaborators.
Test each behavior at the layer that owns it.
A forwarding test uses protocol collaborators and checks routing rather than repeating native setter assertions.
Use multiple real units together only when their shared contract needs distinct coverage.

Keep tests of supported behavior separate from defensive checks for hypothetical future regressions.
Put those defensive checks only in files named `*DefensiveTests.swift`.
State each hypothetical scenario and its assumption in the test description so reviewers need not infer how it could occur.
Avoid cases that only show standard Swift behavior, task scheduling, reference counting, or a mock's configured answer.

## Opinionated formatting and isolated test units

- Always put the detailed scenario and expected behavior in `@Test("Description")`.
- Keep the function name minimal and concise.
- Always write the smallest test that proves one behavior.
- Prefer 100 simple unit tests over 10 broad tests that require the reader to track many behaviors.
- Split independent behaviors into separate tests.
- Keep a required event sequence together when it proves one behavior.
- Separate tests by responsibility.
- Keep camera, proxy, and lifecycle tests in separate files when they protect distinct contracts.
- Use blank lines and short phase comments in multi-part tests to explain the progression.
- Parameterize cases only when their entry point, contract, setup, and observations match.
- Prefer fully `Sendable` arguments and construct SDK objects inside the test.
- Avoid factories, wrappers, or unsafe conformances added solely for parameterization.
- Name the domain setting and use named flags when a Boolean's meaning is unclear.

## Observe a defined boundary

- Match relevant arguments and collaborator identity.
- Use nondefault values when they cover nonstandard control flow.
- Keep additional call counts only when they detect distinct unwanted work.
- Verify setup effects before asserting that a later operation adds or skips work.
- Reset verification history between phases when that makes the next observation clearer.

## Await events through a shared spy

Prefer shared `AsyncStream` spies over callback-based waiters to await specific events.
Keep the stream and continuation inside the spy.
Capture callbacks only when their delivery behavior is part of the contract under test.
Expose synchronous state for observations that must not suspend.
Use one consumer and distinguish the next event from the current recorded state.

- Check for races and work that can execute after the test returns.
- For negative assertions, await a separate completion boundary, then inspect recorded state.
  Never await the event that must not occur.
- For typed events, retain relevant payloads rather than defining equality that ignores them.
- Use explicit observations instead of polling, sleeps, task-completion helpers, or guessed `Task.yield()` counts.
- A timeout limits failure duration. It does not prove that an event occurred.

## Keep `Support/` proportional

- Reuse `Support/` before adding helpers.
- Add cleanup when a resource can affect another test or its contract requires release.
- Optional loose test tasks do not justify experimental compiler features or elaborate cleanup.
- Use shared test-plan timeouts.
- Check supported toolchains before adding a helper or timeout trait.

## Organize tests and support

Unit-test paths below are relative to `Tests/<TargetName>Tests`.

- **Tests:** Execute the real subject and assert its behavior. Use folders that match `Sources`, such as `Coordinators`.
- **Mocks:** Replace protocol collaborators with configured responses and verifiable calls. Put handwritten mocks in `Support/Mocks`.
- **Arrange fixtures:** Construct reusable test inputs and subjects. Put them in `Support/Mocks`.
- **Spies:** Record calls, values, or events for tests to inspect or await. Put them in `Support/Spy`.
- **Hosted map tests:** Verify broad native-map behavior or rendering. Put them in `SnapshotTests/Tests` at the repository root.
- Configure generated Mockable mocks in the tests.
- Keep their protocol declarations with production code instead of copying generated mocks into `Support/Mocks`.
- Keep behavior assertions in test files and name spies after the effects they record.
- Use Swift Testing for new tests and retain unrelated XCTest tests.
- Use the awaited `assertView` helper for view snapshots and read the snapshot workflow for the supported simulator.
