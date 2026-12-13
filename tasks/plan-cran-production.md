# CRAN release plan: core-only probmed from a `production` branch

## Production review for PR #102

Production integration requires a clean review and passing checks on the
revised head. CRAN submission and release remain on hold. The evidence
below supersedes the November sequence through C4.

The five hosted jobs passed at `4775b30`. The subsequent PR review found
four documentation issues. Commit `7c87695` restores bootstrap caveats
and the upgrade notice, selects the production branch for installation
and links to the online guides. Five new archive checks failed on the
previous archive and passed on the revised Linux build. Earlier hashes
identify historical builds only.

### Initial review on 2026-12-13

Opus reviewed `577338b..fd90c41` against dev input `b8af169`. The disposable
build passed 21 checks, but they missed research content in a retained article.
The snapshot then used older exclusions. Phase 5 reconciled both paths.

### Phase 1 and 2 verification on 2026-12-13

The initial probes at `9e80092` reproduced the five review findings.
Packaging commit `1fdb3d0` used dev input `b8af169` for both build paths.

- `bash scripts/cran-core/regression.sh safety` passed all 11 cases.
- `bash scripts/cran-core/regression.sh content` passed the clean control
  and missed three planted defects.
- `bash scripts/test-cran-core.sh b8af169` passed independent regeneration,
  second-pass idempotence and 21 existing checks. Content coverage is partial.
- Adding `--baseline` failed six archive checks and one installation check.
  This failure established the original snapshot drift.

### Harness review and phase 3–4 evidence

Local packaging commit `1a76eba` used trusted input `b8af169`. All 38
regression probes and 30 harness checks passed. The four shipped guides
exclude the validation article. Both offline scorers ran from source.
Clean archive and installation controls passed. Eight separate mutations
of disposable copies failed on the intended paths.

Sonnet reviewed six files before the final edits and found no blocker.
Its static review skipped the documentation generator and content probes.
Local runs covered both. Keep the isolated library check strict. The broad
sensitivity filter matched no current page. Investigate future matches
before allowing exceptions.

### Phase 5 verification on 2026-12-13

The local dev-based input `11dbaac` includes the print fix `0e242df`.
The balanced binary example failed six output assertions before the fix.
Both print and summary now give ties half weight. No estimator changed.

Harness `5662613` rejected the stale snapshot at `.Rbuildignore`.
Candidate `571ce52` matches fresh output. Run both commands from that
commit with the local input available. Set `PROBMED_KEEP_ARTIFACTS=1`
to keep private copies of the checked files.

```sh
bash scripts/test-cran-core.sh 11dbaac
bash scripts/test-cran-core.sh 11dbaac --baseline
```

The generated and committed builds passed 38 and 36 checks respectively.
Both rejected all eight mutations at the expected paths. The package inputs
matched byte for byte. Of 117 archive files, only the build timestamp in
`DESCRIPTION` differed. The CRAN comments are drafts pending release checks.

- Committed snapshot archive SHA-256
  `9e14e0a285152e70e65f9170720953d4fbfd6f71a26689e1b8502b0168479e62`
- Regenerated archive SHA-256
  `bb8756baf7138d727f11cf0881009fbc75c4f13171769b141d64bab360aca9f1`

On macOS with R 4.6.2 and medfit 0.21.3.9000, the committed archive
passed R CMD check with no errors, warnings or notes. The package tests
passed 367 expectations. Both files with skips passed from source (34
expectations). The core site scan covered 71 pages and 67 article links.

The dev suite passed 5,399 expectations across 415 tests. It started
before the homepage metadata edit. All 83 site assertions passed again
after that edit. Both rendered development pages show the corrected score.

### Phase 6 verification on 2026-12-13

Opus reviewed `577338b..b2eac5c` and the pending installer fix. It found
one high, two medium and three low issues. The following checks cover
the corrections. Opus has not reviewed the revised snapshot.

- PR #101 merged the tie-aware print fix into dev. The new input
  `74036d0294826a50b801210288ca2bf46af2cb98` has the same tree as `11dbaac`.
- The harness checks README installation by R version, supports both
  SHA-256 tools and creates fixtures without `git init -b`.
- The generator drops unused LazyData, trims MBCO coverage claims and
  rejects missing first-pass documentation anchors. New tests also
  corrupt installed help, metadata and the file inventory.

Run from snapshot `7f4587c8726651abc704c8c5425f93b56e8038ea`.

```sh
bash scripts/cran-core/regression.sh all
bash scripts/test-cran-core.sh 74036d0
PROBMED_KEEP_ARTIFACTS=1 bash scripts/test-cran-core.sh 74036d0 --baseline
```

All 41 probes passed. On macOS R 4.6.2 and Linux ARM64 R 4.5.3 and
4.6.2, regeneration passed 43 checks and the snapshot passed 41.
Each run rejected 12 defects and verified isolated installation,
exports and seeded bootstrap parity. Both offline scorers passed.
The macOS builds differed only in the packaging timestamp.

- Snapshot `probmed_0.5.0.tar.gz` SHA-256
  `2d2dc8868c7fd619c10ccb051694114cd726d3870f28cb39f893cb7a511187f6`
- Regenerated archive SHA-256
  `6a0a9a9047f1383844c6c44d486839e2694810f00f708d967d434dffd77bd4cb`

On macOS with medfit 0.21.3.9000, all 409 source expectations passed
across 112 tests without warnings or skips. The local site scan covered
71 pages and verified 67 article links. Coverage reached 98.08% overall
and 100% in `R/compute-core.R`. Local `--as-cran --no-manual` reported
zero errors, zero warnings and one expected new-submission note.
It passed 367 expectations and skipped two tests covered from source.

The same snapshot archive passed offline `R CMD check --no-manual`
on Linux ARM64 with medfit 0.21.3 and R 4.4.3, 4.5.3, 4.6.2 and
devel r90732. Each reported OK, 371 passes and one source-only skip.
These local runs leave the hosted matrix and author approval pending.

### Focused review and revised candidate on 2026-12-13

Opus 5.5 approved `3d37290` and snapshot `7f4587c` with no open findings.
It confirmed all six corrections. Commit `b4b1829` implements its follow-up
suggestions. The harness rejects dev inputs marked as generated, tests a
changed bootstrap draw, logs dependency versions and uses `git checkout`
for its detached fixture. The only package change was a comment clarifying
that MBCO intervals can be conservative. Parsed R code is identical.
Opus did not review the follow-up commit.

Use the phase 6 commands above at `b4b1829` with the same dev input.
All 42 probes passed. On each of the three build environments, fresh
generation passed 44 checks and the snapshot passed 42. Each rejected
all 13 planted defects. The macOS archives matched apart from the
packaging timestamp. The revised snapshot archive SHA-256 is
`436cbbda94bbfbad04b6cdfc4b0f626d1c62903d356f07800a30f4d530f98a90`.

All 409 source expectations passed across 112 tests in 211 seconds.
The site scan verified 71 pages and 67 article links. Coverage was
98.08% overall and 100% in `R/compute-core.R`. All four Linux checks
passed on the revised archive. Both additional `--as-cran` checks
reported zero errors, zero warnings and one note each. macOS reported
a new submission. Offline Linux R 4.5.3 could not verify the time and
had remote incoming checks disabled. Hosted checks, win-builder and
author approval remain pending.

### Local remediation in order

- [x] **1. Reproduce all five findings.** Start with disposable copies and
  synthetic markers. Demonstrate the retained article, a missed marker in
  permitted prose, snapshot drift, unsafe invocation and incorrect attribution
  of dirty scripts. Include an unexpected file under `inst/results/`. Verify
  that each new test fails for the intended reason before changing code.
- [x] **2. Protect inputs.** Run destructive generation only in fresh,
  explicitly marked temporary fixtures. Reject detached, unexpected or dirty
  inputs before writes. Verify sentinel files survive refused invocations.
  Pin the source and packaging commits, extract scripts from those commits
  and record both IDs. Check repeatability and second-pass idempotence.
- [x] **3. Repair the core documentation.** Exclude
  `technical-note-validation.qmd`. Repair the estimand article link and
  pkgdown index. Clean the introduction and word list. Remove excluded
  sections by boundaries. Preserve core examples and MBCO tests. Keep
  offline scorer tests with their fixtures outside the archive.
- [x] **4. Verify delivered files.** Require explicit inventories for R
  modules, articles and installed assets. Reject unexpected or missing files.
  Run the source and link guards in the harness. Scan help, metadata,
  rendered HTML, archive `inst/doc`, installed `doc` and the vignette index
  for excluded content and links regardless of case. Inspect rendered pages.
  Confirm every planted defect is caught and a clean control passes.
- [x] **5. Reconcile the candidate.** Generate the snapshot locally on the
  isolated branch. Compare its package files with fresh output. Require both
  `bash scripts/test-cran-core.sh 11dbaac` and the same command with
  `--baseline` to pass on the committed candidate. Retire stale claims in
  both CRAN comments files. Record the exact checked archive hash.
- [x] **6. Recheck and review.** Run the full core suite, offline tests,
  isolated installation, export and bootstrap comparisons, pkgdown and
  R CMD check. Record R and medfit versions. Request independent Opus review
  of the final commit and artifact evidence. Fix blockers and repeat checks.

Stop on any unresolved finding, unexpected file or mismatch. A production
merge does not authorize deployment, release or submission.

## Historical scope and decisions from 2026-11-30

Authorized by the author 2026-11-30: a CRAN release of the work that is **not** tied to unsubmitted manuscript
results. The pmed manuscript (single-mediator `pmed()`, going to arXiv first) is in scope. The `pmed-modern`
results (Wasserstein, Sobol, gauge, incremental, rg-flow) and parallel mediation are not.

Decisions (2026-11-30): the branch is named `production` (renamed from `cran-core` after the branch-model brainstorm); it is script-derived from `dev`, never hand-edited or merged back, with `dev` as the experimental line and `main` as the GitHub release line (`main` still drives the pkgdown site); parallel mediation is excluded;
the earlier wording follows. Original wording: mechanism is a `production` branch with `dev` unchanged; parallel mediation is excluded;
the GitHub v0.4.2 release (`tasks/plan-release-0.4.2.md`, PR #73) ships first, CRAN follows from `production`.
Submitting to CRAN is irreversible (the name and the first release are public); **each submission step needs the
author's explicit go-ahead at that moment**, even though the release is authorized in principle.

Read-only inventory, 2026-11-30: none of `compute-core`, `compute-bootstrap`, `compute-mbco`, `methods-pmed`,
`support-guard`, `standardize`, `separation`, `classes`, `generics` references a modern-estimand function or
`corner.R`. The cut is by file, plus one method edit.


## Branch model (author decision 2026-11-30)

| Branch | Holds | Fed by | Rule |
|---|---|---|---|
| `main` | GitHub release line, everything (v0.4.1 today) | `dev`, merge commit | Unchanged; PR only; drives the pkgdown site |
| `dev` | Integration, including the experimental estimators | `feature/*` | Unchanged |
| `production` | Core `pmed()` only, CRAN-bound | regenerated from `dev` by `scripts/make-cran-core`; never merged back | A guard test fails the build if any modern-estimand file or function name exists |

Added steps and cautions from the brainstorm:

- [ ] **C1b. Guard in CI for `production`.** The guard test from C1 also runs on any PR to `production`.
- [ ] **C4b. Site note.** The public site (built from `main`) documents estimators that the CRAN package will not contain. Before CRAN submission add a plain "GitHub only, not in the CRAN release" note to the experimental pages and the home badge, so a CRAN user who follows the package URL is not misled. PR #72's labels say "experimental" only.
- [ ] **C15b. NEWS statement.** The modern estimators are already public in the GitHub releases v0.3.0 to v0.4.1. `production` keeps them off CRAN; it does not unpublish them, and NEWS says so.
- Document in `CLAUDE.md` that `production` is not the pkgdown deploy branch.

## What the CRAN core keeps and drops

| Keep | Drop from the CRAN build |
|---|---|
| `pmed()` for formulas and `medfit::MediationData`; `PmedResult`; `extract_mediation` (re-export) | `sobol-pmed.R`, `gauge-pmed.R`, `wasserstein-pmed.R`, `wasserstein-observed.R`, `rg-flow.R`, `incremental-pmed.R`, `incremental-sensitivity.R`, `corner.R`, `sensitivity.R` |
| Methods `plugin`, `parametric_bootstrap`, `nonparametric_bootstrap`, `mbco`, `model_bootstrap` | `compute-parallel.R`, `compute-parallel-mbco.R` and the `ParallelMediationData` method in `methods-pmed.R` |
| `compute-core`, `-bootstrap`, `-mbco`, `-mbco-verified`, `-model-bootstrap`, `support-guard`, `separation`, `standardize`, `methods-print`, `classes` (`PmedResult` only), `generics` | exports: `GaugePmedResult`, `IncrPmedResult`, `PmedSensitivity`, `RgFlowResult`, `SobolPmedResult`, `WassersteinPmedResult`, `g_hat_eif`, `incr_pmed`, `incr_sensitivity`, `pmedW_dr`, `pmedW_md`, `pmed_sensitivity`, `rg_coarse_grain`, `rg_flow_contrast`, `sinkhorn_div`, `sobol_from_theta`, `sobol_pmed`, `ward_residual`, `wasserstein_pmed` |
| Data and articles needed by the core only | `multilevel_designs`, their tests, help pages and the articles `gauge-residual`, `incremental-pmed`, `modern-estimands`, `parallel-mediation`, `sensitivity-analysis` |

## Open question the build must answer first

The version number. GitHub v0.4.2 contains the modern estimators, so CRAN cannot also be "0.4.2". Proposal: the
CRAN core is **0.5.0**, with NEWS stating plainly that it is the core of 0.4.x. Confirm with the author at C0.

## Steps

Each step ends with a check. Stop and report at any failure.

### Setup (needs the author's explicit request for the worktree)

- [ ] **C0. Confirm the version and create the branch.** Ask for the version (0.5.0 proposed) and for permission to create a worktree `~/.git-worktrees/probmed/cran-core` on `production` from `main` after the GitHub 0.4.2 release (R8 in the other plan). Check: `git worktree list`; branch is not `main` or `dev`.
- [ ] **C1. Build script.** `scripts/make-cran-core.R` (or `.sh`) that applies the table above deterministically: delete files, strip exports and `Collate`/`importFrom` lines, remove the `ParallelMediationData` method, drop `Suggests`/`Imports` that only the dropped code used, regenerate `NAMESPACE` and `man/` with roxygen2 7.3.3 in an isolated library (8.1.0 rewrites unrelated Rd), and set the version. Test first: a guard that fails if the built tree contains any dropped function name. Check: running it twice yields no diff.

### Verify the core

- [ ] **C2. Estimand gate.** `test-pmed-estimand.R` (closed form, c'-invariance, IE = a*b) and the core test files pass on the built tree. Core coverage stays above 90%, with 100% for the P_med core; run `covr` with `NOT_CRAN=true`.
- [ ] **C3. No dangling references.** `grep` of `R/`, `man/`, vignettes, README and `inst/` for every dropped function name returns nothing; `R CMD check` reports no undocumented or missing-export problems.
- [ ] **C4. Docs for the core only.** README, `_pkgdown.yml` (reference index, articles, navbar) and the Start page name only core functions. The modern-estimand badge and the verification table are removed from this build; nothing implies they exist. No claim beyond the manuscript: MBCO coverage stays scoped to the calibrated design.
- [ ] **C5. `R CMD check --as-cran`** on the built tarball (with vignettes) on R release: 0 errors, 0 warnings. Read each NOTE. Expected: "New submission". Check: the status line and the counts.
- [ ] **C6. Hosted matrix.** Open a PR from `production` to a throwaway integration base or run the workflow on the branch, so all five hosted jobs pass on the exact head (CI normally runs only on PRs to `main`; use a draft PR to `main` that is never merged).

### CRAN-specific gates (the open P7 and P8 tasks)

- [ ] **C7. win-builder** release and devel on the exact tarball; read both emails (the earlier 0.4.2 upload had no reply after 2 hours, so confirm the mailbox path or use the win-builder results page).
- [ ] **C8. Vignettes on CRAN machines.** `VignetteBuilder: knitr, quarto` needs quarto on the check machines. Decide: keep quarto, or switch the few core articles to `knitr::rmarkdown`. Check: build the vignettes without quarto on `PATH`.
- [ ] **C9. `Description` field and metadata.** Rewrite to CRAN style (what it does, method, reference to the manuscript once it has an arXiv ID); check `Authors@R`, `License`, `URL`, `BugReports`; confirm the maintainer address receives mail.
- [ ] **C10. `cran-comments.md`.** Replace the draft with the real results from C5 to C7: test environments, the status line, the new-submission NOTE, no downstream dependencies. Every claim must come from a run.
- [ ] **C11. Reference.** If the arXiv ID exists by then, cite it in `DESCRIPTION` and `inst/CITATION`; if not, do not cite a preprint that does not exist.

### Submit (explicit go-ahead required at each of these)

- [ ] **C12. Final author review.** The author reads the built tarball's `DESCRIPTION`, `NEWS.md`, help index and `cran-comments.md`, and approves this exact tarball (record its SHA-256).
- [ ] **C13. Submit** via the CRAN web form with that tarball. Record the date and the confirmation. Respond to the maintainer confirmation email.
- [ ] **C14. Handle the reviewer reply.** Fix on `production`, rebuild with the script, rerun C5 to C7, and resubmit only with the author's go-ahead.
- [ ] **C15. After acceptance.** Tag `cran-v0.5.0` on `production`, update `.STATUS` and README install instructions, and decide the long-term home of the modern estimators (the same package once `pmed-modern` is published, or a companion package).

## Risks

| Risk | Mitigation |
|---|---|
| Two lines of development drift apart | the build script is the only way the CRAN tree is produced; rerun it after each `dev` change that touches the core |
| A dropped function is still referenced somewhere | C3 grep and the guard test; `R CMD check` for undefined exports |
| Wasserstein, Sobol and the others are already public in GitHub v0.3.0 to v0.4.1 | CRAN cannot unpublish them; this plan only keeps them out of CRAN. State it plainly in NEWS |
| CRAN rejects the package or the name | resubmit from `production`; the name is not final until accepted |
| Quarto vignettes fail on CRAN machines | C8 |
| A claim in docs outruns the manuscript | C4; the author reviews at C12 |

## Out of scope

The modern estimators (until `pmed-modern` is published), parallel mediation, the manuscript itself, Phase 8, I7 and #47.
