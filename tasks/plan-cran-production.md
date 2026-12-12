# CRAN release plan: core-only probmed from a `production` branch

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
  **Decided 2026-11-30: keep quarto.** Tested with a planted failing chunk (`#| eval: true`, `stop()`): with quarto on `PATH`, `R CMD check --as-cran` fails the rebuild step (defect caught); without quarto it reports OK because it skips the rebuild and uses the prebuilt `inst/doc`. A manual `tools::buildVignettes()` without quarto does fail. Not tested: how CRAN's own flavors treat quarto vignettes. Most core chunks are `eval: false`, so the vignettes are nearly static.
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
