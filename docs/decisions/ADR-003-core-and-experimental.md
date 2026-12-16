# ADR-003 Core-only public distribution

## Status

Accepted 2026-12-14 by the author. All four author decisions are recorded.
Implemented 2026-12-14 to 2026-12-15 (steps R1 to R5, the core-only cut of `dev`
and `main`, and the 0.5.0 release); amended 2026-12-15 (see the end of this file).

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

## Author decisions

Decided 2026-12-14:

1. **Historical releases and tags (v0.3.0 to v0.4.2).** Keep them public.
   The CRAN core NEWS states that they contain the extensions (step C15b).
   Retraction would not remove copies already made.
2. **Repository visibility.** Keep the repository public. Remove the
   extensions from the live surfaces through steps R3 to R5, after R1 and R2.
3. **r-universe registration.** Keep it as is for now. Revisit it after R2
   verifies the restore.
4. **Site and index removal.** Remove the extension pages, search indexes,
   `llms.txt` and sitemap entries after R2, as one reviewed change (R3).
   Add the redeploy guard first.

## Added after the R4 inventory (2026-12-14)

A read-only inventory of `dev` at `490be8a` found exposure the policy above does not yet cover. Re-verify before acting.

- `dev` tracks `docs/` (604 files) and the deploy workflow publishes the whole folder to the `gh-pages` root. Research documents are live as files, for example `reports/AUDIT-exact-gaussian-hopper-2026-10-20.md` and `specs/AUDIT-math-boundary-point-risk-2026-10-21.md`, together with `CLAUDE.html`, `CASCADE-PLAN-2026-06-25.md` and `PROPOSAL-exact-gaussian-followup-2026-10-19.md`. Directory indexes return 404, but the files return 200.
- 58 of the 63 `origin` branches contain `R/sobol-pmed.R`, and so do the tags v0.3.0 to v0.4.2. Cutting `dev` and `main` does not touch them.

Author decisions (2026-12-14), each applied by its own step:

- **Decision 5, research documents under `docs/`.** Move the documents of unpublished results (`reports/`, `specs/`, `superpowers/`, `CLAUDE.html`, the cascade plan and the exact-Gaussian proposal) to the local research repository and remove them from `dev`, `main` and the site. Keep policy records such as the ADRs. Amended 2026-12-14: the two reports the core documentation cites, `docs/reports/CALIBRATION-2026-10-14.md` and `docs/reports/MBCO-NULL-T5-FEASIBILITY-2026-10-14.md`, stay public as the evidence for the core's interval claims; every other report and the scripts beside them move. The `pmed() core: stable` badge links to the confidence-interval article, which carries that calibration evidence. Git history stays public under decisions 1 and 2.
- **Decision 6, other public refs.** Leave the 58 topic branches that carry extension code until after R4. Then list each branch with its PR state and review them in one batch; each retirement needs its own approval.
- **Decision 7, `inst/sim`.** Move the 264 tracked simulation files to the local research repository and remove them from `dev` and `main` in the R4 cut. Two core tests read them (`test-mbco-null-score.R` and `test-mbco-null-t5-baseline.R`), so they move with them.

### Correction to the branch counts (2026-12-14, after R4)

The "58 of 63 `origin` branches" figure in the inventory above, and the "58 topic branches" in decision 6, counted stale local remote-tracking refs, not branches on GitHub. GitHub deletes a pull request's branch after it merges, and its activity log shows those deletions spread from June to December 2026. `git ls-remote --heads origin` after R4 listed 8 topic branches, and 7 of the 8 carried `R/sobol-pmed.R`; `codex/cran-eight-core` did not. Each tip is also present in the local research repository.

The batch review of decision 6 then ran on those 8. On the author's approval, five branches whose pull requests were merged or closed were deleted from `origin` on 2026-12-14: `feature/rg-pmed`, `feature/review-fixes`, `claude/frosty-heisenberg-afec75`, `docs/sensitivity-catalog-report` and `codex/r-compat-latent`. Two more were deleted the same day after a read-only check against `dev`: `codex/release-0.4.2` (its fixes reached `dev` and `main` as the S7 `initialize` import and the `medfit (>= 0.21.3)` requirement without the old `Remotes` pin) and `codex/i6-width-investigation` (unpublished simulation notes that were never on `dev`). Each deleted tip is present in the local research repository. The last remaining branch, `codex/cran-eight-core`, and the `production` branch were deleted from `origin` the same day on the author's approval. `production` was a frozen snapshot of the CRAN core from December 13; its R code was older than `main`'s, and it still tracked about 860 files under `docs/` and `inst/sim` plus the extension source in `planning/pmed-extensions/`. Both tips are present in the local research repository. A future CRAN candidate is built from reviewed `main`, which supersedes the earlier line that kept `production` as a generated CRAN branch. The archive freeze and the submission holds are unchanged. The tags v0.3.0 to v0.4.2 are unchanged.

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
explicit removal of stale site pages, a deploy lock that retained historical
workflow revisions cannot bypass, and a source cutover of `dev` and `main`
verified from each exact branch revision (steps R3 and R4). Verify registry artifacts and representative old URLs against
the live result.

Review historical copies and candidate topic refs separately. Git history,
tags and historical releases stay as they are (decision 1). The CRAN core NEWS must say plainly that earlier GitHub
releases contain the extensions (step C15b). Ref retirement and public
rollout each require explicit approval. The
[CRAN production plan](../../tasks/plan-cran-production.md) tracks the
separate archive and submission gates.

## Amendment 2026-12-15: six items restored on `dev`

Decided by the author on 2026-12-15, who said the R4 cut (#128) retired six items
by mistake: `pmed_sensitivity()`,
`pmed_probability_sensitivity()`, `sensitivity_catalog()`, `sensitivity_info()`,
the parallel-mediation method of `pmed()` and the `multilevel_designs` data.
They return to `dev`, with their tests and the articles "Sensitivity analysis"
and "Parallel mediation", restored from `3cf19bf^`. This is a narrow exception to
decisions 1 to 4 and to the per-method approval rule above; it does not change
the other extension estimators, which stay in the local research repository.

- `main` and the v0.5.0 tag stay core-only. The restored items reach `main` and
  any CRAN candidate only through a later reviewed release.
- `pmed_sensitivity()` no longer reads a `GaugePmedResult`. The catalog drops its
  rows for `incr_sensitivity` and for the estimands without a sensitivity
  analysis; `_sens_ids.txt` follows.
- `test-core-exports.R` pins the new export set (core plus the four tools and the
  two result classes).
- Re-documented with roxygen2 8.1.2, which wraps S7 method usage in `\special{}`;
  `Config/roxygen2/version` replaces `RoxygenNote`.

## Second amendment 2026-12-15: release scope

ADR-004 decides what the next `main` release contains. Decision 3 above has two
parts. The author-approval part is met for the six restored items by the
author's 2026-12-15 decision, and for no other extension estimator. The
journal-publication part is not met, and this amendment does not waive it. The
first amendment's exception covers `dev` and the Dev site only, where the
restored pages are already public; it does not reach `main`.
Before the release pull request merges, the author must record publication
evidence or an explicit exception that names the six items and the channels
(the `main` branch, the Release site, GitHub releases and the r-universe
registry entry, which follows `main`); CRAN is not covered and needs its own
authorization (ADR-004 gate G0). `main` is core-only until that release merges.
