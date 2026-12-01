# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Parser → lifecycle reducer → progress controller → ledger (`lib/data/session_log_reader.dart:625-635`, `lib/application/raid_lifecycle_controller.dart:43-51,91-93`, `lib/application/task_log_progress_controller.dart:635-654,712-729`). |
| T2 State | Yes | Incoming mirror identity must survive restart alongside the immutable event history (`lib/data/database_progress.dart:408-456`). |
| T3 Concurrency | Yes | Live writes and isolate replay converge through the queue (`lib/application/task_log_progress_controller.dart:118-119,643-654,925-936`). |
| T4 Boundaries | Yes | External backend line format and an additive SQLite migration (`lib/data/game_log/game_log_parsers.dart:135-149`, `lib/data/database.dart:321-363`). |
| T5 Volume | Yes | History grows; the one-shot read accumulates a folder's events (`lib/data/game_log/session_folder_read.dart:64-99`, `docs/adr/0041-local-progress-event-ledger.md:18-21`). |
| T6 Risk | Yes | A wrong duplicate can become the winning register; saved history cannot be edited (`lib/data/database_progress.dart:408-440`, `docs/adr/0041-local-progress-event-ledger.md:17-19`). |

TIER: FULL

## Context

- See [proposal](proposal.md). The backend parser currently recognizes only the binary raid exit; the push parser already decodes numeric types 10–12 and extracts the first word of `templateId` (`lib/data/game_log/game_log_parsers.dart:135-171`). The redacted push fixture contains both an envelope `eventId` and a distinct `message._id` (`test/data/game_log/game_log_parsers_test.dart:36-44`).
- The shared stat helper already snapshots push, backend, then application (`lib/data/game_log/session_folders.dart:128-141`). Live defers the push tail until the application snapshot is complete, not the backend tail (`lib/data/session_log_reader.dart:548-575`); replay selects only application and push (`lib/data/game_log/session_folder_read.dart:54-59`). The reducer looks up mode at each task's own time, not publication time (`lib/domain/raid_lifecycle.dart:787-819,825-837`).
- Durable push IDs use cycle, folder and header byte offset (`lib/domain/task_log_events.dart:11-15`). Exact existing events are skipped; conflicting bodies roll back, and only new events raise revision (`lib/data/database_progress.dart:395-416,438-456,493-499`). Replay currently groups attributed tasks by mode and chunks their writes on the same queue as live (`lib/application/task_log_progress_controller.dart:908-939,643-654`).

## Decisions

### D1: Decode both envelopes; gate only tasks

- **Choice:** Share the type/`templateId` decoder and carry optional inner `message._id` through task records and transitions. Push without an ID keeps its old record-only identity; identified backend records require a usable ID. Take the JSON from the recognized backend `new_message` envelope, not from arbitrary backend text. Keep binary raid exits and push flea sales on their existing paths. Both task sources require complete application evidence. On live bind/reset, read an available initial push snapshot before releasing backend tasks so a transient push read failure cannot turn previously saved push history into new backend events. A genuinely absent push file does not block release.
- **Rejected:** Pause the backend file when application evidence is incomplete; that would stall raid exits and the existing downstream timing and cleanup paths.
- **Reversal cost:** Low.
- **Important:** No — implements the owner's input and attribution choices without changing the existing read-only interface.
- **Chosen by:** Agent.

### D2: Prefer push in one read; never move a committed event

- **Choice:** After applying same-folder mode to each copy, group identified observations by `(folder, message ID)` within the read. Keep at most one eligible push and one eligible backend representative for matching payloads. Prefer push if neither is recorded, preserving historical offsets, times and conflict order. An already committed selection remains authoritative even if the mirror has an earlier timestamp or a different attributed mode. Before a new-cycle write, reuse the selected time and record only when the current read still has a qualified copy in its recorded mode. A contradictory task/status at the same message key is a conflict, not a second event. Keep the existing identity-conflict rule when the same physical push record changes, rather than treating it as a different mirror.
- **Live interface:** `RaidLifecycleController._onBatch` will collect attributed task observations while reducing one `SessionLogBatch`. At batch end it publishes a separate task-progress batch to `TaskLogProgressController`; that controller uses the same grouping function as the one-shot read. It enqueues the grouped live batch before writing any individual task. On the first bind after upgrade, an earlier backend mirror therefore cannot append before the push copy has probed its exact legacy event and seeded its receipt.
- **Rejected:** Always prefer the push timestamp, even after the backend event is committed; moving an immutable fact changes manual/log precedence. First log timestamp regardless of source would turn a previously stored push record into a second event on upgrade.
- **Reversal cost:** High once new events are written.
- **Important:** Yes — durable identity and timestamp policy; part of the design approval gate.
- **Chosen by:** Agent, within the owner's identity and history constraints.

### D3: Persist the choice beside the event

- **Choice:** Add a small SQLite receipt indexed by `(folder, message ID)` pointing at the first event and carrying enough physical record metadata to reconstruct its deterministic ID for another cycle. Use the existing progress transaction and queue. Exact legacy push event IDs seed receipts without editing those events or their cycles' revisions. Backend selection uses `log1|<cycle>|<folder>|backend|<offset>`; the receipt, not a new portable event field, links the two record IDs. Fall back to the existing append path for push without a message ID. Resolve any prior receipt before mode grouping; keep unchanged wipe date/range guards after resolution. Commit a new receipt and the selected event atomically; on conflict, retain the existing batch isolation behavior.
- **Rejected:** A per-process seen set disappears on restart. A message-keyed backend event ID plus a probe for the exact legacy push ID works within a cycle, but cannot preserve a first-record choice when a mirror is attributed to another mode or re-read into a new wipe. Do not copy or migrate existing event bodies.
- **Reversal cost:** Medium for the additive table; high for changes to accepted events.
- **Important:** Yes — persistent identity contract; part of the design approval gate.
- **Chosen by:** Agent.

### D4: Keep audio reminders push-only

- **Choice:** Keep the existing public lifecycle transition stream push-only for tasks. The separate task-progress batch receives both sources. A mirrored task failure can reach `AlertsController` only via its push record; a backend-only failure updates progress but still cannot arm the reminder. Alert semantics stay unchanged (`lib/application/alerts_controller.dart:404-418,425-431`).
- **Rejected:** Route backend tasks through the public transition stream and add alert-specific identity suppression. That would change which failures arm the reminder and could make a second copy play audio on another poll; neither is needed for progress recovery.
- **Reversal cost:** Low; a later alert change can decide separately whether to use backend evidence.
- **Important:** No — preserves the existing visible behaviour.
- **Chosen by:** Agent; coordinator confirmed the decision is within scope.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Inputs | Live and replay/catch-up | Replay only or hand entry | Medium | Yes | User |
| S2 | Delivery | Before M11 close | Defer | Low | Yes | User |
| S3 | Scope | Recover evidenced states; keep history | Infer or alias quests | High | Yes | User |
| D1 | Input flow | Shared task decoder; gate tasks only | Pause backend file | Low | No | Agent |
| D2 | Selection | Push within read, saved time thereafter | Rewrite or choose earliest header | High | Yes | Agent |
| D3 | Durability | Transactional receipt and unchanged event format | Transient cache or new ID alone | Medium–high | Yes | Agent |
| D4 | Alerts | Push-only task transitions | Route backend failures into alerts | Low | No | Agent |

## Assumptions

- **A1:** The reported backend format puts one JSON array immediately after `new_message` on its timestamped header line, with no continuation lines. An eligible line must fit the existing 64 KiB line cap (`lib/data/game_log/log_file_tail.dart:87-94,254-259`). The proposed decoder reads `_id`, numeric `type` and `templateId` from the singleton object's `message` map. The push fixture confirms these member names for push, not for backend. Verify the backend shape and shared inner ID against a minimized, redacted investigation example before implementing D1–D3; do not add owner log bodies to the repo. Synthetic example (IDs invented):

  ```text
  2026-09-03 21:29:45.493|1.1.0.1.46911|Info|backend|WebSocketSharp - message received: NOTIFICATION aaaaaaaaaaaaaaaaaaaaaaaa new_message [{"message":{"_id":"bbbbbbbbbbbbbbbbbbbbbbbb","type":12,"templateId":"cccccccccccccccccccccccc successMessageText","text":"quest started"}}]
  ```

## Carried constraints

- **C1:** A complete later application snapshot gates both task sources; binary exits do not wait. Kind: invariant. Destination: `spec: specs/game-log-input/spec.md → Requirement: Task attribution uses a complete application snapshot`.
- **C2:** Record selection uses shared message identity; initial push preference never rewrites an accepted timestamp. Kind: invariant. Destination: `spec: specs/task-log-progress/spec.md → Requirement: A task notification found in both logs is recorded once`.
- **C3:** Support backend task bodies in the single-line `new_message` format subject to A1; backend flea-sale recovery remains out of scope. Kind: deliberate gap. Destination: `ADR 0060`.
- **C4:** Legacy push without usable message identity remains eligible under its physical record ID; missing original push bytes cannot be reconstructed from a v10 event. Kind: invariant. Destination: `ADR 0060`.
- **C5:** The literal `backend` in the durable backend event ID is independent of enum names, like `pushNotifications`. Kind: invariant. Destination: `ADR 0060`.
- **C6:** Backend task observations are progress evidence, not reminder triggers. Kind: deliberate gap. Destination: `spec: specs/raid-lifecycle/spec.md → Requirement: Each task message is published once with its mode`.

## Diagrams (FULL)

```mermaid
flowchart LR
  Tails[Live tails] --> Parser[Shared parser]
  Replay[One-shot isolate] --> Parser
  Parser --> Reducer[Mode attribution]
  Reducer --> Group[Task copy grouping]
  Group --> Queue[Progress FIFO]
  Queue --> Store[Event and receipt transaction]
```

```mermaid
stateDiagram-v2
  [*] --> Unseen
  Unseen --> Saved: append or find exact legacy push; claim key
  Saved --> Saved: mirror ignored or same-mode new cycle appended
  Saved --> Saved: incompatible reuse rejected without mutation
```

```mermaid
sequenceDiagram
  participant S as Snapshot
  participant L as Live reader
  participant R as Raid lifecycle
  S->>L: Push, backend, application sizes
  L->>R: Binary exit even while application line is incomplete
  Note over L: Keep task work tied to its source incarnation
  S->>L: Complete application snapshot
  L->>R: Release attributable task records
```

```mermaid
flowchart LR
  Raw[Physical record identity plus message ID] --> Scope[Eligible cycle]
  Scope --> Tx[SQLite transaction]
  Tx --> Event[Immutable v1 event and derived winner]
  Tx --> Receipt[Folder and message key points to event]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Deferred backend tasks | Live reader | Until evidence is complete, or source reset | On backend replacement or truncation discard retired records before accepting new bytes; on application reset replay the current folder. On folder change, the old folder remains recoverable through one-shot reading. | Retained backend bytes, not a second sequence of raid exits |
| Attributed copy groups | Shared task grouping function, fed by `TaskLogProgressController`'s lifecycle-batch subscription or the one-shot reader | One read | Discarded after submission | Framed records with their individual times and modes |
| Receipt | Ledger transaction | Durable | No eviction; cannot orphan a receipt from its original event | First accepted event and receipt key |
| Events, heads and revision | Ledger transaction | Durable | Existing rebuild and validation; no history rewrite | Existing event rows |

## Failure & Visibility (FULL)

| Module | Failure | Recovery and retry | Who finds out |
|---|---|---|---|
| Parser/tails | Malformed task line or incomplete application evidence | Reject malformed records and resume framing; retain gated tasks until the application catches up | Raid logs line; replay rejection counts |
| Live reader | Initial push snapshot temporarily unreadable, or selected file changes | Do not assume push absence on a read error; retry the selected snapshot normally. File rewrite and folder fences retire stale copies. | Raid logs line |
| One-shot read | Selected file cannot be consumed | Report folder unreadable; no partial tasks or watermark advance for that folder | Local progress result |
| Store | Conflicting message payload or storage error | Roll back claim and event together; existing per-record conflict reporting and existing run failure rules | Local progress result or live write error |

## Resource Bounds (FULL)

| Work | Bound | At 10×/100× |
|---|---|---|
| Parser | Existing line/record framing limits; one backend envelope decode, only for matching lines | Work grows with scanned bytes, no full backend JSON/body retention |
| Live deferral | Retain only typed task records from the current backend incarnation while either the application or initial push gate is closed. Release after the first read satisfying both gates; discard on source reset. | Grows with withheld tasks, not chat or raid traffic. A persistently unreadable selected push log can delay backend tasks indefinitely; the Raid logs line shows why. No count-based eviction or independent timeout: retained file data stays available for replay. |
| Copy grouping and one-shot transfer | One folder at a time; per read one keyed entry per identified message with at most one matching observation per source | Linear grouping, no per-message scan over other messages; no accumulation across folders |
| Receipt lookups and writes | Indexed point lookups in existing bounded progress chunks, one queue admission at a time, no new timers or retries | Disk growth at most one receipt per identified notification; no history scan solely for deduplication |

## Flow & State Gaps (FULL)

- Capture the identity after decoding, but group only after timestamp-based attribution. A copy with no mode cannot reserve identity or disqualify an eligible copy. Separate message IDs are never coalesced, even for the same state and millisecond.
- Legacy events have no shared identity. When both retained copies are read, the exact old push record establishes it. Without the matching push bytes or an already recorded receipt, no safe inference identifies a legacy mirror.
- Preserve source order for raid events and physical record attribution. For task dispatch, siblings of one message share a slot at their first observation; unrelated groups stay in observed order. The existing ledger comparator still decides winners by the committed timestamp, not processing order.
- A crash before commit leaves neither event nor receipt; a crash afterward can replay either copy without advancing revision. A different mode in a later copy must not create that mode's wipe or write there. A fresh same-mode wipe has its own cycle ID, even when it uses a previously selected observation.
- Keep the existing Application replacement/reset behavior and backend live raid provenance. A partial application line may delay tasks but not a raid exit from a readable backend.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Durable claim in the ledger transaction | Yes | Process loss or cross-poll mirrors would otherwise contaminate immutable history | A durable external identity on all historical push rows |
| Retain compact gated backend observations | Yes | A single shared tail must move for raid exits; task mode cannot fall back to stale application context | Evidence that prolonged partial reads commonly accumulate material memory |
| Timed debounce or reverse lookups by quest | No | Delay is user-visible and cannot prove identity or eventual arrival | None: use shared IDs |
| New event codec, event rewrite, extra reader/timer | No | The additive receipt migration does not change physical log identity or event content | A supported backend format needing distinct framing |

## Risks / Trade-offs

- **A late push may have been logged an instant earlier:** the first saved timestamp stays, which prevents a mirror from changing the effect of an intervening manual edit.
- **Existing history cannot prove deleted bytes:** match retained push records by exact existing identities; no reconstruction by quest or clock.
- **Simultaneous recovery with live input:** share the progress FIFO and transactional receipt rather than rely on pending memory or replay order.

## ADRs

- **In force:** ADR-0030 (physical records and read-only input), ADR-0041 (immutable history), ADR-0044 (wipes and queue), ADR-0045 (snapshot attribution).
- **During apply:** ADR-0060, partly superseding ADR-0030's backend-body claim and ADR-0045's push-only gate, extending ADR-0044 with backend identities and receipts; update the architecture index and affected descriptions. Keep the accepted historical ADRs intact.

## Worktree gate

The branch gate reported `on_main: false` because Orca had already created the assigned `bugfix/fix-backend-task-messages` worktree. The pinned Specwright 0.39.1 interface 3 verified a clean repo-local branch; manually verified `HEAD`, local `main` and authenticated freshly fetched `origin/main` were all `7532e2808f4ee0e186abb4a51790211779140cc5` and that no same-named archive existed. Do not switch this worktree to main.
