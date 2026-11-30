# Review

## Metadata

- **Round:** 5. This round checks only Required Changes 5–7 from round 4. It also confirms that Required Changes 1–4 have not regressed.
- **Prior round:** round 4 gave APPROVE_WITH_CHANGES, with `CHANGES_APPLIED: no` and three text-only changes (5–7). Round 4 accepted D1–D4 and found that the D5 refusal itself was correct. Its open points were:
  - M1: the scenario claimed more than the guard enforces.
  - M2: the tasks conflicted with the no-local-runs rule.
  - M3: the design did not record the ADR 0026 supersession.
- **Owner input since round 4:** Orca message `msg_76221d8c76e0`, as the user relayed it: *"Gaming rules still apply: wait, and don't bypass pre-push validation."* This replaces round 4's remedy for M2. Round 4 proposed hosted runs first with no local runs before pushing. That would have bypassed `pr.validate` (`openspec/specwright.yaml:59`).
- **Reviewer:** a fresh-context Claude session (Opus 5.5), started by the user. It worked read-only.
- **What I read:**
  - `design.md`: D5 `:67-73`, Failure & Visibility `:153`, Flow & State Gaps `:165-172`, ADRs `:192-196`.
  - The spec deltas `specs/release-publishing/spec.md` and `specs/continuous-integration/spec.md`.
  - `tasks.md`: the preamble `:5`, tasks 1.1–1.7 and the Workflow follow-up `:99-103`.
  - `openspec/specwright.yaml`, `docs/adr/0054…md:5`, `openspec/architecture.md:85-86,196,218-219,247`, `mise.toml:11-17`, and `test/tool/ci/release_workflow_scripts_test.dart:1,177-179`.
- **Not done:** I ran no commands, analysis, tests, builds, Git commands, installer or game interaction. Everything was judged from the working tree.

## Findings

### Critical (blocking)

None.

### Moderate

**M1 (round 5). The pre-push wait does not cover the archive push.**

- The Workflow follow-up (`tasks.md:101`) says to wait for the gaming check and run `mise run analyze && mise run test` "before the initial push and any code fix push".
- `pr.validate` applies to *every* push (`specwright.yaml:56-59`). The follow-up then pushes the archive commit (`tasks.md:103`), and that push falls outside the wording.
- The archive push comes after the hosted run turns green, possibly hours later. The owner may be gaming again by then. As written, the plan neither says to wait again nor to validate that push.
- It is a gap in the wording, not an explicit bypass. The owner's instruction rules out either reading, though, so the fix is one clause (Required Change 8).

### Round-4 required changes: verification

**Required 5 (scope the D5 refusal): implemented.**

- **Scenario:** `specs/release-publishing/spec.md:59-61` now reads "a manual run from `main` names a pre-rename tag…". It fails "before any tool from the tag's `mise.toml` is installed", names the tag, and leaves prior publications unchanged. This matches what the guard enforces (`gates.yml:39-49`, from `main` via preflight).
- **D5 (`design.md:69`):**
  - It opens with "This workflow admits only tagged checkouts…".
  - It records where old tag pushes get their workflow: "A pushed tag runs the workflow from its tagged commit; this change cannot alter that workflow on pre-rename commits."
  - It states the remaining protection: "The old preflight still refuses already published releases."
  - It adds the operating rule: "Do not delete, recreate or re-push pre-rename tags. This change adds no backfill path or tag-protection rule."
- **Flow & State Gaps:** `design.md:172` repeats the fact and says the repository's tag protections are unchanged.
- **Extra:** a Release admission row was added to Failure & Visibility (`design.md:153`). This adopts round-4 Suggestion 2.
- **No new policy:**
  - There is no new tag, ruleset, backfill or retag.
  - The `release.enabled: false` and "Tags are never moved, deleted or forced" settings are untouched (`specwright.yaml:131-135`).
  - `pubspec.yaml` stays at 0.10.0 with no new changelog section (`tasks.md:97`).
- **Residual (not blocking):** the requirement body at `spec.md:29` ("the run SHALL refuse … unless … `pubspec.yaml` names `targrid`") is not itself limited to the current workflow. The scoped scenario and D5 make the limit explicit, and an archived requirement describes the current workflow. So I accept it as written.

**Required 6 (record the ADR 0026 supersession): implemented, and the sources agree.**

- `design.md:195`: "It partly supersedes ADR 0026's release admission and upload placement: the current workflow refuses pre-rename tags and requires the hosted installer probe before upload."
- This agrees with:
  - ADR 0054's header (`0054…md:5`): "release admission and placement of the guarded upload only".
  - The index row for 0054 (`architecture.md:247`): "0003, 0025 and 0026 (partly)".
  - The 0026 row summary (`architecture.md:219`): "ADR-0054 restricts release admission to Targrid tags and requires the installer probe before upload."
- Listing 0026 as "In force" at `design.md:194` is still correct, because the supersession is partial.

**Required 7 (sequence verification for no local runs): corrected rather than implemented as written. The correction is accepted.**

Round 4's remedy ("Before pushing, run only read-only checks… The PR's hosted `ci` job is the first and binding run") would have skipped `pr.validate`, and the owner has refused that. The new order meets both constraints:

1. **While the owner is gaming,** run only light checks: formatting, `openspec validate`, script parsing and read-only review (`tasks.md:101`). The preamble forbids local tests, builds and analysis in that period (`tasks.md:5`). None of the light checks is a test, build or analysis run, and none needs the game.
2. **Once the gaming check clears,** the exact configured `mise run analyze && mise run test` must pass before the initial push and before any code fix push. The plan says "do not replace or bypass it" (`tasks.md:5`, `:101`), and `design.md:171` agrees.
3. **Each task points at the right check:**
   - 1.2 and 1.3: the offline gate after gaming clears, and again on hosted CI.
   - 1.4 and 1.6: ordinary tests in pre-push validation, and qualification-tagged release scripts in hosted CI.
   - 1.5: a syntax check only, with the compiled probe run on hosted CI.
   - 1.7: the check runs locally only when local runs are allowed; otherwise hosted CI covers it.
   - No task now asks for a local run during gaming, or for skipping validation.
4. **Hosted evidence is still required before archive and readiness.** That covers the Cyrillic-path self-check, the release workflow scripts and the compiled installer probe (`tasks.md:102`). The plan says "No hosted-only probe, native build or qualification run is needed locally" (`tasks.md:101`). The hosted gates stay unconditional: `ci.yml` calls `gates.yml` unconditionally, and `workflow_test.dart` pins the conditional set to {guard, verify-tag, sums, upload}.

**Accepted alternative:** wait for the gaming check to clear, then run local `pr.validate` before every push. The hosted Windows run stays the binding evidence for qualification and installer behaviour before archive and merge readiness. This replaces round 4's hosted-first order.

**Correction to round-4 evidence:**

- Round 4 M2 said the D5 guard tests "run only inside `mise run test`". That is wrong.
- `release_workflow_scripts_test.dart:1` is `@Tags(['qualification'])`, and `mise run test` excludes that tag (`mise.toml:11`).
- The guard tests therefore run only in hosted `ci:qualification`. Task 1.4 and `tasks.md:102` describe this correctly.
- As a result, local pre-push validation does not exercise the D5 guard. Hosted CI is the only place it runs, and the plan already requires that run before archive.

### Required Changes 1–4: still hold

1. **`settings-page` delta:** unchanged canonical text with the name swapped (`specs/settings-page/spec.md:5-10`).
2. **`map-help` delta:** differs from canonical only in the three name occurrences (`specs/map-help/spec.md:5-14`).
3. **Uninstall checked after the whole process tree exits:**
   - D4 at `design.md:61`.
   - The Hosted probe row at `design.md:162`.
   - The CI scenario at `specs/continuous-integration/spec.md:15`.
4. **Structural read-only `[Code]`:** unchanged at `specs/release-packaging/spec.md:39-45`.

### Suggestions

1. **Guard tests:** round-4 Suggestion 1 is still open. Add a Blackgrid tree that also lacks the release tasks, and check it reports "predates Targrid". Also add an LF pubspec and a tree with no pubspec. The test-map row at `tasks.md:77` covers neither.
2. **Hosted-only rows:** mark the hosted-only rows in the test map (the `verify_installer.ps1` rows, the `release_workflow_scripts_test.dart` rows and the Cyrillic self-check). Then nobody expects `pr.validate` to cover them.
3. **Merge wording:** `tasks.md:103` says "Report ready to the owner without merging", but `specwright.yaml:91` sets `merge: agent`, under which watch merges once the PR is ready. Make sure watch runs in a mode that stops at ready, or record this as a per-change owner override.
4. **Index status column:** optional. The architecture index status column for 0025 and 0026 (`:218-219`) says "—", while 0023 uses "(partly superseded by 0039)". The summary text already mentions ADR 0054, so the sources do agree. This is only about following the convention.
5. **D4 wording:** round-4 Suggestion 4 is partly done. D4 now names `Start-Process -Wait`, and task 1.5 names `pwsh` and `-PassThru`. D4 itself could name them too.

Round-4 Suggestion 3 (CI delta order) is resolved: `specs/continuous-integration/spec.md:36` now includes `mise run maps:check`.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Required Changes 1–4 (rounds 2–3): applied, and they still hold (see above).
Required Changes 5–6 (round 4): applied and verified.
Required Change 7 (round 4): replaced by the owner-directed sequence, which is accepted (see Rebuttals).

New in round 5:

8. **Apply the pre-push wait to every push (round-5 M1).** In `tasks.md` Workflow follow-up (`:101`), replace "Before the initial push and any code fix push" with "Before every push, including the initial, fix and archive pushes". Make the matching edit in `design.md:171` if it needs to be explicit there.

CHANGES_APPLIED: yes

## Rebuttals

- **Round 4 M2 / Required Change 7 (run hosted CI first, with no local runs before pushing):** rebutted by the owner (`msg_76221d8c76e0`, *"Gaming rules still apply: wait, and don't bypass pre-push validation."*). **The reviewer accepts this.** The sequence described above (wait for gaming to clear, run `mise run analyze && mise run test` before pushing, require hosted qualification and installer evidence before archive and readiness) meets both the gaming restriction and `pr.validate`. Round 4's evidence that the guard tests run in `mise run test` is withdrawn: they are qualification-tagged and run only on hosted CI.
- **Round 4 M1 and M3:** fixed (`specs/release-publishing/spec.md:59-61`, `design.md:69,153,172,195`).
- **Round 2 M2 (the uninstall clone):** the process-tree wait, accepted in round 3, still stands.
- **Round 2 M1 and M3:** fixed and confirmed again in this round.
- **Round 5 M1 / Required Change 8:** `tasks.md:101` and `design.md:171` now require the gaming check and configured validation before every push, explicitly including the archive push.