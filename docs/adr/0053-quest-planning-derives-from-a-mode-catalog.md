# 0053 - Quest planning derives from a mode catalog

- Status: accepted
- Date: 2026-11-30 (change `add-quest-graph`)
- Source: reviewed `add-quest-graph` proposal S1–S3 and design D1–D4
- Extends: ADR-0042 and ADR-0043; no accepted ADR is superseded.

## Context and problem

The quest tree and suggestions need the same prerequisite edges, even when two quests belong to different traders. Reward lookup and goal counts need the same mode's task facts without turning planning into a condition for catalog refresh.

## Decision

- `blackgrid_progress` builds an immutable graph on request from one mode catalog. A trader view includes its own quests and the edges into them, with prerequisite quests from other traders shown as external. Edges keep the accepted statuses. An unlock path lists all known ancestors once, prerequisites first, and reports unknown prerequisite lists. The reverse lookup lists direct dependents. Neither query evaluates player availability; ADR-0043 still owns that rule.
- The planning graph rejects cycles, duplicate quest IDs and unresolved prerequisites rather than removing edges or returning a partial graph. It does not change existing catalog validation or become a refresh gate. Reward lookup and flag counts do not depend on the graph.
- The existing task dataset provides item grants on start and finish. Keep IDs and quantities in separate, optional lists in `progressCatalog` format 1; missing or unusable facts stay unknown. Do not resolve reward IDs against the item catalog or count trader stock unlocks as grants. Preserve repeated grants as catalog facts but report a quest once per item in the same mode.
- Count each Kappa and Lightkeeper flag independently as required, not required or unchecked. This rule uses no player completion state. No new fetch, persistence, version bump or app caller is needed; derived planning data belongs to its input catalog and is rebuilt, not stored.

## Rejected alternatives

- Independent trader graphs would hide cross-trader requirements from the quest's own view.
- Validating the graph during refresh would let a cycle block item prices and other catalog facts.
- A new catalog endpoint or snapshot format would duplicate data that the existing task response already carries.

## Consequences

The tree, suggestions and goals can share the same catalog facts without sharing a cache or interpreting a prerequisite path as an availability result. A graph error stays visible to the planning caller. Older snapshots still load, with item grants unknown until refreshed.
