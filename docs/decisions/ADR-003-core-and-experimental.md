# ADR-003 Core-only public distribution

## Status

Accepted policy. Implementation and public rollout are pending.

## Date

2026-12-14

## Context

The public package supports single-mediator probability-of-mediation
analyses. Unpublished extensions need a place where the research team can
reproduce and continue its work before public distribution is approved.

## Decision

- Publish the core on CRAN and on current public package channels. The
  supported API exports are `pmed`, `PmedResult`, and the medfit re-export
  `extract_mediation`. Keep the supported single-mediator formula and S7
  routes and their documented behavior.
- Keep unpublished extensions in a standalone local research repository
  with no push remote. Preserve the Git history, research inputs, and
  reproducibility evidence needed for continued work. Verify an independent
  restore from an encrypted backup before removing any public material.
- Require journal publication and explicit author approval for each method
  before making that method publicly discoverable or runnable.
- Base a future public update on reviewed `dev` so it carries the current
  core fixes. Keep `production` a generated CRAN branch. Retain the frozen
  archive and submission holds until the author separately approves action.

## Alternatives considered

- A public experimental catalog would advertise work ahead of the
  publication gate.
- A companion public package would create a second public distribution
  channel ahead of the same gate.

## Consequences

Before a public rollout, verify the exact export set, S7 dispatch and
shared helpers, core regressions, and an archive allowlist. Inspect rendered
examples, help, navigation, search indexes, sitemaps, and LLM indexes. Plan
explicit removal of stale site pages and guard against redeployment from
older source. Verify registry artifacts and representative old URLs against
the live result.

Review historical copies and candidate topic refs separately. Git history,
tags, and historical releases remain under their existing retention rules.
Ref retirement and public rollout each require explicit approval. The
[CRAN production plan](../../tasks/plan-cran-production.md) tracks the
separate archive and submission gates.
