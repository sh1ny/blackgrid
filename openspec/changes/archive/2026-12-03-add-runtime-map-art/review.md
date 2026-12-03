# Recheck: `add-runtime-map-art`, FULL PNG amendment

All four Required Changes from `review.md` have been made, so the verdict is APPROVE. I only checked those four items in `design.md`, `tasks.md`, `specs/prepared-map-packs/spec.md` and ADR-0062. I did not review the implementation or anything else, and I changed no files.

The earlier approval of the unchanged design still stands. So do the dispositions of M-1, M-2, M-3 and m-1: all four are corrections, M-2 needs an owner decision only if a cap must rise, and M-3's choice of route belongs to change 3.

## Required Changes

| # | Required change | Where it is now | Status |
|---|---|---|---|
| M-1 | Check canonical output with a decoder that doesn't share code with the canonicalizer, and make the re-encoded fixtures with a separate encoder | **Canonical PNG bullet** (`design.md:222`): a decoder that doesn't share code with the canonicalizer checks that each original and its fresh canonical file produce the same canonical RGBA8 buffer, witnesses included. That buffer is defined with the alpha-zero rule. **Task 1.4** (`tasks.md:57`) says the same. **AOT bullet** (`design.md:227`) and **task 3.2** (`tasks.md:68`): fixtures come from "an encoder independent of the canonicalizer", for drawn tiles and witnesses. | Fixed |
| M-2 | Record canonical sizes and check the worst mix of representations against the caps | **A2** (`design.md:92`): records each canonical file size, and the fast check covers all-original, all-canonical and the per-file maximum across both, for the largest body, distinct sources, largest map, total outputs, receipts, witnesses and control documents. It still says "Do not raise a cap without an owner decision." **Task 1.3** (`tasks.md:56`) and **task 1.4** (`tasks.md:57`, canonical file lengths) match. | Fixed. Approved scope is unchanged. |
| M-3 | Hand off the originals problem to change 3 through C14 and ADR-0062 | **C14** (`design.md:109`): change 3 must keep a private hash-checked copy of every original pin, or run tooling proofs through D6 and keep a source for the pin table. The choice is left to change 3, as a deliberate gap recorded in ADR 0062. **ADR-0062 Consequences** (`:28`) has the matching sentence. **Task 1.1** (`tasks.md:54`) now carries C10–C14. | Fixed. Choosing the route is still deferred to change 3. |
| m-1 | Cover the admission edge cases, the canonical current-ness case and the T4 canonical branch | **Task 2.1** (`tasks.md:61`) adds these admission fixtures:<br>• different RGB at alpha 0 is admitted<br>• alpha 0→1 with unchanged RGB is refused<br>• changed RGB at nonzero alpha is refused<br>• lossy 16→8-bit conversion is refused<br>• an IDAT stream longer than the exact scanline length is refused before the buffer grows<br><br>That last limit is tighter than the flat 262,144-byte figure in the review, and it matches the design's rule at `design.md:222`.<br><br>**Spec** (`prepared-map-packs/spec.md:17-19`): the scenario "A local map installed from canonical PNGs is current" covers both outcomes, including a mismatched receipt.<br>**Test map** (`tasks.md:32`) has a matching row.<br>**T4** (`design.md:170-177`) now has the branch: PNG mismatch → bounded canonical decode → pixel and file SHA-256 → cache, with "invalid" and "no" going to reject. | Fixed |

Nothing remains open, and none of the changes widens the approved scope.

VERDICT: APPROVE

CHANGES_APPLIED: n/a