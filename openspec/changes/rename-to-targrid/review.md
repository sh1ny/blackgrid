I've read the round 2 review, the change artifacts, both new deltas, the canonical specs, `AGENTS.md` and `gates.yml`. Here is the completed review.

# Review

## Metadata

- **Round:** 3
- **Prior round:** APPROVE_WITH_CHANGES (round 2). It had three Moderate findings: no deltas for the two canonical requirements that still say Blackgrid; the uninstall postcondition was checked before Inno's uninstall clone finished; and nothing structurally enforced read-only installer code.
- **Reviewer:** cross-model Claude CLI
- **Reviewed:**
  - **Change artifacts:** `openspec/changes/rename-to-targrid/{review.md,design.md,proposal.md}`; deltas `specs/{map-help,settings-page,continuous-integration,release-packaging}/spec.md`; the list of all eleven delta directories.
  - **Canonical specs:** `openspec/specs/map-help/spec.md:23-32`, `openspec/specs/settings-page/spec.md:195-200`, `openspec/specs/continuous-integration/spec.md:38-55,79-104`.
  - **Source and rules:** `.github/workflows/gates.yml` (step order and shells), `AGENTS.md:31-35`.
  - **External references:** the three URLs in the author's rebuttal. I did not fetch them. I judged them on their cited content and what I already know of PowerShell `Start-Process -Wait` and Inno's uninstall clone.
  - **Template:** `openspec/schemas/specwright/templates/review.md`.
  - Nothing was built, run or analysed. No game was inspected. This round checked only the round 2 Required Changes and their adjacent consistency.

## Findings

### Critical (blocking)

None.

### Moderate

None open. Round 2 status:

| Round 2 item | Status |
|---|---|
| M1 / RC1: `settings-page` delta | Fixed. `specs/settings-page/spec.md:5-10` is the canonical "Replay recovery is explicit" requirement (`openspec/specs/settings-page/spec.md:195-200`) word for word, with only the two "Blackgrid" changed to "Targrid". |
| M1 / RC2: `map-help` delta | Fixed. `specs/map-help/spec.md:5-14` matches `openspec/specs/map-help/spec.md:23-32` word for word, with only the two requirement occurrences and the "No promise of live capture" occurrence changed. Both headings match their canonical names exactly, so the MODIFIED blocks will apply on archive. |
| M2 / RC3: uninstall postcondition | Resolved by the evidence-backed alternative, not the fixed polling interval in RC3. See Rebuttals. D4 (`design.md:61`), the Resource Bounds "Hosted probe" row (`design.md:152`) and the CI scenario (`specs/continuous-integration/spec.md:15`) all say the same thing: wait for the uninstaller's whole process tree, require exit 0, then fail and name any remaining install directory or uninstall file. |
| M3 / RC4: structural read-only `[Code]` | Fixed. "Installer cannot add a deletion hook" (`specs/release-packaging/spec.md:39-41`) now requires that `[Code]` defines only `PrepareToInstall` and calls none of the twelve listed routines, including both wildcard families. The new failure scenario "Installer code gains a side effect" (`:43-45`) fails the test, naming the call, when a forbidden routine **or another installer event** is added. That covers both the call mutation and the event mutation. It agrees with D2's "only script hook" (`design.md:45`) and the delta's "only a read-only pre-install destination guard" (`:21`). |

**Adjacent consistency:**

- **Capabilities list:** The Modified Capabilities list (`proposal.md:23-33`) has eleven entries, including the new `map-help` and `settings-page`. They match the eleven delta directories one for one. There is no listed capability without a delta and no delta without a listed capability.
- **CI order:** The MODIFIED "CI runs the gates in order and stops at the first failure" (`specs/continuous-integration/spec.md:35-56`) keeps the canonical order (`openspec/specs/continuous-integration/spec.md:39`) and the wording of every existing scenario. It only appends the installer probe as the last step and adds "The installer probe fails" (no upload).
  - This matches the T1 diagram (Packaging → Hosted installer probe → publish, `design.md:99-103`), D4 ("After `Package`"), the Flow & State Gaps placement before upload (`design.md:161`) and the live step sequence (`gates.yml:102-116`: Package → Digest → Upload). The probe goes between Package and Digest.
  - The MODIFIED "Qualification skips are audited…" block differs from canonical only in `blackgrid.exe` → `targrid.exe` (`:71` vs canonical `:92`).
- **Suggestion 5 from round 2 is resolved** by the CI order delta above.

### Suggestions

1. **Name the shell for the uninstall wait in D4.** The other script steps in `gates.yml` already use `shell: pwsh` (`:50,68,93`). The "waits for descendants" guarantee is documented for `Start-Process -Wait`; under the default `bash` shell it does not apply. Say in D4 that the probe step runs under `pwsh` and reads the exit code from `-PassThru`'s `ExitCode`. Then a later edit to the step cannot quietly fall back to `Wait-Process` or `cmd /c start /wait`, which wait only for the first process.
2. **Consider an allowlist for `[Code]` calls instead of the denylist.** The twelve routines are what round 2 asked for, and they meet the requirement. However, Inno has other side-effecting calls that are not listed: `ExecAsOriginalUser`, `ShellExecAsOriginalUser`, `SaveStringsToFile` / `SaveStringsToUTF8File`, `SetIniString` / `DeleteIniEntry` / `DeleteIniSection`, `CreateShellLink`, `RegisterServer` / `UnregisterServer`, `ExtractTemporaryFile`. An allowlist of the calls the guard actually needs (path normalisation, `FileExists`, `DirExists`, `ExpandConstant`, `GetShortName`, string comparison) would close this class of gap. This can be a test-implementation choice during apply; it needs no further design review.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. Add `specs/settings-page/spec.md` with a MODIFIED "Replay recovery is explicit" requirement, with "closing Blackgrid" changed to "closing Targrid" in the requirement and the scenario, and no other text changed.
2. Add `specs/map-help/spec.md` with a MODIFIED "Help explains how the player's position reaches the map" requirement, with both requirement occurrences and the "No promise of live capture" occurrence changed to Targrid, and no other text changed.
3. Make the uninstall postcondition reliable in D4, the Resource Bounds "Hosted probe" row and the CI scenario "An allowed destination installs and uninstalls Targrid". Met by the accepted alternative: wait for the whole process tree with `Start-Process -Wait`, require exit 0, then fail and name any remaining install directory or uninstall file. A ten-minute step timeout serves only as a hang guard.
4. Extend "Installer cannot add a deletion hook" so that `[Code]` defines only `PrepareToInstall` and calls none of the named routines, and add "Installer code gains a side effect", which fails naming the call or event.

CHANGES_APPLIED: yes

## Rebuttals

- **Round 2 M2 (uninstall checked before Inno's clone finishes):** Rebutted by the author: synchronise on the process tree rather than polling with a fixed bound. **Accepted by reviewer.** Reasons:
  - `Start-Process -Wait` is documented to wait for the started process and all its descendants, unlike `Wait-Process`.
  - The cited pinned Inno 7.1.1 `Setup.Uninstall.pas` starts the clone with `CreateProcess` flags 0, so it does not break away and stays a descendant that `-Wait` tracks.
  - Inno documents that the clone deletes the original uninstaller only after the first process exits. That deletion happens inside the clone's lifetime, so it has finished when `-Wait` returns.
  - Checking the postcondition after the whole tree exits therefore observes the final state without depending on elapsed time. If a descendant escaped tracking, the gate would fail by naming the leftover file. It would not pass with a real leftover, so the failure is fail-safe, not a hidden defect.
  - A ten-minute step timeout that only guards against hangs, with no elapsed-time assertion or polling, follows the project's rule against waits based on real time (`AGENTS.md:31-35`). The rule the author cites requires waiting on the completion event, and this design does that. RC3's fixed polling interval would have broken that rule.
- **Round 2 M1:** Fixed (`specs/settings-page/spec.md:5-10`, `specs/map-help/spec.md:5-14`).
- **Round 2 M3:** Fixed (`specs/release-packaging/spec.md:39-45`).