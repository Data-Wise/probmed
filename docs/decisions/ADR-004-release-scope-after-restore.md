# ADR-004 Release scope after the restore

## Status

Proposed 2026-12-15, revised the same day after an adversarial review. The
four decisions below were taken by the author in an interrogation session. One
condition is open: ADR-003 decision 3 requires journal publication as well as
author approval, and publication is not met (gate G0). The release gate and the
work items are a proposal until reviewed. Nothing here authorizes a CRAN or
manuscript submission.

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

State after those merges. Revisions are pinned separately:

| Ref | Commit | Notes |
|-----|--------|-------|
| tag `v0.5.0` | `2bd4772` | the published release |
| `origin/main` | `f1f6249` | core-only 0.5.0; 7 files differ from the tag (the pkgdown workflow, `apply-dev-flavor.R`, two tests, `add-cran-badge.R`, `extra.scss`, `CLAUDE.md`), so the tag is not evidence of current `main` behavior |
| `origin/dev` | `64f53ba` | 0.5.0.9000 with the restored items |

- `main` exports `pmed`, `PmedResult` and `extract_mediation` only. `main` and
  `dev` differ by 98 files (7,600 lines added); `main` has 19 commits `dev`
  lacks (release syncs) and `dev` has 5 `main` lacks.
- A dry-run merge of `dev` into `main` conflicts in `.STATUS`.
- `DESCRIPTION` differs by: `Version`, `LazyData: true`, Suggests `EValue (>= 4.1.0)`
  and `pkgdown`, Imports `graphics` and `grDevices`, and
  `Config/roxygen2/version` replacing `RoxygenNote`. `nloptr` is already in
  `main`.
- The flavored sources are no longer identical: `_pkgdown.yml` differs by 27
  lines and `README` carries one `dev`-only sentence, against the rule in
  `CLAUDE.md`.
- Proposed in the docs pull request that carries this ADR, and not yet merged
  to `dev`: `start-here` rows and cookbook recipes that link to the two added
  articles, and the cookbook and `sensitivity-analysis` sentences that say the
  restored features need the development version.
- `tasks/plan-cran-production.md` still describes a core-only CRAN release.

## Decision

1. **Next `main` release contains the core and the restored items.** Release by
   the normal `dev` to `main` merge commit. Do not keep a core-only `main` that
   receives hand-picked fixes, and do not rebuild a generated release branch.
   The restored items are the intended product.
2. **Amend ADR-003 and the CRAN plan now; CRAN stays on hold.** ADR-003
   decision 3 has two parts. Author approval is met for the six restored items
   by the author's 2026-12-15 decision. Journal publication is not met, and
   no evidence of it exists. Gate G0 therefore requires the author, before the
   release pull request merges, to record either publication evidence or an
   explicit exception for the named items and the named channels. The channels
   an exception can cover are the `main` branch, the Release site and GitHub
   releases. It cannot cover CRAN: CRAN needs its own authorization at the
   time. No other extension estimator is covered by anything here.
3. **A written release gate, enforced by a dedicated job, guards the release
   PR.** The gate is below. The site-source checks cannot run inside hosted
   `R CMD check` (see "Where each gate runs"), so a checkout-based job runs them
   and fails instead of skipping.
4. **`multilevel_designs` is kept and labeled.** Its help page and reference
   entry say it is planning metadata that no function in this release uses.
   Whether a function should use it is a separate decision.

## Where each gate runs

The required check for a pull request into `main` is `R-CMD-check`, which runs
on `pull_request` to `main` only (not on push) and runs the tests on the built
package. `.Rbuildignore` excludes `_pkgdown.yml`, `pkgdown/`, `README.qmd` and
`scripts/`, so `test-docs-site.R` skips its source checks there. A green matrix
can therefore coexist with broken site sources. `pkgdown` runs on a push to
`main`, so the site gates also fire at deploy time, which is too late to stop a
merge. The existing link crawler `scripts/check-site-links.R` is not called by
any workflow.

The release gate therefore has two runners:

- **`R-CMD-check` matrix (exists):** version and export checks that read the
  installed package (G1 version form, G3).
- **`release-gate` job (new):** a workflow that checks out the repository on a
  pull request into `main` and on a push to `main`, builds both site flavors
  into a scratch directory, and runs G1 to G7 and G9 against the checkout and
  the built sites. A skipped test or a missing dependency fails the job
  (`PROBMED_REQUIRE_SITE_TESTS=true` turns the `.site_path()` skip into an error).
  It becomes a required check on `main`.

## Release gate for the `dev` to `main` pull request

"New" means a test or job that does not exist yet. Every new check needs a
planted-defect control that shows it fails.

| # | Gate | Enforced by |
|---|------|-------------|
| G0 | The author has recorded publication evidence or an explicit exception for the six items and the named channels (decision 2) | Human gate: a third ADR-003 amendment or a dated section in this ADR, linked from the release PR; the PR description must quote it |
| G1 | The version is a release version (no fourth component), is newer than the highest published `v*` tag, and that tag is unused | `test-release-version.R` for the first part (exists); new test for the tag comparison, run in `release-gate` with full tag history; explicit test that reusing `0.5.0` fails |
| G2 | No user-facing source makes a stale scope or availability claim: `README.qmd`, `README.md`, `pkgdown/index.md` and every `vignettes/*.qmd` are scanned for "`pmed()` only", "development version", "does not include them", "need the development version" and `ref = "dev"`, and for the restored functions being described as absent, checked against the `NAMESPACE` exports | New test in `release-gate`; negative control plants a development-only sentence in the cookbook |
| G3 | `test-core-exports.R` pins the exact export set of the release | exists; update the pinned set if the release scope changes |
| G4 | `NEWS.md` has a first section headed by the `DESCRIPTION` version, that section is not the existing `0.5.0` section, no "(development version)" header is above it, and it describes the restored scope | New test in `release-gate` |
| G5 | Source links resolve: every `*.html` article link in `start-here`, the cookbook and the other articles is parsed and resolves to an article that exists; both restored articles are required to exist when `NAMESPACE` exports the restored functions; no article link points at `/dev/` | New parsed-link test replacing the filename-substring routing test |
| G6 | `pkgdown::check_pkgdown()` passes | `test-docs-site.R` (exists), run in `release-gate` |
| G7 | The flavor rules still match the release wording; the Dev wording names the right scope | `test-docs-site.R` flavor tests (exist); update rules and tests together |
| G8 | Hosted R-CMD-check is green on the required matrix | Required check on `main` (exists); runs on the pull request only |
| G9 | Built-site assertions after running the real workflow transformations for each flavor: the Release site shows the plain install command and no `ref = "dev"`, no "Dev build", and article breadcrumbs and status links under the release root; the Dev site shows the dev install command, the Dev build link and breadcrumbs under `/dev/`; `scripts/check-site-links.R` passes on each built site; the Release deploy leaves no stale page outside `dev/` | New steps in `release-gate` and `pkgdown.yaml`; the deploy-inventory rule is a work item (see below) |

## Work items (not started)

1. Add the `release-gate` workflow, `PROBMED_REQUIRE_SITE_TESTS`, and the G1
   tag, G2, G4, G5 and G9 checks, each with a planted-defect control. Make it a
   required check on `main` only after it has run green on a rehearsal pull request.
2. Decide the stale-page policy for the Release deploy, which uses
   `clean: false`: either `clean: true` with the deploy action's exclusion for
   `dev/`, or a post-build inventory comparison. The R3 lock on `gh-pages`
   constrains the choice.
3. Rewrite the release wording in `README.qmd`, `README.md`, `pkgdown/index.md`,
   `vignettes/introduction.qmd`, the cookbook (line 24 to 25) and
   `sensitivity-analysis.qmd` (line 17), and update the flavor script and its
   tests in the same change.
4. Add the `multilevel_designs` status sentence to `R/data.R` and its
   reference entry, then regenerate the man page.
5. Re-scope `tasks/plan-cran-production.md` (header note added with this ADR;
   the body still describes the retired `production` branch).
6. Release pull request: resolve the `.STATUS` conflict, review the resolved
   merge tree before applying the gates, set the version (0.6.0 proposed
   because the release adds exported functions; the author confirms the
   number), then follow the existing release order.

## Consequences

- One merge-commit flow between `dev` and `main` continues, and `dev` and
  `main` stop diverging in code once the release merges.
- Until the release merges, `dev` documentation describes features `main`
  lacks. That is intended; G2 and G5 stop the development-only wording and
  missing links reaching `main`.
- The CRAN candidate, when authorized, would include sensitivity and parallel
  mediation. Before any CRAN step it needs a readiness pass:
  - the dependency delta against `main` (Suggests `EValue` and `pkgdown`,
    Imports `graphics` and `grDevices`, `LazyData`), checked with each optional
    dependency absent as well as installed;
  - a clean rebuild of both added articles with Quarto installed, with evidence
    that their chunks executed, plus a separate check of the prebuilt archive
    without Quarto (a skipped rebuild passes `R CMD check`, as the CRAN plan
    records);
  - examples and run time of the new help pages, and `cran-comments.md`.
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

- G0: publication evidence, or the exact wording and channels of the exception.
- The exact release version (0.6.0 proposed).
- Whether the parallel-mediation and sensitivity methods need manuscript
  references in their help pages before the release.
- The stale-page policy for the Release deploy (work item 2).
