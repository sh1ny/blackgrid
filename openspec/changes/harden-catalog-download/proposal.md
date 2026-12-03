# Proposal

## Why

M12 requires the catalog client to refuse oversized bodies, send `If-None-Match`, and keep stored item data on a `304 Not Modified`. This change applies ADR-0035's per-response limit and ETag rules before M12 adds map artwork downloads that need them.

## What Changes

- Limit how much data the catalog client reads from each response.
- Revalidate each endpoint with its stored ETag. Reuse the matching data on `304`, and replace it on `200` only after the catalog validates and is saved.
- Keep the last good catalog when a response exceeds the limit. Leave the map artwork downloader, catalog inputs, refresh schedule, and UI outside this change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `catalog-authority`: bound catalog downloads and define what a successful revalidation means for the stored catalog.

## Impact

Catalog HTTP acquisition, the local catalog cache, and offline refresh tests. No changes to the source hosts, dependencies, or map downloads.

## Decision Making

DECISION_MAKING: important

Source: setting

### S1. Limit this change to catalog downloads

- Choice: Apply a body limit and ETag revalidation to the catalog. Keep the HTTP rules reusable, but do not build the map artwork downloader.
- Rejected: Combine the catalog change with artwork download policy and installation, which M12 tracks separately.
- Reversal cost: Low; the next change can use the rules without depending on the catalog store.
- Important: yes — bounds the scope of both M12 changes.
- Chosen by: user (dispatch scope).

## Branch gate

The standard gate expects a clean checkout of `main`. Orca already created and checked out `feat/harden-catalog-download`. The pinned Specwright 0.39.1 binary (interface 3) confirmed the worktree was clean at `69885b34`, the same commit as local and fetched `main`. Neither main ref had an archive for this change.

## Release Notes

Targrid checks whether item data has changed before downloading it again and keeps the last good catalog if a download is too large.

### Fixed

- Oversized item data downloads no longer prevent Targrid from using the catalog it already has.
