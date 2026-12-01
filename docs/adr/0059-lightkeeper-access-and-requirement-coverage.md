# 0059 - Lightkeeper access and quest requirements are separate

- Status: accepted
- Date: 2026-12-01 (change `fix-progress-goal-display`)
- Source: owner-approved decisions S2, S3 and D2 and the reviewed design
- Extends: ADR-0041, ADR-0053 and ADR-0055

## Context and problem

A mode can publish false Lightkeeper flags on every task when its unlock chain is absent. Those flags cannot establish that the mode has no requirements or that an individual quest is not required. The player can report access even when the catalog cannot describe the unlock chain.

## Decision

- Treat Lightkeeper quest requirements as available only when at least one task in the effective mode catalog is flagged Lightkeeper-required. With no affirmative flag, the inspector and suggestions report membership as unchecked. Retain the source flags and their raw counts. The access entry does not affect coverage, quest counts or quest availability.
- Store Lightkeeper access in the existing progress ledger under the `player` / `self` / `lightkeeperAccess` register. The `target.field` tag is new; the event envelope stays at version 1. The register accepts only manual Boolean values or manual unset. Use the existing mode/wipe fence and compensating Undo/Redo. Do not write to task, objective, trader or other player registers.
- A reader that does not recognize a register tag must still reject the affected wipe. Do not skip, drop or rewrite access events for older readers.

## Consequences

This version reads existing histories without a migration. After the first access entry in a wipe, older versions cannot open that wipe, even if the player undoes the entry. They leave its history intact. The owner accepted this restriction. Recorded access is unverified and is never a trader loyalty value.
