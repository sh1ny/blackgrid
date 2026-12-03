Round 1's five required changes are applied in the current files. I'm now writing up the round 2 re-check.

# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 gave APPROVE_WITH_CHANGES. It had no Critical findings, five Moderate findings (M1 existing readers not cited, M2 no aggregate bound, M3 no isolate for the source codec, M4 whole-row reads, M5 no size evidence) and three Suggestions. CHANGES_APPLIED was no.
- **Reviewer:** cross-model CLI (Claude Code, claude-opus-5-5)
- **Reviewed:**
  - Change artifacts: `openspec/changes/harden-catalog-download/review.md` (round 1), `proposal.md`, `design.md`, `specs/catalog-authority/spec.md`
  - Specs and rules: `openspec/specs/catalog-authority/spec.md:130-143` (failure-message requirement); `openspec/schemas/specwright/schema.yaml:496-565` (design-review rules); `openspec/schemas/specwright/templates/review.md`
  - ADRs: ADR-0003 `:19`, ADR-0004 `:17`, ADR-0035 `:18-19`
  - Source: `lib/data/catalog_client.dart:40-131`, `lib/data/live_map_refresh.dart:80-183`, `lib/data/item_icon_client.dart:125-188`, `lib/data/database.dart:402-454,835-844`, `lib/application/selection_controller.dart:408-421`

  This run re-checks only the five round 1 Required Changes, as the schema requires.

## Findings

### Critical (blocking)

None.

### Moderate

None open. Each round 1 Moderate finding was re-checked against the current artifacts and the source:

**M1 (existing readers): resolved.**
- **Citations:** `## Context` now cites `LiveMapFetcher._fetchOne` (`live_map_refresh.dart:101-182`) and `ItemIconClient` (`item_icon_client.dart:133-186`). The crossing-chunk difference is stated correctly:
  - The live map reader tests `bytes.length + chunk.length > limit` before `add` (`live_map_refresh.dart:160-164`).
  - The icon reader checks `contentLength` first, then adds the chunk and tests the buffer afterwards (`item_icon_client.dart:169-179`).
  - The other responsibilities cited for each reader match the code: Last-Modified at `:129-131`, the stop future at `:121`, the remaining-bytes budget at `:139,156-158`, and the icon's cancel and timeout classification at `:144-147`.
- **D1:** D1 now has the structurally different rejected alternative "extract the shared reader from `LiveMapFetcher._fetchOne` and migrate it in this change", with its reason: it would couple this patch to the live map's aggregate, Last-Modified and cancellation policy. The Decision summary row includes it.
- **C4:** C4 is a deliberate gap with exactly one destination (`doc comment: lib/data/conditional_download.dart fetchConditionalBytes`).
- **No refactor promised:** The existing readers keep their own code. Round 1 asked for a later change named for migrating them. C4 instead names `add-runtime-map-art` as the next consumer of the new path and makes no promise to refactor them. That is acceptable: the reason for the split is recorded in D1, and the new path's crossing rule (reject before adding) matches the live map reader, not the icon reader.

**M2 (aggregate bound): resolved by option (b), with owner-approved bounds.**
- **Proposal:** proposal.md now says it "applies ADR-0035's per-response limit and ETag rules".
- **D1:** D1 rejects "a 32 MiB `items` cap plus 16 MiB … and ADR-0035's 64 MiB aggregate budget" and records that the owner chose tighter per-endpoint bounds without an aggregate counter. D1 is marked `Chosen by: user`.
- **Spec:** The delta requirement states the bounds once: 32 MiB for `items` and 4 MiB for each other endpoint, optional dictionaries included.
- **Resource Bounds:** The "One candidate" row gives 32 + 9 × 4 = 68 MiB per candidate and 204 MiB across three modes, and says there is no separate aggregate counter. Both figures are correct.
- **ADR scope:** C2 (destination ADR 0061) records the departure from ADR-0035's aggregate rule. The ADRs section leaves ADR-0035's live map rules unchanged.

**M3 (off-render source codec): resolved.**
- **D2:** D2 now says the source field is serialized and parsed in one-shot `Isolate.run` scopes, next to `_decodeCatalogOffRender` and `_encodeCatalogOffRender` (`database.dart:837-844`), and never on the UI isolate.
- **T3:** The T3 sequence routes both decoding and encoding through a codec isolate.
- **C5:** C5 carries this as an invariant with destination ADR 0061, consistent with ADR-0004 `:17`.

**M4 (column projection): resolved.**
- **D2:** D2 now describes the projection as a change. `loadCatalog` will select only the payload and the `commitCatalog` revision lookup only the row ID. It cites the current whole-row selects (`database.dart:410-412,426-432`) and the History caller (`selection_controller.dart:414-418`, call at `:415`).
- **C6:** C6 carries "normalized snapshot reads never select the source column" as an invariant with destination `doc comment: lib/data/database.dart loadCatalog`.

**M5 (size evidence): resolved.**
- **Measurements:** `## Context` records decoded sizes for all ten endpoints on all three routes. It also records the method and time: 2026-12-03 06:34 UTC, `Accept: application/json`, no redirects, decompressed stream chunk lengths summed. All 30 responses returned 200 with an ETag.
- **`items` result:** `items` is 17.1–17.4 MB in every mode. That is above 16 MiB (16,777,216 bytes), so a uniform 16 MiB cap would reject it. D1's first rejected alternative records exactly this.
- **Returned to the owner:** Bodies above half the cap required returning D1 to the owner, and that happened. The owner approved 32 MiB / 4 MiB with the measurements in hand (`Chosen by: user`).

**Round 1 Suggestions (dispositions):**
- **S-a:** Both oversize scenarios now say "the refresh reports invalid item data". This names the invalid-data category of the canonical requirement "A catalog failure message names its cause" (`openspec/specs/catalog-authority/spec.md:131,143`), which is enough to assert.
- **S-b:** Deferred to the forthcoming test map. It will include an offline loopback gzip server test and a v11 database upgrade test.
- **S-c:** Not adopted. Sibling cancellation remains out of scope. Under the new caps, the five siblings can waste at most 32 + 4 × 4 = 48 MiB before the refresh reports a required-dataset failure, which is bounded.

### Suggestions

**S-d. Record the remaining headroom on `tasks`.**
The measured `tasks` bodies are 2,122,415 bytes (`regular`) and 2,108,099 bytes (`pve`). Both are just above half of the 4 MiB cap (2,097,152 bytes), so the remaining headroom is about 1.98×. For `items` it is about 1.93×. The owner approved these bounds knowing this, so this is not a required change. Consider stating the per-endpoint headroom next to the measurement table so that a future reviewer can judge growth without recomputing it. The task that writes the `fetchConditionalBytes` or catalog-limit doc comment could also mention that a cap rejection means the upstream has grown, not that the data is corrupt.

**S-e. Keep the test-map items concrete.**
When tasks are written, map these items to automated tests, not user tasks:
- the loopback gzip body that is small when encoded and over the cap when decoded
- the v11 database upgrade, proving the payload still loads and the source field is null
- an exactly-at-cap body for both the 32 MiB and the 4 MiB limit

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Round 1's Required Changes 1–5 were applied, and this round re-checked each one:

1. **(M1)** Applied: `design.md` `## Context` paragraph 2, D1's second Rejected entry, the Decision summary row D1, and C4.
2. **(M2)** Applied via option (b) with the owner's bounds: proposal.md `## Why`, D1's first Rejected entry, the delta spec requirement "Catalog responses have a decoded byte limit", the Resource Bounds "One candidate" row, the Decision summary row D1, C2, and `## ADRs`.
3. **(M3)** Applied: D2, the T3 sequence and C5.
4. **(M4)** Applied: D2 and C6.
5. **(M5)** Applied: the `## Context` measurement table, and D1 returned to and chosen by the user.

CHANGES_APPLIED: yes

## Rebuttals

None. All round 1 Moderate findings were fixed (see the Required Changes above). Rebuttals are not needed.