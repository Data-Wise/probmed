# ADR-004 Release scope after the restore

## Status

Proposed 2026-12-15. The four decisions below were taken by the author in an
interrogation session on 2026-12-15; the release gate and the work items are
a proposal until reviewed. Nothing here authorizes a CRAN or manuscript
submission.

## Date

2026-12-15

## Context

ADR-003 made `dev` and `main` core-only on 2026-12-14. On 2026-12-15 the
author decided that the cut had retired six items by mistake, and #153 and
#154 restored them on `dev`:

- `pmed_sensitivity()`, `pmed_probability_sensitivity()`, `sensitivity_catalog()`,
  `sensitivity_info()`
- the parallel-mediation method of `pmed()`
- the `multilevel_designs` data

State after those merges (measured 2026-12-15, `origin/main` against `origin/dev`):

- `dev` is 0.5.0.9000. `main` is 0.5.0, tagged `v0.5.0`, and exports `pmed`,
  `PmedResult` and `extract_mediation` only. The two differ by 98 files
  (7,600 lines added).
- `main` has 19 commits `dev` lacks (release syncs); `dev` has 5 `main` lacks.
- The flavored sources are no longer identical: `_pkgdown.yml` differs by 27
  lines and `README` carries one `dev`-only sentence, against the rule in
  `CLAUDE.md`.
- The `start-here` and cookbook pages on `dev` link to two articles that do not
  exist on `main`.
- A normal `dev` to `main` merge now brings the restored code onto `main`.
- `tasks/plan-cran-production.md` still describes a core-only CRAN release.

## Decision

1. **Next `main` release contains the core and the restored items.** Release by
   the normal `dev` to `main` merge commit. Do not keep a core-only `main` that
   receives hand-picked fixes, and do not rebuild a generated release branch.
   The restored items are the intended product.
2. **Amend ADR-003 and the CRAN plan now; CRAN stays on hold.** ADR-003
   decision 3 (per-method approval before a method is publicly runnable) is
   met for the six restored items by the author's 2026-12-15 decision. It is
   not met for any other extension estimator. The CRAN plan is re-scoped to
   the core plus the restored items. A readiness pass (below) is required
   before any CRAN step, and no submission happens until the author says so at
   the time.
3. **A written release gate, enforced by tests, guards the release PR.** The
   gate is listed below. The tests fail a pull request into `main` when the
   release wording, version, export pin, NEWS section or flavor rules are
   stale.
4. **`multilevel_designs` is kept and labeled.** Its help page and reference
   entry say it is planning metadata that no function in this release uses.
   Whether a function should use it is a separate decision.

## Release gate for the `dev` to `main` pull request

Each item names how it is enforced. "New" means a test that does not exist yet.

| # | Gate | Enforced by |
|---|------|-------------|
| G1 | `DESCRIPTION` carries a release version (no fourth component) | `test-release-version.R` (exists) |
| G2 | The flavored release wording does not claim "`pmed()` only" while `NAMESPACE` exports more | New test, runs on a pull request into `main` |
| G3 | `test-core-exports.R` pins the exact export set of the release | exists; update the pinned set if the release scope changes |
| G4 | `NEWS.md` has a section headed by the release version and no "(development version)" header above it | New test, runs on a pull request into `main` |
| G5 | `start-here` and the cookbook link only to articles that exist | Routing test in `test-docs-site.R`, made non-vacuous on `main` |
| G6 | `pkgdown::check_pkgdown()` passes | `test-docs-site.R` (exists) |
| G7 | `scripts/apply-dev-flavor.R` rules still match the release wording, and the Dev wording names the right scope | `test-docs-site.R` flavor tests (exist); update rules and tests together |
| G8 | Hosted R-CMD-check is green on the required matrix | Required check on `main` (exists) |

The new tests run only for a pull request into `main` and a push to `main`, as
`test-release-version.R` does, so `dev` stays free to carry development wording.

## Work items (not started)

1. Add the G2, G4 and G5 tests, each with a planted-defect control.
2. Change the release wording in `README.qmd`, `README.md`, `pkgdown/index.md`
   and `vignettes/introduction.qmd`, and update the flavor script and its
   tests in the same change.
3. Add the `multilevel_designs` status sentence to `R/data.R` and its
   reference entry, then regenerate the man page.
4. Re-scope `tasks/plan-cran-production.md` (header note added with this ADR;
   the body still describes the retired `production` branch).
5. Release pull request: version 0.6.0 is proposed because the release adds
   exported functions; the author confirms the number at release time. NEWS
   section, tag and GitHub release follow the existing release order.

## Consequences

- One merge-commit flow between `dev` and `main` continues. `dev` and `main`
  stop diverging in code once the release merges.
- The CRAN candidate, when authorized, would include sensitivity and parallel
  mediation. Before any CRAN step it needs a readiness pass on: the extra
  Suggests (`nloptr`, `EValue`, `pkgdown`), examples and run time of the new
  help pages, the two added articles under `R CMD check` without quarto, and
  `cran-comments.md`.
- Until the release merges, `dev` documentation describes features `main`
  lacks. That is intended; G5 stops the links reaching `main` unless the
  articles ship with them.
- The other extension estimators (gauge, incremental, Sobol, Wasserstein,
  rg-flow) stay out of both branches and remain in the research repository and
  the historical releases (ADR-003 decisions 1 and 2).

## Alternatives considered

- **Core-only `main` with cherry-picked fixes.** Keeps ADR-003 and the CRAN
  plan intact, but `dev` and `main` diverge for good and every release becomes
  a manual selective port. The docs on `dev` could never merge as written.
- **Generated release branch that strips the restored items.** Recreates the
  `production` branch retired on 2026-12-14, with its guard tests.
- **Decide at release time.** Leaves ADR-003, the CRAN plan and `CLAUDE.md`
  contradicting the merged `dev` for an unknown period.

## Open questions

- The exact release version (0.6.0 proposed).
- Whether the parallel-mediation and sensitivity methods need manuscript
  references in their help pages before the release.
- Which of the CRAN readiness items the author wants before the first
  submission.
