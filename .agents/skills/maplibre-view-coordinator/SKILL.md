---
name: maplibre-view-coordinator
description: Designs focused Swift coordinators with clear state ownership and protocol collaborators. Use when creating coordinators, moving existing behavior into coordinators, introducing protocol collaborators, or reviewing coordinator boundaries.
---

# MapLibre view coordinator

Build one coordinator around one responsibility.
Use it for new behavior or to move existing behavior behind a focused boundary.
Specify its tests before adding test helpers or broad integration coverage.

## Start with the behavior

1. Read the requirements, relevant callers, state, callbacks, and available tests for the selected responsibility.
2. State the responsibility in one sentence.
3. List the events it accepts, the state it owns, and the effects it produces.
4. Assign each item an owner and record any ownership changes for existing behavior.
5. Identify the real subject under test for every proposed test.

Continue when each state value and effect has one owner.
Keep behavior outside the selected responsibility with its current owner.

## Part 1: Build the coordinator

Read [Coordinator design](COORDINATOR-DESIGN.md) before creating or changing a coordinator boundary.

1. Assign cohesive state and decisions to the focused coordinator and its collaborators.
2. Define a protocol for the coordinator.
3. Inject its collaborators through protocols.
4. Give callers methods that describe domain events or requested behavior.
5. Keep `MapViewCoordinator` limited to forwarding events, current view inputs, and callback results.
6. For new behavior, implement the specified contract through the coordinator.
7. For an extraction, preserve existing behavior unless the task requests a behavior change.

Complete this part when every internal behavior has one owner and callers forward inputs without duplicating state or decisions.

## Part 2: Specify the tests

Use [MapLibre Swift testing](../maplibre-swift-testing/SKILL.md) before writing or revising tests for the coordinator or its collaborators.
Complete this part when each behavior has an owning test layer and an observation that detects a plausible defect.

## Review and verification

- For code changes, run the affected tests, formatting, build, and relevant snapshot checks.
- For prose-only changes, validate links, frontmatter, prose, and examples without running application test suites.
- Restore developer-only manifest switches before committing.
- Report the checks run and any platform or manual checks that remain unverified.

Report the coordinator boundary and behavior table when they change.
Call out any exception to these rules with the concrete behavior that requires it.
