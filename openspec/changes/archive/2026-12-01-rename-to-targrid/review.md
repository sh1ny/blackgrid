# Review

## Metadata

- **Round:** 7. This round checks only round-6 Required Change 9 (making the D6 plan executable). Earlier findings were checked only to confirm they have not regressed.
- **Prior round:** round 6 gave APPROVE_WITH_CHANGES with one new item, Required Change 9 (round-6 M1).
- **Author response:** the round-6 Rebuttals entry for M1 / Required Change 9. The author kept the plan's `acquireInputs` signature unchanged and used the existing `http.runWithClient` zone seam instead of the optional `http.Client` parameter in step 9.4.
- **Reviewer:** a fresh-context Claude session (Opus 5.5). It worked read-only.
- **What I read:**
  - `tasks.md:3-5,38-39,103-106` and `review.md` (round 6, including its Rebuttals).
  - `specs/item-icons/spec.md` and `specs/prepared-map-packs/spec.md`.
  - `design.md:75-96` (D6 and the decision summary).
  - `tool/maps/pack.dart:771-926` and `tool/maps/prepare.dart:300-358`.
  - `test/data/item_icon_client_test.dart:1-103` and the imports of `test/maps/map_preparation_test.dart`.
  - `pubspec.yaml:18` and the `http` entry in `pubspec.lock:317-324`.
- **Not done:** I ran no commands, tests, builds, analysis, Git commands, network requests or game interaction. The tools here only reach the worktree, so I could not read the `http` 1.6.0 source in the pub cache. The behaviour of `runWithClient` comes from the package's public API documentation, not from reading the resolved source.

## Findings

### Critical (blocking)

None.

### Moderate

None new. Round-6 M1 is resolved; the details are under "Required Change 9 verification" below.

### Required Change 9 verification

Required Change 9 allowed either a new task 1.8 or an expanded bullet at `tasks.md:106`. The author expanded the bullet, which is allowed. Each step:

1. **Icon default:** `tasks.md:106` says "Set the default icon header to `Targrid/0.1.0`." Satisfied.
2. **Icon test without an override:** `tasks.md:106` says "test the actual GET, header and `If-None-Match` without an override." The row at `:38` is named "sends the Targrid User-Agent, GET, and If-None-Match" and is `red`. This replaces the current `userAgent: 'Blackgrid/9.9.9'` injection at `item_icon_client_test.dart:96,101`. Production builds the client without an override (`app_services.dart:354`, round 6), so testing the default constructor still covers the scenario "the installed app requests". Satisfied.
3. **One shared map constant:** `tasks.md:106` says "Share `Targrid/1 independent offline map preparation` between acquisition and artwork refresh." The row at `:39` adds "artwork refresh uses the same constant". The two inline literals at `pack.dart:783` and `prepare.dart:321` remain the targets. `prepare.dart` already imports `pack.dart`, so the bullet's slightly looser wording ("share" rather than "one top-level constant in `pack.dart`") leads to the same result. Satisfied.
4. **Seam (replaced with an equivalent).** Step 9.4 asked for an optional `http.Client` parameter. The plan uses `http.runWithClient` instead, and I accept that:
   - `pubspec.yaml:18` pins `http: 1.6.0`. `runWithClient` has been public API since 0.13.6/1.0, and the `http.Client()` factory resolves to the zone-scoped factory when one is set.
   - `acquireInputs` creates its client with exactly that factory (`pack.dart:776`). Inside `runWithClient`, production code therefore receives the test's fake with no code change.
   - Step 9.4's ownership rule ("must not close a client the caller injected") is no longer relevant. The factory gives acquisition a fresh fake that it owns and closes in `finally` (`pack.dart:923-924`) as it does today. Nothing outlives the call. This removes the ownership case the parameter would have added, and it adds no public API.
   - Async continuations inherit the zone, so the first `client.get` (`pack.dart:780`) runs on the fake. `map_preparation_test.dart` uses `package:test` (`:6`), not `testWidgets`, so no FakeAsync zone stops the real `Directory` I/O in `acquireInputs` from completing.
5. **Acquisition test:**
   - The test runs on a fresh temp root.
   - The fake records the first request and returns a non-200 response.
   - The normal `HttpException` path runs (`pack.dart:787-791`) before any locked-source validation or write (`:794-798`).
   - The test asserts the URL, the User-Agent and the unchanged `Accept`, with no network call.

   This also adopts round-6 Suggestion 1. Satisfied.
6. **Verification:** the bullet waits for the gaming check before `pr.validate`, and hosted `maps:check` must reproduce the pack byte for byte. No live-game or live-network test is planned (`tasks.md:5,103,106`). Satisfied.
7. **Row update:** `tasks.md:39` names the seam ("through `http.runWithClient`"). Satisfied.

### Spec deltas

- **`item-icons`:** this is an ADDED requirement with one scenario. `User-Agent: Targrid/0.1.0` matches D6 (`design.md:77`), and the requirement says the URL, conditional headers and cache behaviour stay the same. It agrees with row `:38`.
- **`prepared-map-packs`:** this is an ADDED requirement. Its scenario covers both acquisition and artwork refresh, and the requirement says source URLs, stored provenance, hashes and the offline reproducibility check do not change. It agrees with row `:39` and with the inspection of the refresh path accepted in round 6.
- **Conflicts:** neither delta conflicts with D1–D5 or with C4. The `blackgrid:calibration-v1` provenance (`pack.dart:865`) is still retained.

### Earlier required changes: still hold

1. **Required Changes 1–2:** the `settings-page` and `map-help` deltas differ from canonical only in the name.
2. **Required Change 3:** uninstall is checked after the whole process tree exits (`design.md:61`).
3. **Required Change 4:** the structural read-only `[Code]` check is unchanged.
4. **Required Changes 5–6:** the D5 refusal is scoped and the partial supersession of ADR 0026 is recorded.
5. **Required Change 7:** replaced by the owner-directed sequence, as accepted in round 5.
6. **Required Change 8:** applied (`tasks.md:103`).
7. **Required Change 9:** resolved in this round with the `runWithClient` seam.

### Suggestions

1. **Make the temp root a missing path.** Point the test at a path *inside* the system temp directory that does not exist yet. `acquireInputs` throws `FormatException` if the root already exists (`pack.dart:772-774`), and that would hide the HTTP assertion.
2. **Check that the fake was used.** Assert that the fake saw exactly one request, and that the `HttpException` came from the fake's status code. If a later refactor stops using the `http.Client()` factory (for example by building an `IOClient` directly), this makes the test fail loudly instead of quietly reaching the network.
3. **Keep an override case.** Round-6 Suggestion 2 is still open: keep one icon test that checks an overridden `userAgent` is passed through unchanged, alongside the default case.
4. **Round-5 leftovers:** Suggestions 1, 2, 4 and 5 are still open.

## Verdict

VERDICT: APPROVE

## Required Changes

None new. Required Changes 1–6, 8 and 9 are applied and still hold. Required Change 7 was replaced by the owner-directed sequence, as accepted in round 5. Required Change 9 uses the `http.runWithClient` seam instead of a new `acquireInputs` parameter. That meets the purpose of step 9.4 (an isolated, injectable fake) without changing production ownership or API.

CHANGES_APPLIED: n/a

## Rebuttals

- **Round 6 M1 / Required Change 9:** accepted. Using `http.runWithClient` in place of the optional `http.Client` parameter is a sound alternative:
  - It reaches the same production construction point (`pack.dart:776`).
  - Acquisition owns and closes a fresh fake, so the injected-client ownership case does not arise.
  - Every other step of Required Change 9 appears in `tasks.md:38-39,106`.
- **Round 5 M1 / Required Change 8:** fixed (`tasks.md:103`, `design.md:180`). No regression.
- **Round 4 M2 / Required Change 7:** the owner's rebuttal (`msg_76221d8c76e0`) still stands, and the reviewer still accepts it.
- **Rounds 2 and 4 Moderate findings:** fixed. No regression.
- **Original proposal (keep the Blackgrid token):** overruled by the owner (*"Change to Targrid"*). D6 records this, and the reviewer does not reopen it.