# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | HTTP client, controller, normalizer and store already form the refresh path (`lib/application/catalog_controller.dart:188-207`, `lib/data/catalog_client.dart:109-129`). The client will use shared HTTP code. |
| T2 State | Yes | The catalog row currently stores normalized data (`lib/data/database.dart:402-425`); it gains conditional request data. |
| T3 Concurrency | Yes | Existing per-mode refresh joins and the publication fence remain (`lib/application/catalog_controller.dart:161-180`, `lib/application/catalog_controller.dart:201-205`). The refresh adds a read before acquisition. |
| T4 Boundaries | Yes | The existing catalog HTTP path buffers before checking status (`lib/data/catalog_client.dart:45-73`). The change adds bounded streaming, a shared HTTP interface and a Drift migration. |
| T5 Volume | Yes | `Response.fromStream` buffers without a byte limit (`lib/data/catalog_client.dart:53-66`). The limit bounds new transfers and what can be cached. |
| T6 Risk | No | The migration adds an optional column to the redownloadable cache. It neither rewrites user records nor adds credentials or a host. |

TIER: FULL

## Context

See [proposal.md](proposal.md) for the M12 scope. The client already sends GETs to `json.tarkov.dev`, disables redirects and sets a per-request timeout (`lib/data/catalog_client.dart:45-65`). It fetches six required endpoints, then four optional dictionaries (`lib/data/catalog_client.dart:92-108`, `lib/data/catalog_normalizer.dart:9-17`). Other dictionary failures are recorded without failing the refresh (`lib/data/catalog_client.dart:98-114`, `lib/data/catalog_normalizer.dart:48-61`). The current catalog revision hashes endpoint texts and mode, not the observation time (`lib/data/catalog_normalizer.dart:441-451`). The store updates the active pointer and deletes obsolete rows in the committing transaction (`lib/data/database.dart:425-453`).

The live map reader checks the next chunk before adding it (`lib/data/live_map_refresh.dart:101-182`, crossing check `lib/data/live_map_refresh.dart:156-165`). The icon reader checks the advertised length, then adds a chunk before testing the buffered length (`lib/data/item_icon_client.dart:133-186`, crossing check `lib/data/item_icon_client.dart:169-179`). The live map reader also owns Last-Modified fallback, overall cancellation and an aggregate budget (`lib/data/live_map_refresh.dart:107-156`); the icon reader owns image validation and its local timeout/cancellation classification (`lib/data/item_icon_client.dart:139-152`, `lib/data/item_icon_client.dart:181-186`).

Production sizing: on 2026-12-03 at 06:34 UTC, GETs to the catalog's three HTTPS routes with `Accept: application/json` and redirects disabled returned 200 for all endpoints. Bun `fetch` decoded Brotli; the measurement summed the delivered stream chunk lengths without saving the bodies. All 30 responses supplied an ETag. Measurements are evidence for the catalog limits, not live dependencies of the tests.

| Endpoint | `regular` decoded bytes | `pve` decoded bytes | `pvp-season` decoded bytes |
|---|---:|---:|---:|
| `items` | 17,383,343 | 17,307,135 | 17,145,010 |
| `traders` | 58,503 | 58,503 | 58,503 |
| `tasks` | 2,122,415 | 2,108,099 | 1,861,846 |
| `hideout` | 80,199 | 80,199 | 80,275 |
| `crafts` | 97,432 | 97,432 | 97,432 |
| `barters` | 289,293 | 289,293 | 296,012 |
| `items_en` | 1,707,002 | 1,707,002 | 1,707,002 |
| `traders_en` | 3,537 | 3,537 | 3,537 |
| `tasks_en` | 203,686 | 201,134 | 187,395 |
| `hideout_en` | 14,543 | 14,543 | 14,543 |
| Total | 21,959,953 | 21,866,877 | 21,451,555 |

## Decisions

### D1: Limit decoded bytes in shared HTTP code

- **Choice:** Apply the catalog-authority delta's cap to each streamed `200` response, counting actual chunks before buffering them. Reject a crossing chunk and abort its request. Treat oversize as invalid data for the entire refresh, even for an optional dictionary. The shared code takes an HTTP client, URI, request headers, byte limit, deadline and optional ETag. It handles GET, timeout and cancellation, and returns bounded bytes for `200` or a bodyless not-modified outcome only for a conditional `304`. Callers own endpoint policy, cached data, validation and publication. Keep the existing timeout and no-redirect behavior. Do not change the live map metadata client or add the artwork downloader here.
- **Rejected:** A uniform 16 MiB per-response cap rejects `items` in all three modes. A 32 MiB `items` cap plus 16 MiB for other endpoints and ADR-0035's 64 MiB aggregate budget would need a second counter that also charges reused bodies. The owner chose tighter per-endpoint bounds instead; they bound every candidate without aggregate accounting. Checking only `Content-Length` does not bound decoded chunks.
- **Rejected:** Extract the shared reader from `LiveMapFetcher._fetchOne` and migrate it in this change. That couples this patch to the live map reader's aggregate budget, Last-Modified and cancellation policy. Keep both existing readers untouched and use the new shared code for the catalog and, in `add-runtime-map-art`, the new download path.
- **Reversal cost:** Low; the limit is a caller parameter and the catalog default is a constant.
- **Important:** yes, affects refresh success and defines the HTTP rules available to the next change.
- **Chosen by:** user.

### D2: Store revalidation data alongside the normalized snapshot

- **Choice:** Store a nullable source-cache field on the active catalog record, keyed within that row by endpoint. A source entry contains the ETag and the corresponding decoded JSON text before normalization. Store only entries with an ETag and usable source data. Catalog refresh loads the field by mode, independently of normalized snapshot publication. Serialize and parse it in one-shot `Isolate.run` scopes, alongside the off-render catalog codecs (`lib/data/database.dart:837-844`), never on the UI isolate. Change `loadCatalog` to project only the normalized payload and the `commitCatalog` revision lookup to project only the row ID; both now select a whole row (`lib/data/database.dart:410-412`, `lib/data/database.dart:426-432`). History also uses `loadCatalog` (`lib/application/selection_controller.dart:414-418`). The same Drift transaction commits the normalized snapshot, source field and active pointer, including when a same-revision revalidation changes only the observation time or ETag. Schema 12 adds the column; old rows retain their existing payload and start with no validators. A new ADR amends only ADR-0003's normalized-only rule.
- **Rejected:** Persist only raw sources and reconstruct on every cache read. That adds parsing to the existing lookup path and changes the offline snapshot contract, including compatibility with profiles that have only normalized data.
- **Reversal cost:** Medium; the cache format needs a forward migration, though losing the optional field only requires a full download.
- **Important:** yes, changes the persisted format.
- **Chosen by:** user.

### D3: Refresh the authority window after revalidation

- **Choice:** Treat a matching `304` as confirmation of the stored source text. Combine reused and newly downloaded texts in the existing off-render normalization path. Once validation and the atomic commit succeed, apply the current authority rules from the new observation time. An all-`304` result keeps the source facts and revision. A `304` without a sent validator cannot supply data. A `200` without an ETag supersedes the old body and leaves no entry to revalidate. Other optional dictionary failures keep their existing behavior.
- **Rejected:** Keep the old observation time; that can report stale data while the server is confirming the current representations.
- **Reversal cost:** Low; it is a refresh policy, not a change to the shelf life or the cached source format.
- **Important:** yes, changes when the app considers revalidated data current.
- **Chosen by:** user.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Catalog download only; reusable rules | Include artwork downloads | Low | yes | user |
| D1 | Download limit | 32 MiB for `items`, 4 MiB for each other endpoint; cancel on oversize | Uniform 16 MiB; aggregate budget; `Content-Length` alone; migrate the live map reader now | Low | yes | user |
| D2 | Cache shape | Normalized snapshot plus usable tagged sources in the same record | Source-only cache | Medium | yes | user |
| D3 | Freshness | Start the existing 24-hour window at successful revalidation | Retain the old observation time | Low | yes | user |

## Assumptions

- **A1:** The upstream service may omit an ETag. The design accepts both tagged and untagged responses, so no task depends on a production endpoint supplying one.

## Carried constraints

- **C1:** The shared HTTP code owns the streamed cap and conditional response rules, not host policy or cache persistence. Kind: invariant. Destination: `doc comment: lib/data/conditional_download.dart fetchConditionalBytes`.
- **C2:** Revalidation data and the normalized snapshot are committed together; no separate catalog authority is introduced. Unlike the ADR-0035 live map client, the catalog uses endpoint caps and no separate aggregate acquisition budget. Kind: invariant. Destination: ADR 0061.
- **C3:** An oversized optional response fails the whole refresh, while ordinary dictionary failures retain the existing optional behavior. Kind: invariant. Destination: `spec: specs/catalog-authority/spec.md → Requirement: Catalog responses have a decoded byte limit`.
- **C4:** Leave the existing live map and icon readers in place here; `add-runtime-map-art` is the next change to use the shared rules for a new download path. Kind: deliberate gap. Destination: `doc comment: lib/data/conditional_download.dart fetchConditionalBytes`.
- **C5:** Parse and serialize the source field off the UI isolate. Kind: invariant. Destination: ADR 0061.
- **C6:** Normalized snapshot reads never select the source column. Kind: invariant. Destination: `doc comment: lib/data/database.dart loadCatalog`.

## Diagrams (FULL)

T1, modules:

```mermaid
flowchart LR
  Controller --> Client
  Controller --> Store
  Client --> ConditionalHTTP
  Client --> Normalizer
```

T2, active catalog record:

```mermaid
stateDiagram-v2
  [*] --> Empty
  Empty --> Active: validated commit
  Active --> Active: validated commit replaces payload and source field
  Active --> Active: failed refresh leaves both fields unchanged
```

T3, overlapping work and publication:

```mermaid
sequenceDiagram
  participant C as Controller
  participant D as Drift
  participant H as Catalog client
  participant I as Codec isolate
  C->>D: Read active source field for refresh mode
  D-->>C: Serialized source field only
  C->>I: Decode source field off-render
  I-->>C: Parsed sources
  C->>H: Fetch normalized candidate with prior sources
  H-->>C: Snapshot and matching source entries
  C->>I: Encode snapshot and source field off-render
  I-->>C: Serialized records
  C->>D: Commit both for refresh mode
  D-->>C: Commit complete
  C->>C: Publish only if selection fence still permits it
```

T4, endpoint data flow:

```mermaid
flowchart LR
  Prior[Stored endpoint text and ETag] --> Match{Response}
  HTTP[Conditional GET] --> Match
  Match -->|304 with validator| Reuse[Reuse text and keep or update ETag]
  Match -->|200| Limit[Limit decoded stream]
  Limit --> Replace[Decode text and take new ETag if present]
  Reuse --> Candidate[Candidate sources]
  Replace --> Candidate
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| In-flight requests for a mode | Catalog controller admits; client holds request buffers | One refresh, still joined per mode | Request completion or abort | Refresh-local results until commit |
| Endpoint text and ETag | Catalog client proposes; store commits | Candidate until commit, then one active record per mode | Accepted response replaces or clears an endpoint entry | Source field on the committed catalog record |
| Normalized catalog | Store commits; controller publishes a projection | Active record per mode; selected mode in memory | Validated commit replaces it | Drift's active row |
| Selection, freshness and error | Catalog controller | Current selection | Selection fence, accepted refresh or expiry | Published controller state |

## Failure & Visibility (FULL)

| Module | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| HTTP download | Limit or timeout aborts the affected request; non-success status does not buffer a body | Last good data stays available on refresh failure; later manual refresh or mode selection may fetch again | Yes; no automatic retry | Catalog error through the existing invalid, transport or HTTP category |
| Catalog client and normalizer | Unsolicited required `304`, malformed required data or invalid references reject the candidate | Neither normalized data nor validators advance | Yes | Catalog error; other optional dictionary failures still use the existing dictionary notice |
| Drift | Source field unavailable or unreadable; or candidate write fails | Without readable source entries, refresh unconditionally. Failed writes roll back both fields. The normalized cache still loads independently. | Yes | Cache-only validator misses are not shown; failed writes use the save error |
| Catalog controller | Mode changes or app stops during refresh | Same-mode work joins; an old mode may finish storing its own data, never publishing into the selected mode. Restart uses the last committed version. | Yes | The selected mode keeps its own state |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| One `200` body | Per-response decoded cap in the delta | Exact cap accepted; abort on first crossing chunk before adding it. The transport can deliver one crossing chunk; it is not accumulated. | Existing 30 seconds from request start through body acquisition (`lib/data/catalog_client.dart:54-65`) | Reject as soon as the cap is crossed, regardless of advertised size |
| One candidate | Ten fixed endpoints, at most six response streams at once, one refresh per known mode | Per-endpoint caps bound newly received and reused texts together to 68 MiB of decoded input per candidate. There is no separate aggregate counter. | Existing per-request deadline | Across the three modes the limit is 204 MiB of source input per set of in-flight candidates, before decoding and serialization copies. At 10x or 100x, crossing a per-endpoint cap rejects the candidate; storing and normalizing it cannot grow with those excess bytes. |
| Stored source field | One record per known mode and at most ten tagged endpoint entries per record; no validation history | Replace with the next committed cache; omitted validators free their entries | No new storage timeout | Over-limit upstream bodies cannot grow persisted source data |

## Flow & State Gaps (FULL)

- An older database gets a null source field. It keeps its normalized rows and sends no validators until a catalog refresh has committed them. A malformed optional source field is treated as a cache miss.
- Validators never come from the selected snapshot in memory. A refresh reads the active source field for its own mode, including when the cache publication for that selection has not finished yet.
- A valid mixed candidate is normalized as one unit. Failure after some endpoints have answered discards the entire candidate; even a new ETag cannot advance before commit.
- Mixed 304/200 responses do not need a fallback request. Send an ETag only when the matching text was loaded. Reuse 304 text only when that ETag was sent.
- Disposal and mode switching use the existing publication fence. An interrupted write either commits both fields for the refresh mode or neither.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Shared conditional stream reader | Yes | Without a streamed limit, the upstream response can grow the buffer before validation. M12's next change needs the same rules. | A different byte acquisition interface needed by that change may refine the shared code. |
| Persistent matching texts and validators | Yes | Without text tied to the validator, a mixed response omits required inputs to the normalizer after restart. | A source-wide validator that can prove the entire catalog has not changed would allow a different cache shape. |
| Last-Modified, independent disk cache, automatic retries, downloader allowlist and hash checks | No | The catalog scope needs ETags only; it already fixes the one source host and refuses redirects. The map downloader is a separate roadmap change. | An approved follow-on requirement. |

## Risks / Trade-offs

- Retaining only ETag-bearing usable bodies costs less storage than duplicating every response. Project only the needed Drift column so ordinary snapshot reads do not decode the source field.
- Corrupt or missing validator metadata loses a bandwidth optimization, not the normalized fallback. Reject invalid candidates before any cache write.
- Stream limits apply to decoded bytes as read, not the encoded `Content-Length`. Stop before appending the chunk that crosses the limit.

## ADRs

- **In force, constraining this change:** ADR-0003 (one Drift database and transactional cache), ADR-0004 (off-render bulk normalization and codecs), ADR-0035 (bounded conditional acquisition and last-good retention).
- **To record during apply:** ADR-0061, partly superseding ADR-0003's normalized-only catalog cache rule. Leave ADR-0035's live map metadata rules unchanged.
