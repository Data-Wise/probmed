# ADR-003 Core-only public distribution

## Status

Proposed. Accept it once the open decisions below are settled by the
author. Implementation and public rollout are pending.

## Date

2026-12-14

## Context

The public package supports single-mediator probability-of-mediation
analyses. Unpublished extensions need a place where the research team can
reproduce and continue its work before public distribution is approved.

### Current public exposure

Observed read-only on 2026-12-14. Re-verify before acting on any item.

- The GitHub repository is public. `dev` and `main` export the extension
  functions and classes listed in the production plan's drop table.
- Tags v0.3.0 to v0.4.2 and their GitHub releases are public and contain
  the extensions.
- The r-universe page for `probmed` (0.4.2, tracking `main`) lists the
  extension exports.
- The Release and Development pkgdown sites, `llms.txt` and `sitemap.xml`
  serve extension reference pages, for example `reference/sobol_pmed.html`.
  The `gh-pages` branch holds them at the site root and under `dev/`.
- The README still describes the extensions as experimental and available on
  GitHub.

This policy governs new distribution. It does not by itself remove
anything above. Each removal below needs its own approval.

## Decision

- Publish the core on CRAN and on current public package channels. The
  supported API exports are `pmed`, `PmedResult`, and the medfit re-export
  `extract_mediation`. Keep the supported single-mediator formula and S7
  routes and their documented behavior.
- Keep unpublished extensions in a standalone local research repository
  with no push remote. Preserve the Git history, research inputs, and
  reproducibility evidence needed for continued work. That includes
  unpushed local branches, `inst/sim` and ignored research inputs. No backup
  exists yet. Create one, then verify an independent restore, before
  removing any public material (steps R1 and R2 in the production plan).
- Require journal publication and explicit author approval for each method
  before making that method publicly discoverable or runnable.
- Base a future public update on reviewed `dev` so it carries the current
  core fixes. Keep `production` a generated CRAN branch. Retain the frozen
  archive and submission holds until the author separately approves action.

## Open decisions (author)

Each needs an explicit answer before the matching step runs. None is
implied by this ADR.

1. **Historical releases and tags (v0.3.0 to v0.4.2).** Keep them public
   and say so in NEWS, or retract them. Git history and releases cannot be
   fully unpublished once copied, so keeping them is the default until
   decided.
2. **Repository visibility.** Keep the repository public, or make it
   private until the extensions are published.
3. **r-universe registration.** It tracks `main`. Decide whether to keep,
   re-point or remove it, and in what order relative to `dev` and `main`.
4. **Site and index removal.** Decide whether the extension pages, search
   indexes, `llms.txt` and sitemap entries are removed, and when.

## Alternatives considered

- A public experimental catalog would advertise work ahead of the
  publication gate.
- A companion public package would create a second public distribution
  channel ahead of the same gate.
- Making the repository private would remove the extensions from public
  view at once, but would also hide the core, its issues and its releases,
  and it would not retract copies already made.
- Retracting the historical releases would reduce discoverability, but
  existing clones, tags and registry copies remain.

## Consequences

Before a public rollout, verify the exact export set, S7 dispatch and
shared helpers, core regressions, and an archive allowlist. Inspect rendered
examples, help, navigation, search indexes, sitemaps, and LLM indexes. Plan
explicit removal of stale site pages and guard against redeployment from
older source. Verify registry artifacts and representative old URLs against
the live result.

Review historical copies and candidate topic refs separately. Until the
author decides open decision 1, Git history, tags and historical releases
stay as they are. The CRAN core NEWS must say plainly that earlier GitHub
releases contain the extensions (step C15b). Ref retirement and public
rollout each require explicit approval. The
[CRAN production plan](../../tasks/plan-cran-production.md) tracks the
separate archive and submission gates.
