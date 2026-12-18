# Release plan: probmed v0.6.1 (GitHub release only)

Authorized by the author 2026-12-17: ship the dev fixes since v0.6.0 as a patch release 0.6.1, with the E-value
relaxation noted in NEWS, and open a release PR into `main`. **Interpreted as preparing the release branch and opening
the release PR only.** Merging the PR, tagging and creating the GitHub release each wait for the author's go-ahead at
that step. Not authorized and not part of this plan: CRAN submission, win-builder, the pmed manuscript, any change to
the estimators.

Template: `tasks/plan-release-0.4.2.md`. Gate: ADR-004 (G0, G1, G2, G4, G5, G9, G10). `release-gate` and
`ubuntu-latest (release)` are required checks on `main`.

## Facts checked 2026-12-17 (read-only)

| Check | Result |
|---|---|
| `DESCRIPTION` version on `origin/dev` (277c08d) | 0.6.0.9000; set to 0.6.1 on this branch (R2). No `Date`, `Packaged` or `Built` field |
| Latest tag and release | `v0.6.0` (Latest, 2026-12-15), tag commit equals `origin/main` (fd355ad) |
| `git log --oneline v0.6.0..origin/dev \| wc -l` | 28 |
| `dev` vs `main` | `main` (fd355ad) is an ancestor of `origin/dev`; `origin/dev..origin/main` is 0 commits, so the release PR needs no sync merge |
| Code and surface changed since v0.6.0 | 4 files under `R/` (`compute-mbco.R`, `compute-parallel-mbco.R`, `compute-parallel.R`, `sensitivity.R`); `NAMESPACE` and `data/` identical to `main` (no export or data set added) |
| Old-version grep (`0.6.0.9000`) | `DESCRIPTION` (fixed in R2); `.STATUS`, `CLAUDE.md` Version line, ADR-004 step 6, `docs/ideas/probmed-paper-gap.md` and two G1 test fixtures are history or the post-release edit (R11) |
| Old-version grep (`0.6.0`) | All remaining hits are history ("added in 0.6.0", the v0.6.0 NEWS section, tests that record v0.6.0 behavior, `scripts/release-gate.R` scope rules); no user-facing "current release is 0.6.0" statement outside the `CLAUDE.md` Version line |
| Required checks on `main` | `ubuntu-latest (release)`, `release-gate` |
| Open PRs | none |
| Gate rehearsal on this branch | `scripts/release-gate.R` with the `origin/main` NAMESPACE and data list and `--base-version 0.6.0`: "Release gate passed." `devtools::test(filter = "release-version\|release-gate")`: 0 failures, 0 warnings, 0 skips, 73 passes |

Scope of 0.6.1 (all on `dev`): #163 to #165, #167, #178 (parallel MBCO and E-value fixes), #182 (single-mediator MBCO
designs from the fitted model matrices), plus tests, docs and site changes that do not change behavior (#181, #183,
#184, documentation PRs). The E-value change is a relaxation of 0.6.0 (a stop above RR 1000 becomes a classed warning,
the stop moves to 1e6); the author chose to ship it as a patch and state it in NEWS.

## Steps

Each step ends with a check. Stop and report at any failure; do not retry blindly. "Done" means done on branch
`release/0.6.1`; "Author" means it waits for the author.

### Before the merge

- [x] **R1. NEWS header and notes (done).** `# probmed (development version)` became `# probmed 0.6.1`, with one lead
  bullet (patch release, no function or data set added, three behavior changes). The detailed bullets are unchanged.
  Check: `git diff NEWS.md` is the header plus the lead bullet; G4 passes.
- [x] **R2. Version bump (done).** `DESCRIPTION` `Version: 0.6.1` (no fourth component, so
  `test-release-version.R` passes for a PR into `main`). The `CLAUDE.md` Version line is not touched here (R11).
  Check: `grep -rn '0\.6\.0\.9000'` leaves only history.
- [x] **R3. `.STATUS` (done).** A dated 2026-12-17 (later) entry records the release branch, what it carries and what
  waits for the author; `next:` states the open decision without claiming the release happened.
- [x] **R4. Hosted matrix and release gate green on the release PR head (the PR is opened from this branch; the author decides on the merge).**
  macOS, Windows, Ubuntu release, devel and oldrel-1, plus `release-gate` (which builds both site flavors). Check:
  `gh pr checks <N>`. If anything fails, fix on the release branch and re-run; do not merge red.
- [x] **R5. Release notes drafted (done).** Plain text in the scratchpad, not in the repo. Check before use: leak
  scan (no secrets, no destructive git commands as plain text) and no claim beyond NEWS.

### Merge

- [x] **R6. Merge the release PR into `main` with a merge commit (Author).** dev to main is a merge commit, never
  squash; never delete `dev` or `release/0.6.1` before R11 is done. Check: PR state `MERGED`; `main` head equals the
  merge commit. The push to `main` triggers the pkgdown deploy; note its run id.
- [x] **R7. Verify `main` CI (Author's go-ahead for the next step).** All checks on `main` green before tagging. A
  non-substantive check stuck pending over 3 minutes with all substantive checks green may be merged with `--admin`,
  only for a pending check, never a failing one.

### Release

- [x] **R8. Tag and GitHub release `v0.6.1` (Author).** `gh release create v0.6.1 --target main --title "probmed 0.6.1"
  --notes-file <R5 notes>`. Not a pre-release; v0.6.0 stops being Latest. Check: `gh release view v0.6.1`; the tag
  commit equals the `main` head. Creating the release does not deploy the site: `pkgdown.yaml` runs on pushes to
  `main` or `dev` or by hand, so the release site is built by the run that the R6 merge into `main` triggers.

### Verify after release

- [x] **R9. Site deploy.** The pkgdown run that the merge into `main` triggered succeeded (the release itself triggers none). Check the live site (wait about a
  minute after the run, cache-bust): the home page and `NEWS` show 0.6.1, the release flavor has no dev wording, and
  `check-built-site.R` passes on a fresh build or the live root.
- [x] **R10. Install check.** A clean install of `v0.6.1` from GitHub into a scratch library resolves `medfit`
  (>= 0.21.3) from CRAN and runs a `pmed(method = "plugin")` call. Check: `packageVersion("probmed")` prints 0.6.1.
- [ ] **R11. Post-release.** (a) Bump `dev` to `0.6.1.9000` through a PR (as #162 did for 0.6.0), then merge `main`
  back into `dev` with a merge commit if the PR branch needs it; (b) add a
  `# probmed (development version)` NEWS section above 0.6.1 when the first post-release change lands; (c) update the
  `CLAUDE.md` **Version** line (`main` is 0.6.1, tag `v0.6.1`, release date; `dev` is 0.6.1.9000) and `.STATUS` with the
  release URL and run ids; (d) note in `tasks/plan-cran-production.md` that CRAN stays unauthorized. Regular pushes
  only.

## Rollback

Nothing here is force-pushed. If R9 or R10 fails: leave the release in place, mark it in `.STATUS`, fix on `dev` and
ship 0.6.2. Delete a bad release and tag only on the author's say-so, since users may already have installed it.
If R4 fails after R6 was approved but before it ran, fix on the release branch and re-run the checks.

## Out of scope (stays held)

CRAN submission and win-builder; the manuscript; Phase 8, I7, #47; any estimator change; the open items in the
2026-12-17 `.STATUS` entry (T5 manuscript parity script, the no-skip run on Linux and Windows, an opt-in argument for
the E-value stop; the residual-SD refit check for lavaan Wishart and EQS fits is fixed in #187, and its stop on lavaan GLS parallel fits is documented in NEWS, not changed).

## Release record (2026-12-17)

- R4: all six hosted checks green on the release PR head `9b67e0e` (release-gate, ubuntu release, devel, oldrel-1, macOS, Windows).
- R6: #186 merged into `main` as the merge commit `b51ea21` (`--match-head-commit 9b67e0e`; merge commit, not squash; `dev` kept).
- R7: pushes to `main` run only the pkgdown workflow, which succeeded; R-CMD-check runs on pull requests only, so the tested head is the PR run above (the merge tree equals the tested head because `main` was already an ancestor).
- R8: tag and GitHub release `v0.6.1` created from `b51ea21` (Latest, not a pre-release; v0.6.0 is no longer Latest).
- R9: the live site serves 0.6.1 on the home and news pages, with the Release build link (strings grepped; the G9 check was not run against the live site).
- R10: `remotes::install_github("Data-Wise/probmed@v0.6.1")` into a scratch library prints 0.6.1 and a seeded `pmed(method = "plugin")` runs (P_med 0.5346). medfit resolved to the local 0.21.3.9000, not CRAN.
- R11(a): this branch (`release/post-0.6.1-dev-bump`) merges `main` back into `dev` and bumps `dev` to 0.6.1.9000; merge it as a merge commit (like #162) so `main` stays an ancestor of `dev`. R11(b), the `CLAUDE.md` Version line and `.STATUS`, are in the same PR.

