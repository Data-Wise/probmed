# ADR-004 Release scope after the restore

## Status

Accepted 2026-12-15 and implemented in 0.6.0 (#155 to #163; tag `v0.6.0`). It was proposed
and revised the same day after two adversarial reviews, and the four decisions below were
taken by the author in an interrogation session. ADR-003 decision 3 requires journal
publication as well as author approval. Publication is not met, so the release rests on
the author's recorded exception (the "G0 record" below). Nothing here authorizes a CRAN or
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
   an exception can cover are the `main` branch, the Release site, GitHub
   releases and the r-universe registry entry (`data-wise.r-universe.dev`),
   which follows `main` and serves `install.packages()` binaries from it, so a
   merge to `main` publishes there with no further step. It cannot cover CRAN:
   CRAN needs its own authorization at the time. The first amendment's
   exception covers `dev` and the Dev site only, where the restored pages are
   already public. No other extension estimator is covered by anything here.
3. **A written release gate, enforced by a dedicated job, guards the release
   PR.** The gate is below. The site-source checks cannot run inside hosted
   `R CMD check` (see "Where each gate runs"), so a checkout-based job runs them
   and fails instead of skipping.
4. **`multilevel_designs` is kept and labeled.** Its help page and reference
   entry say it is planning metadata that no function in this release uses.
   Whether a function should use it is a separate decision.

## Where each gate runs

The `R-CMD-check` workflow runs on `pull_request` to `main` only (not on push)
and runs the tests on the built package. Branch protection on `main` (read with
`gh api` on 2026-12-15) requires one context, `ubuntu-latest (release)`, with
`strict: true` and `enforce_admins: false`; the macOS, Windows, devel and
oldrel legs are not required. `.Rbuildignore` excludes `_pkgdown.yml`,
`pkgdown/`, `README.qmd` and `scripts/`, so `test-docs-site.R` skips its source
checks there. A green required check can therefore coexist with broken site
sources. The `pkgdown` workflow runs on a push to `main`, but it has no test
step: it builds, runs `add-cran-badge.R` and deploys, which is too late to stop
a merge. The existing link crawler `scripts/check-site-links.R` is not called
by any workflow.

The release gate therefore has two runners:

- **`R-CMD-check` matrix (exists):** version and export checks that read the
  installed package (G1 version form, G3). Only the `ubuntu-latest (release)`
  leg blocks a merge, so G8 means that leg, not the whole matrix.
- **`release-gate` job (new):** a workflow that checks out the repository on a
  pull request into `main` and builds both site flavors from two separate
  checkouts, because `apply-dev-flavor.R` rewrites sources in place. It runs
  G1 to G7 and G9 against the checkouts and the built sites with `NOT_CRAN=true`,
  and installs `xml2`, `yaml`, `pkgdown` and Quarto. Skips are not trusted:
  the job runs the files with a results reporter and fails when
  `test-docs-site.R` reports any skipped test, because
  `PROBMED_REQUIRE_SITE_TESTS=true` converts only the file-exists skip in
  `.site_path()`, not the `skip_on_cran()`, `xml2`, `yaml`, `pkgdown` or Quarto
  skips. The job is added to branch protection by the author, who applies
  protection, after the rehearsal below.

Two limits stay, and the ADR does not claim otherwise:

- **Administrator override.** With `enforce_admins: false` every gate falls to
  `gh pr merge --admin`. For the release pull request that override is not
  used; a check that is red or stuck pending is fixed or reported, and the
  author decides. The author may also set `enforce_admins` on `main`.
- **The gate lives in the branch it gates.** A `pull_request` run uses the
  workflow and tests from the merge ref, so the release branch could weaken
  them. Compensation is a review step, not a gate: the release PR diff for
  `.github/workflows/release-gate.yaml`, `tests/testthat/test-docs-site.R`,
  `test-release-version.R`, `test-core-exports.R` and the flavor script is read
  by the author before merge.

## Release gate for the `dev` to `main` pull request

"New" means a test or job that does not exist yet. Every new check needs a
planted-defect control that shows it fails.

| # | Gate | Enforced by |
|---|------|-------------|
| G0 | The author has recorded publication evidence or an explicit exception for the six items and the named channels, including r-universe (decision 2) | Human gate, with a cheap check: a dated "G0 record" section in this ADR (or a third ADR-003 amendment) names the six items and every channel; `release-gate` greps for that section when the `DESCRIPTION` version is not yet tagged. The check proves the record exists, not that the author wrote it; the PR description quotes it |
| G1 | The version is a release version (no fourth component) and differs from the highest published `v*` tag | `test-release-version.R` for the version form (exists). New test for the tag comparison, run in `release-gate` with full tag history and **only when the pull request changes `Version` relative to its base** (a release PR). Pushes to `main` and later non-release PRs skip the tag check, so it does not go red once `v0.6.0` exists. A planted case where the version equals `0.5.0` must fail |
| G2 | No user-facing source makes a stale scope or availability claim: `README.qmd`, `README.md`, `pkgdown/index.md`, `_pkgdown.yml` and every `vignettes/**/*.qmd` are scanned for "`pmed()` only", "development version", "does not include them", "need the development version", `ref = "dev"` and a hard-coded version string older than `DESCRIPTION` (the cookbook says "version 0.5.0"), and for the restored functions being described as absent, checked against the `NAMESPACE` exports | New test in `release-gate`; negative control plants a development-only sentence in the cookbook |
| G3 | `test-core-exports.R` pins the exact export set of the release | exists; update the pinned set if the release scope changes |
| G4 | `NEWS.md` has a first section headed by the `DESCRIPTION` version, no "(development version)" header is above it, and that section names each restored export | New test in `release-gate` (the "not the 0.5.0 section" clause is G1's job) |
| G5 | Source links resolve: every `*.html` article link in `start-here`, the cookbook, the other articles and the `_pkgdown.yml` navbar and menus is parsed and resolves to an article that exists; both restored articles are required to exist when `NAMESPACE` exports the restored functions; no article link points at `/dev/` | New parsed-link test replacing the filename-substring routing test (which skips absent articles by design, so it passes on core-only `main`) |
| G6 | `pkgdown::check_pkgdown()` passes | `test-docs-site.R` (exists), run in `release-gate` with pkgdown and Quarto installed so it cannot skip |
| G7 | The flavor rules still match the release wording; the Dev wording names the right scope | `test-docs-site.R` flavor tests (exist); update rules and tests together |
| G8 | The required check `ubuntu-latest (release)` is green | Required check on `main` (exists); runs on the pull request only. The other legs are read by the author but do not block |
| G9 | Built-site assertions after applying the deployed transformations for each flavor: the Release site shows the plain install command and no `ref = "dev"`, no "Dev build", and the status link under the release root; the Dev site shows the dev install command, the Dev build link and the status link under `/dev/` (the only deep absolute link the Dev build rewrites; the other article links are relative); `scripts/check-site-links.R` passes on each built site, with the Dev site in a directory named `dev` (the crawler infers its base URL from that name) | New steps in `release-gate`. The transformations now live as inline `sed` and `if:` steps in `pkgdown.yaml`; they move into one shared script that both workflows call, so the gate cannot drift from the deploy. `add-cran-badge.R` is skipped in the gate build, because it reads the CRAN index over the network |
| G10 | The `multilevel_designs` help page and reference entry carry the planning-metadata status sentence (decision 4) | New test in `release-gate` reads `man/multilevel_designs.Rd` and `_pkgdown.yml` |

The CRAN hold has no test. Nothing in the repository can block a person from
preparing a CRAN submission; the hold is the author's authorization, which
stays outside the code. The stale-page rule for the Release deploy is not a
merge gate: the deploy runs after the merge on a protected environment that a
pull-request job cannot exercise. Work item 2 enforces it in the deploy itself
and checks the result afterward.

## Work items

Progress on 2026-12-15: work item 1 is implemented except the rehearsal run and
the author's branch-protection step (both done later that day: the gate passed on the
0.6.0 release pull request, #161, and the author made `release-gate` a required check
on `main` next to `ubuntu-latest (release)`). #156 added `scripts/release-gate.R` (G0, G1,
G2, G4, G5, G10), `scripts/run-tests-no-skip.R` and the `release-gate` workflow.
The G9 slice adds `scripts/prepare-site-flavor.R` (shared by the `pkgdown`
workflow and the gate), `scripts/build-flavor-sites.sh` and
`scripts/check-built-site.R`. Work item 2 is implemented (#158). A Codex adversarial review of the release
branch on 2026-12-15 found four gate gaps, fixed in the gate-review change:
G0 and G1 now compare the candidate's exports and data with the base branch
(`--base-namespace`, `--base-data`), so a PR cannot restore the API and keep a
tagged version; the Release deploy has a pre-deploy check for a complete
`docs/`; G9 requires the exact status anchor and the build links' branch
queries. The same review raised four statistical findings about the restored
parallel inference and the E-value, which are tracked separately and must be
resolved before the release. Items 3 to 6 are done: the release shipped as 0.6.0 (#161, tag `v0.6.0`, 2026-12-15), with the G0 record below.

1. Add the `release-gate` workflow, the no-skip reporter check, the shared
   flavor-transformation script, and the G0 record, G1 tag, G2, G4, G5, G9 and
   G10 checks, each with a planted-defect control. Rehearse on a throwaway
   branch cut from `dev` with a release version, run by `workflow_dispatch`
   (a real pull request from `dev` fails G1 by design while `dev` is
   `0.5.0.9000`). The author makes it a required check on `main` only after
   that run is green and every planted defect fails.
2. Stale-page policy for the Release deploy (decided, implemented): the Release
   deploy uses `clean: true` with `clean-exclude: /dev/`, so pages the new build
   no longer produces are removed and the separately deployed `dev/` tree is kept.
   The action turns each `clean-exclude` line into an rsync `--exclude`, and the
   leading slash anchors it to the site root. A rsync dry run of a fresh Release
   build against the live `gh-pages` tree on 2026-12-15 deleted 25 entries, all
   old versioned font directories (`deps/*-0.5.0`), and none under `dev/`; the
   same run without the exclude deleted 430 `dev/` files. Two checks guard the
   setting: `.release_deploy_problems()` in `scripts/site-guards.R` (tested
   against planted defects in `test-docs-site.R`) pins `clean`, the exclude and
   the absence of a `target-folder`, and a step after the deploy checks out
   `gh-pages` and fails the job if `index.html` or `dev/index.html` is missing.
   The post-deploy check is detective: a wrong setting would delete `dev/` until
   the next push to `dev` redeploys it. Rehearsal needs the deploy key, which only
   `dev` and `main` refs can read, so the first real run is the next push to
   `main`.
3. Rewrite the release wording in `README.qmd`, `README.md`, `pkgdown/index.md`
   (including its hard-coded "0.5.0"), `vignettes/introduction.qmd`, the
   cookbook (line 24 to 25, which also says the code ran against 0.5.0) and
   `sensitivity-analysis.qmd` (line 17), and update the flavor script and its
   tests in the same change.
4. Add the `multilevel_designs` status sentence to `R/data.R` and its
   reference entry, then regenerate the man page.
5. Re-scope `tasks/plan-cran-production.md` (header note added with this ADR;
   the body still describes the retired `production` branch).
6. Release pull request. The last five syncs came from `release/main-sync-*`
   branches, and `strict: true` requires the pull request branch to contain
   `main`. Cut `release/main-sync-<date>` from `dev`, merge `origin/main` into
   it, resolve the `.STATUS` conflict there (the only conflict in the dry run),
   review the resolved tree against `dev` before applying the gates, set the
   version (0.6.0 proposed because the release adds exported functions; the
   author confirms the number), open the pull request into `main`, and use a
   merge commit. After the release, bump `dev` to `0.6.0.9000`, as the earlier
   releases did. Then follow the existing release order.

## Consequences

- The release uses the `release/main-sync-*` merge-commit flow of the earlier
  syncs, and `dev` and `main` stop diverging in code once it merges.
- The release reaches r-universe automatically, because the registry entry
  follows `main`. G0 therefore names that channel.
- Until the release merges, `dev` documentation describes features `main`
  lacks. That is intended; G2 and G5 stop the development-only wording and
  missing links reaching `main`.
- The CRAN scope is not decided here. If a CRAN candidate is authorized and
  built from `main` after this release, it would carry whatever `main` carries,
  which then includes the restored items; whether to submit that scope is the
  author's call and needs the publication condition of ADR-003. Before any CRAN
  step it needs a readiness pass:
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

## Update 2026-12-17: G2 and G4 are version-scoped (#183)

Added after the 0.6.0 release; the table above keeps the rules as accepted for 0.6.0.
Run on a 0.6.1 tree, the G4 and G2 rules above failed a patch release, so #183 changed
them (`scripts/release-gate.R`, with planted-defect controls in `test-release-gate.R`):

- **G4.** Version 0.6.0 keeps the rule above (the first NEWS section names every restored
  item, whatever the base). Any other version must name each export and data set that the
  candidate has and the base branch lacks (computed from `--base-namespace` and
  `--base-data`, which the workflow always passes); a patch release with no new surface
  needs no item. Without a base NAMESPACE the item check is skipped for those versions;
  the header and development-version rules do not depend on it.
- **G2.** A hard-coded version older than the release is still flagged, except in
  historical wording ("added in version X", "introduced in", "new in", "since version X").
  The five strings tied to 0.6.0 are now version-neutral. A statement about the current
  release is written without a version number.

G0, G1, G5 and G10 are unchanged. The gate also runs `test-parity-gate.R` (#181) in its
no-skip test step. This note changes no decision above.

## G0 record

Recorded 2026-12-15 on the author's instruction in the release-prep session, where the
author chose to record an exception to the journal-publication part of ADR-003
decision 3 (the author-approval part is met for these items). The exception covers
`pmed_sensitivity()`, `pmed_probability_sensitivity()`, `sensitivity_catalog()`,
`sensitivity_info()`, the parallel-mediation method of `pmed()` and the
`multilevel_designs` data, for release 0.6.0 and for these channels only: the `main`
branch, the Release site, GitHub releases and the r-universe registry entry, which
follows `main`. It does not cover CRAN, which needs its own authorization at the time,
and it covers no other extension estimator. It is not a standing waiver for later
releases.

## Open questions

- Decided in the release-prep session: version 0.6.0 and the G0 exception above.
- Whether the parallel-mediation and sensitivity methods need manuscript
  references in their help pages before the release.
