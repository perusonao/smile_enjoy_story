---
id: SES-SAVE-002
title: Save validation ranges must cover every value the game itself can produce
scope: project
category: persistence
status: incident
confidence: high
observations: 1
last_verified: 2026-12-16
---

## Problem / Context

`PublicDemoAssignment.fromJson` rejected a unit price below its band floor,
but the stage 4 random event 予算削減 lowers a running contract by ¥30,000.
About 7% of seeds produced a state that saved but could not be loaded; the
whole save was discarded. Found by a clock-seeded test failing intermittently
in CI (PR #277).

## Evidence

3000 seeds: 207 failures, all `Invalid assignment monthlyRate`; 0 after the
fix. Saves written by the old code all load after it (PR #278).

## Decision / Pattern

When a new mechanic moves a persisted value (events, negotiations, bonuses),
widen the decoder's range by a named constant derived from that mechanic, and
add a test that ties the constant to the mechanic's amounts.

## When to use

Any change that adds or changes a delta applied to a field the save codec
range-checks (rates, relations, counters).

## When NOT to use

Do not drop range checks altogether; they still reject hand-edited saves.

## Related files

`lib/game/public_demo/public_demo_assignment.dart`,
`lib/game/persistence/public_demo_save_codec.dart`,
`test/game/public_demo/public_demo_rate_cut_save_test.dart`.

## Related PR/commit

PR #278.

## Regression protection

Round-trip every month-start state of seeded bot playthroughs through the
save codec when a mechanic changes persisted values.
