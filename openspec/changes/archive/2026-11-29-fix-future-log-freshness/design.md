# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Two controllers depend on one domain rule: `lib/application/alerts_controller.dart:539-540`, `lib/application/screenshot_cleanup_controller.dart:133-134`, `lib/domain/alert_rules.dart:17-20`. |
| T2 State | No | The planned change only replaces admission predicates; no state or transition is added. |
| T3 Concurrency | No | The edit is limited to synchronous admission before the existing queue (`lib/application/screenshot_cleanup_controller.dart:108-134`). |
| T4 Boundaries | Yes | The result of the shared domain helper changes (`lib/domain/alert_rules.dart:17-20`). |
| T5 Volume | No | One constant-time check per existing call; no new collection or work item. |
| T6 Risk | Yes | Cleanup admission gates the queue that can move the player's files (`lib/application/screenshot_cleanup_controller.dart:114-130,136-148`). |

TIER: FULL

## Context

See `proposal.md` for scope. Alerts call `isFreshLogTime` for general log alerts, quest-item reminders and failed-task reminders (`lib/application/alerts_controller.dart:373-374,402-403,539-540`). The helper currently accepts negative age (`lib/domain/alert_rules.dart:17-20`). Cleanup adds a future check around that helper for normal endings and restart queues. Its raid-ending gate also refuses an actual end in the future (`lib/application/screenshot_cleanup_controller.dart:114-134`). On a restart the previously observed profile-selection time becomes the raid end; the publishing queue has its own timestamp (`lib/domain/raid_lifecycle.dart:867-885,915-925,965-980,996`). Lifecycle provenance is checked before cleanup receives those records (`lib/application/raid_lifecycle_controller.dart:57-78`).

## Decisions

### D1: Put the whole freshness interval in the existing domain rule

- **Choice:** `isFreshLogTime` rejects negative age and retains the current inclusive 30-second limit. Normal cleanup and restart queue admission call it directly. The actual restart end remains bounded by opt-in and the clock: it sets the file window and is not judged for freshness. Do not apply the 30-second limit to it.
- **Rejected:** Keep timestamp freshness split between controllers; that is how the two paths diverged and does not satisfy ADR-0048 D8.
- **Reversal cost:** Low; localized Dart code, specs and tests.
- **Important:** Yes (shared contract and player-visible alert behavior).
- **Chosen by:** User (the roadmap entry names the existing rule and removes cleanup's duplicate freshness check).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Future log times | Reject for both consumers | Alerts accept future times | Low | Yes | User |
| D1 | Freshness ownership | Existing domain rule | Separate controller rules | Low | Yes | User |

## Assumptions

None.

## Carried constraints

- **C1:** The freshness interval includes both the current reading and the oldest allowed instant, but never a future instant. Kind: invariant. Destination: `doc comment: lib/domain/alert_rules.dart isFreshLogTime`.
- **C2:** Only the publishing queue supplies freshness for a client restart. The actual end sets the screenshot window and must be at or after opt-in and no later than the clock reading when received. It has no 30-second cutoff. Kind: invariant. Destination: `spec: specs/screenshot-cleanup/spec.md → Requirement: Only a fresh raid ending starts a cleanup`.
- **C3:** One domain predicate owns the complete freshness interval for alerts and cleanup, as required by ADR-0048 D8. Kind: invariant. Destination: `doc comment: lib/domain/alert_rules.dart isFreshLogTime`.
- **C4:** A rejected publishing queue discards the held restart ending rather than retrying it on a later queue, as required by ADR-0048 D8. Kind: invariant. Destination: `spec: specs/screenshot-cleanup/spec.md → Requirement: Only a fresh raid ending starts a cleanup`.

## Diagrams

```mermaid
flowchart LR
    A[Alerts controller] --> F[isFreshLogTime]
    C[Screenshot cleanup controller] --> F
```

```mermaid
flowchart TD
    L[Log transition] --> T{Transition supplying freshness}
    T -->|Alert or normal ending| E[Transition time]
    T -->|Client restart| Q[Publishing queue time]
    E --> P[Apply freshness window at clock reading]
    Q --> P
```

## State & Ownership

No new state. The controller owns the existing held restart ending until the next transition consumes or drops it (`lib/application/screenshot_cleanup_controller.dart:108-119,126-130`). The domain rule has no state; its clock reading is supplied by the caller.

## Failure & Visibility

If the timestamp used for freshness is outside the window, no log-triggered alert or cleanup starts. No retry or new notice: a rejected timestamp is not an I/O failure. The actual restart end has its own bounds as stated in C2. The recycle path is unchanged.

## Resource Bounds

Constant work per freshness call at any volume. No new queues, buffers, transfers or timeouts. Cleanup's queue bound and overflow path stay as they are (`lib/application/screenshot_cleanup_controller.dart:136-148`).

## Flow & State Gaps

A future or stale publishing queue consumes the held restart ending without enqueuing it, as a rejected queue already does (`lib/application/screenshot_cleanup_controller.dart:110-119`). An earlier actual restart ending can still be admitted by a fresh queue. No change to ordering, partial moves or restart recovery after admission.

## Mechanism Ledger

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Reject negative age in the shared predicate | Yes | A negative age currently passes the alert check, contrary to the owner's rule. | A new owner decision on clock skew. |
| Scrollback, clock-skew tolerance or delayed retry | No | The brief rejects future times at observation and does not change replay. | An approved change to timestamp semantics. |

## Risks / Trade-offs

A clock rollback can leave a just-written log timestamp in the future. Alerts must stay silent. Applying freshness to the actual restart end would skip eligible cleanup. Use fixed-clock offline tests:

| Case | Test |
|---|---|
| At the clock reading or exactly 30 seconds earlier | `test/domain/alert_rules_test.dart`: accept both bounds. |
| One microsecond into the future or past the 30-second limit | `test/domain/alert_rules_test.dart`: reject both. |
| Future match-found transition | `test/application/alerts_controller_test.dart`: change the existing case to expect no playback. |
| Future normal end | `test/application/screenshot_cleanup_controller_test.dart`: no folder scan or recycle call. |
| Valid actual restart end followed by a future publishing queue | Same controller test file: neither the future queue nor a later unrelated fresh queue starts cleanup. |
| Future actual restart end followed by a fresh publishing queue | Same controller test file: no folder scan or recycle call. |
| Actual restart end older than 30 seconds with a fresh publishing queue | Existing `screenshot-cleanup: A raid ended by a client restart` case: cleanup starts and stops the file window at the actual end. |

## ADRs

- **In force, constraining this change:** ADR-0048 D8 and ADR-0049.
- **To record during apply:** None; this implements the existing shared-rule decision.
