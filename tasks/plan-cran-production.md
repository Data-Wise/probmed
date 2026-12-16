# CRAN release plan: core-only probmed from a `production` branch

> **Update 2026-12-15 (later):** 0.6.0 is released on `main` and GitHub (tag `v0.6.0`); it is not on CRAN. `dev` carries later fixes for the parallel inference (#163), so a CRAN candidate would be built from `main` after a 0.6.1. Before any CRAN step, ADR-004's readiness list applies (the dependency delta with each optional package absent, a Quarto rebuild of both added articles with evidence that their chunks ran, examples and run time of the new help pages, `cran-comments.md`).
>
> **Update 2026-12-15:** ADR-004 releases the core plus the restored sensitivity tools, parallel mediation and `multilevel_designs` on `main` from `dev`. A CRAN candidate built from `main` after that release would carry them, but the CRAN scope is not decided and needs the author's go-ahead and ADR-003's publication condition. The body below still describes the retired core-only `production` track. CRAN submission stays on hold until the author says otherwise at the time.
>
> **Update 2026-12-14:** `main` is now core-only, and the `production` branch and `codex/cran-eight-core` were deleted from `origin` (both tips are in the local research repository). Build any CRAN candidate from reviewed `main`. The steps below that mention `production` or `scripts/make-cran-core.sh` are historical and need rewording when a candidate is planned. The submission and win-builder holds are unchanged.

[ADR-003](../docs/decisions/ADR-003-core-and-experimental.md) governs new public distribution. This plan covers the
CRAN archive and its separate verification and submission gates. Archive
regeneration, win-builder uploads, and CRAN submission remain on hold.

## Branch model

| Branch | Role |
| --- | --- |
| `main` | GitHub releases and Release site source |
| `dev` | Integration and Development site source |
| `production` | Generated CRAN core, held at the existing freeze. Never merge it into `dev` or `main`. |

Prepare any new candidate from reviewed `dev` and preserve the core fixes
merged in [PR #116](https://github.com/Data-Wise/probmed/pull/116). Generate
`production` with the build script. Verify the exact export set and package
contents, including shared S7 dispatch and installed data. Public site,
registry, and historical-ref decisions follow ADR-003 on their own approval
path.

## What the CRAN core keeps and drops

This table records the original cut. Treat it as historical inventory. Use
an archive allowlist and the current source inventory for a future candidate.

| Keep | Drop from the CRAN build |
|---|---|
| `pmed()` for formulas and `medfit::MediationData`; `PmedResult`; `extract_mediation` (re-export) | `sobol-pmed.R`, `gauge-pmed.R`, `wasserstein-pmed.R`, `wasserstein-observed.R`, `rg-flow.R`, `incremental-pmed.R`, `incremental-sensitivity.R`, `corner.R`, `sensitivity.R` |
| Methods `plugin`, `parametric_bootstrap`, `nonparametric_bootstrap`, `mbco`, `model_bootstrap` | `compute-parallel.R`, `compute-parallel-mbco.R` and the `ParallelMediationData` method in `methods-pmed.R` |
| `compute-core`, `-bootstrap`, `-mbco`, `-mbco-verified`, `-model-bootstrap`, `support-guard`, `separation`, `standardize`, `methods-print`, `classes` (`PmedResult` only), `generics` | exports: `GaugePmedResult`, `IncrPmedResult`, `PmedSensitivity`, `RgFlowResult`, `SobolPmedResult`, `WassersteinPmedResult`, `g_hat_eif`, `incr_pmed`, `incr_sensitivity`, `pmedW_dr`, `pmedW_md`, `pmed_sensitivity`, `rg_coarse_grain`, `rg_flow_contrast`, `sinkhorn_div`, `sobol_from_theta`, `sobol_pmed`, `ward_residual`, `wasserstein_pmed` |
| Data and articles needed by the core only | `multilevel_designs`, their tests, help pages and the articles `gauge-residual`, `incremental-pmed`, `modern-estimands`, `parallel-mediation`, `sensitivity-analysis` |

## Frozen candidate

The existing `0.5.0` archive is held. It predates the core fixes in PR #116.
Record source provenance, checks, and the checksum for any later candidate
separately from the frozen archive.

## Steps

Each step ends with a check. Stop and report at any failure.

### Candidate setup

- [ ] **C0. Prepare an authorized candidate.** Use an isolated worktree from reviewed `dev`. Record its source revision and confirm the package version before generation. Record the provenance of `production` and the frozen archive: fetch `origin/production` (the local branch was 32 commits behind on 2026-12-14), then write down its revision, the archive path and its SHA-256.
- [ ] **C1. Generate and verify the core.** Inventory the tracked source
  at the `dev` revision recorded in C0. Review allowlists for the generator's
  package inputs and the expected source tarball contents. Use those
  allowlists to scope `scripts/make-cran-core.sh` from `production`. Remove
  excluded methods, registrations, and dependencies. Regenerate
  `NAMESPACE` and `man/` with
  roxygen2 7.3.3 and set the confirmed version. Verify that generation is
  deterministic, the tarball matches its allowlist, and the namespace has
  exactly the three core exports with the supported S7 registrations.
  Generator constraints observed on 2026-12-14 (reproduce before relying on
  them): the scripts and `test-core-only.R` exist only on `production`, not
  `dev`; `make-cran-core.sh` refuses to run outside a scratch fixture and
  defaults the version to 0.5.0 when given no argument; nothing writes the
  result back to `production`; and a run against current `dev` failed in
  `docs.R` on a missing `@keywords internal` anchor. Fix the generator and
  its fixture on `production` first, with its own test.
- [ ] **C1b. Guard in CI for `production`.** The guard test from C1 fails the build if any dropped file or function name exists, and it also runs on any PR to `production`. Run it on the exact candidate before distribution.

### Preserve and remove (each step needs the author's go-ahead)

Order matters: R1 and R2 come before any removal.

- [x] **R1. Create the research backup (done 2026-12-14).** Make the standalone local repository with no push remote. It must include unpushed local branches, `inst/sim` and ignored research inputs. Record the location and an inventory (branches, file counts, checksums). Done: mirror with 158 refs plus 423 ignored files in one age-encrypted archive (SHA-256 `ba6dbd21...4405`); the off-machine copy is still to do.
- [x] **R2. Verify an independent restore (done 2026-12-14).** Restore into an empty directory, check the inventory, rerun one simulation or test from it, and record the evidence. Evidence: refs, checksums, stash and branch tips match; `fsck` is clean; `inst/sim` restores 264 files; `test-pmed-estimand.R` passes on the restored `dev` (8 tests, 0 failed). Recorded in `.STATUS`.
- [ ] **R3. Site removal and deploy lock.** `pkgdown.yaml` deploys with `clean: false` to the root of `gh-pages`, so removed pages persist. The retained v0.4.2 tag carries its own copy of that workflow (`release: published`, `workflow_dispatch`, `contents: write`, deploy to the `gh-pages` root), and a run from an old ref uses the workflow file at that ref, so a guard added only to current branches never runs there. Acceptance gates:
  - Deploy authorization that historical workflow revisions cannot satisfy: for example, a protected deployment environment or ruleset that allows `gh-pages` writes only from named current branches and refuses tag refs. Record the mechanism.
  - Test that an old-ref run (a `workflow_dispatch` from the v0.4.2 ref) cannot write to `gh-pages`. Run it before removing any page.
  - Explicit removal of the extension pages, then a guard on current branches that blocks a deploy whose source still has them.
  - Representative old URLs, `llms.txt` and `sitemap.xml` match the live result after removal.
- [ ] **R4. Source cutover and registry.** Cut over `dev`, then `main` (the order matters; r-universe tracks `main`). On 2026-12-14 `origin/main` still exports `sobol_pmed` and `wasserstein_pmed`, so GitHub installs and registry builds expose the extensions regardless of the site. Acceptance gates:
  - From the exact revision of each public branch, `NAMESPACE` has exactly the three core exports and the package contents have no extension files, help pages, data or vignettes.
  - A fresh install from each branch (`pak::pak("Data-Wise/probmed@<branch>")` in an empty library) loads, runs `pmed()`, and exposes no extension function.
  - r-universe: the open registry decision (ADR-003 decision 3) is applied, and the resulting artifact is checked against the same export set.
  - The cutover is its own reviewed PR per branch and starts only after R1 and R2.
- [ ] **R5. Public docs.** Update the README, project `CLAUDE.md` and `scripts/cran-core/NEWS.md`, which still describe the extensions or point CRAN users to releases that contain them. Acceptance gate: after R3 and R4, a repo-wide `grep` for every dropped function name in the README, `CLAUDE.md`, `NEWS.md`, the site source and `scripts/cran-core/NEWS.md` finds only the intended historical-release statement (C15b).

#### R3 design: deploy lock (drafted 2026-12-14; settings are applied by the author)

State observed read-only on 2026-12-14. `pkgdown.yaml` pushes to `gh-pages` as `GITHUB_TOKEN` with job-level `contents: write`, and the v0.3.0, v0.4.0, v0.4.1 and v0.4.2 tags carry workflows that do the same. `gh-pages` has no protection; the only ruleset is `protect-dev-from-deletion`; the `github-pages` environment has a custom branch policy, but the deploy job does not reference it, so it gates nothing; the repository default for workflow permissions is read, which a job-level `permissions` block overrides. A guard inside any workflow file cannot stop an old-ref run, because that run uses the old file. The lock therefore sits on the receiving branch.

- **Ruleset on `gh-pages`.** Block updates to `gh-pages`, with a bypass for one deploy key only. `GITHUB_TOKEN` pushes, which every old workflow file uses, are rejected. Confirm in the ruleset UI that a deploy key is accepted as a bypass actor before relying on it.
- **Protected environment.** Store the deploy key as an environment secret whose deployment policy allows only `dev` and `main`. An old workflow file does not reference the environment, so it cannot read the key.
- **Current workflow.** `pkgdown.yaml` is changed to run the job in the `pages-deploy` environment, pass `ssh-key: ${{ secrets.DEPLOY_KEY }}` to both deploy steps, and drop write permission for `GITHUB_TOKEN`. The `release: published` trigger is removed, because a tag ref is not allowed by the environment and a push to `main` already builds the release site. Land that change first and confirm one successful `dev` deploy while `gh-pages` is still unlocked, then apply the prod lock, then remove any page. The `main` path cannot be exercised before the next push to `main`; if it fails after the lock, fix the workflow, and the lock stays.
- **Page removal.** A separate reviewed change removes the extension pages from `gh-pages` (root and `dev/`), with a guard on current branches that fails a build whose source still has them.
- **Limits.** Repository admins can always bypass a ruleset, so this protects against old refs and accidents, not against the maintainer. Applying the ruleset and environment is the author's action, never a session's: use a dry-run script first, as for any branch-protection change.

Safe test (no production write). `.github/workflows/r3-lock-test.yaml` fires only on pushes of refs named `r3-lock-test-*` and can only write to the throwaway branch `gh-pages-lock-test`. Dispatch is not used, because `workflow_dispatch` needs the workflow on the default branch (`main`).

1. Apply the test target: `scripts/r3-deploy-lock.sh apply --target test --apply`.
2. **Check A, token push rejected.** Push a throwaway tag, `r3-lock-test-token-1`, at a commit that contains the test workflow. The `token-push` job pushes a fast-forward commit as `GITHUB_TOKEN` to `gh-pages-lock-test`. Expected: the ruleset rejects it and the job passes.
3. **Check B, environment gate.** Push a throwaway branch, `r3-lock-test-nokey`. The `key-push` job needs the `pages-deploy` environment. Expected: the run is refused the environment because the branch is not in its policy.
4. **Check C, key push accepted.** Allow one throwaway branch temporarily with `scripts/r3-deploy-lock.sh env-branch add r3-lock-test-key --apply`, push that branch, and expect the deploy-key push to be accepted. Then remove the policy with `env-branch remove r3-lock-test-key --apply`.
Result (2026-12-14): all three checks passed. A: token push rejected (run 49439845505, `GH013`). B: unlisted branch refused the environment (run 49440324919). C: deploy-key push accepted, bypassing the ruleset (run 49440573118). The test workflow, ruleset and throwaway refs were then removed; the environment, `DEPLOY_KEY` secret and deploy key remain. The `pkgdown.yaml` change merged first (#123) and a `dev` deploy through the key succeeded (run `49441357890`); the prod lock `r3-lock-gh-pages` was then applied (2026-12-14). Open: confirm the first deploy after the lock (the action force-pushes), exercise the `main` path on the next push to `main`, and remove the extension pages.

5. Record the three run results, then run `scripts/r3-deploy-lock.sh cleanup-test --apply` and delete the workflow file. Do not dispatch a real v0.4.2 deploy as the test, because it would publish to production.

This tests the identity every old workflow uses. A real old-ref dispatch is the final check only after the removal, and only if the author chooses to run it.

#### R4 allowlist (proposed, 2026-12-14; review before any cut)

The production generator (`scripts/make-cran-core.sh` on `production`) is the reference for the CRAN tarball, but it targets that tarball and refuses to run outside a scratch fixture. `dev` and `main` need their own reviewed allowlist, because they also keep the pkgdown site, the site guards and the research tooling. Proposed:

- **Exports:** `NAMESPACE` has exactly `pmed`, `PmedResult` and `extract_mediation`. Today it has 26 exports.
- **Remove `R/`:** `sobol-pmed.R`, `gauge-pmed.R`, `wasserstein-pmed.R`, `wasserstein-observed.R`, `rg-flow.R`, `incremental-pmed.R`, `incremental-sensitivity.R`, `corner.R`, `sensitivity.R`, `sensitivity-catalog.R`, `sensitivity-probability.R`, `compute-parallel.R`, `compute-parallel-mbco.R`, `data.R`. Keep the other 16 files, remove the `ParallelMediationData` method from `methods-pmed.R`, and rewrite `.onLoad` in `zzz.R`.
- **Remove data:** `data/multilevel_designs.rda` and `data-raw/multilevel_designs.R`.
- **Remove tests:** the helper and test files for the dropped code (`helper-parallel.R`, `helper-rg.R`, and the `test-` files for gauge, incremental, parallel, rg-flow, sensitivity, sobol, wasserstein, sensitivity-catalog, sensitivity-probability and the multilevel data). Keep the estimand gate and the core tests.
- **Remove vignettes:** `gauge-residual`, `incremental-pmed`, `modern-estimands`, `parallel-mediation`, `sensitivity-analysis`. Review `start-here`, `package-comparison` and `technical-note-validation`, which the CRAN generator drops for CRAN-specific reasons.
- **Regenerate** `man/` and `NAMESPACE` with roxygen2 7.3.3, and clean `DESCRIPTION` (`Collate`, `Imports`, `Suggests` and `LazyData` used only by the removed code).
- **Rewrite** `README.qmd` and `README.md`, and replace `_pkgdown.yml` with a core-only reference index and navbar. Keep the site machinery (`scripts/site-guards.R`, `check-site-links.R`, `test-docs-site.R`) but update it for the core-only site.
- **Research home (done 2026-12-14).** A local research repository was built from the encrypted archive and verified (see `.STATUS`): it holds every branch, the stash, `inst/sim`, `docs/`, the research documents and the MBCO-null tests, has no push remote, and its tests pass. The files below can be deleted from `dev` and `main` without losing them.
- **Decided (ADR-003 decisions 5 to 7):**
  - Move the research documents under `docs/` (`reports/`, `specs/`, `superpowers/`, `CLAUDE.html`, the cascade plan, the exact-Gaussian proposal) to the local research repository, with a deploy that no longer carries them. Keep the ADRs. Land this before or with the cutover, and remove the pages from `gh-pages` afterwards.
  - Move `inst/sim` (264 files) to the local research repository. The two tests that read it, `test-mbco-null-score.R` and `test-mbco-null-t5-baseline.R`, move with it. Two comments in `R/compute-mbco.R` and `tests/testthat/test-repair-profile.R` mention it and need rewording.
  - Leave the other topic branches until after R4, then review them in one batch. (Corrected 2026-12-14: origin had 8, not 58; see ADR-003.)

Acceptance gates for each of `dev` and `main`, from the exact revision: the namespace has the three exports; a fresh install loads and runs `pmed()` with no extension function; `R CMD check` passes on that revision; the estimand gate passes; a repo-wide `grep` for every dropped function name finds only the intended historical-release statement; and the site build contains no extension reference page. Each branch is its own reviewed PR, `dev` first, and starts only after the author's go-ahead.

### Verify the core

- [ ] **C2. Estimand gate.** `test-pmed-estimand.R` (closed form, c'-invariance, IE = a*b) and the core test files pass on the built tree. Core coverage stays above 90%, with 100% for the P_med core; run `covr` with `NOT_CRAN=true`.
- [ ] **C3. No dangling references.** `grep` of `R/`, `man/`, vignettes, README and `inst/` for every dropped function name returns nothing; `R CMD check` reports no undocumented or missing-export problems.
- [ ] **C4. Docs for the core only.** README, `_pkgdown.yml` (reference index, articles, navbar) and the Start page name only core functions. The modern-estimand badge and the verification table are removed from this build; nothing implies they exist. No claim beyond the manuscript: MBCO coverage stays scoped to the calibrated design.
- [ ] **C4b. Site note.** Until R3 removes them, the public site documents estimators that the CRAN package will not contain. Add a plain "GitHub only, not in the CRAN release" note to those pages and the home badge, so a CRAN user who follows the package URL is not misled.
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
- [ ] **C15b. NEWS statement.** The extensions are already public in the GitHub releases v0.3.0 to v0.4.2. `production` keeps them off CRAN; it does not unpublish them, and the CRAN NEWS says so (ADR-003 decision 1: they stay public).
- [ ] **C15. After acceptance.** Tag `cran-v0.5.0` on `production`, update `.STATUS` and README install instructions.

## Risks

| Risk | Mitigation |
|---|---|
| Two lines of development drift apart | the build script is the only way the CRAN tree is produced; rerun it after each `dev` change that touches the core |
| A dropped function is still referenced somewhere | C3 grep and the guard test; `R CMD check` for undefined exports |
| The extensions are already public in GitHub releases v0.3.0 to v0.4.2, on r-universe and on the sites | CRAN cannot unpublish them; this plan keeps them off CRAN and R3 to R5 address the rest. C4b and C15b disclose the exposure until then |
| Removal before backup loses unpublished work | R1 and R2 come first |
| CRAN rejects the package or the name | resubmit from `production`; the name is not final until accepted |
| Quarto vignettes fail on CRAN machines | C8 |
| A claim in docs outruns the manuscript | C4; the author reviews at C12 |

## Out of scope

The modern estimators (until `pmed-modern` is published), parallel mediation, the manuscript itself, Phase 8, I7 and #47.
