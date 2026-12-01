# 0055 - Quest suggestions use task availability

- Status: accepted
- Date: 2026-12-01 (change `add-quest-suggestions`)
- Source: reviewed design D1–D4
- Supersedes: ADR-0043, only the rule that unchecked reasons never lock
- Extends: ADR-0053; its dependency lookups still do not evaluate availability

## Context and problem

Quest planning needs to explain why an unfinished quest is worth doing next and what prevents starting it. In Season 1, a level-zero quest with no prerequisite tasks can still have a trader-level or dialogue gate. The source also records conflicts that occur only at turn-in, including pairs in which one quest requires the other to be active.

## Decision

- The planning graph retains its catalog and uses the existing task-availability evaluator to explain unfinished quests. It returns known direct prerequisite edges and both goal flags. Gate readiness is unchecked if the rules lack necessary information; it does not certify objectives, inventory, or turn-in.
- Only known nontrivial loyalty requirements with unset progress and known dialogue requirements can lock a not-started quest with unchecked reasons alone. Keep real zero, empty and missing catalog facts distinct. A current started or terminal quest record takes precedence, including a manual record from the existing event store. Do not infer a conversation or create a dialogue register, log source, cache, catalog format, or UI.
- Exact alternative status matches remain locks. Inferring an acceptance lock requires direct reciprocal completion conflicts and a recorded started peer. An active prerequisite between the pair prevents that inference; unknown statuses on such a prerequisite leave it unchecked. Name the observed peer with a distinct `AlternativeAccepted` reason when the lock is inferred. No group is inferred from trader, loyalty level, dialogue, name, or indirect relationships.

## Consequences

Incomplete progress can keep known entry gates locked without claiming the player failed a check. A source-described active prerequisite still opens its dependents without an inferred conflict from that same pair. Inferred acceptance locks are distinguishable from exact source-status matches; the player's recorded quest states still take precedence.
