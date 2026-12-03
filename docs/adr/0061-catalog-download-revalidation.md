# 0061 - Revalidate catalog downloads against stored endpoint bodies

- Status: accepted
- Date: 2026-12-03
- Change: `harden-catalog-download` (M12)
- Partly supersedes: [ADR-0003](0003-single-drift-sqlite-store.md), the normalized-only catalog cache rule
- Related: [ADR-0004](0004-isolate-model.md), [ADR-0035](0035-live-map-data.md)

## Context

The catalog combines six required datasets and optional dictionaries for one game mode. When some endpoints return `304 Not Modified` and others return `200 OK`, the normalizer still needs the source text from every required endpoint. A normalized snapshot cannot supply that text. It still needs to load on its own for offline use and history.

## Decision

- Keep the normalized snapshot. Store each usable endpoint's ETag and decoded source text in an optional field on the same active catalog record. Without the matching text, the client makes an unconditional request. Old rows remain valid without the new field.
- Commit the snapshot, source field and active pointer together. An invalid or oversized candidate cannot advance its validators. A successful revalidation renews the existing authority window; it may keep the same facts and revision.
- Decode and encode the source field off the UI isolate. Ordinary snapshot reads do not select the source field.
- Apply ADR-0035's per-response decoded byte cap and ETag rules, not its aggregate budget or Last-Modified fallback. The catalog's fixed endpoints and their individual limits bound a complete candidate. The existing live map cache and reader are unchanged.

## Rejected alternative

Store only source bodies and normalize them on every cache read. That adds parsing to the existing lookup path and changes how normalized-only profiles load. With both fields on one catalog record, the committed snapshot remains the only catalog authority.

## Consequences

The source field adds storage for tagged bodies only. A missing or unreadable field costs an unconditional download, not the last good normalized snapshot. Schema 12 adds one nullable column; it does not rewrite user data.
