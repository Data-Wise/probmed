# Plan: build the five approved specs (2026-12-22)

Status: approved by the author 2026-12-22. 0.7.2 (S0, A, B, C) was released 2026-12-23 and 0.7.3 (#233, not in this plan)
2026-12-24. Next is 0.7.4 (G, added 2026-12-24), then 0.8.0. G was built 2026-12-25; its release waits for the author.

`plan-open-issues-2026-12-22.md` stays the index (T3 to T10). This file splits those tasks into build
slices. The specs hold the behavior and the full test lists; a slice is done only when the spec tests it
names pass. The checkboxes here are the task list, so there is no separate todo file.

## Order

```text
S0 finish #218
 └─ A1 ─ A2 ─ A3   #223   random-number stream, LTRUE message
     └─ B1 ─ B2 ─ B3 ─ B4   #219   product column, lavaan X:M message
C1 (#195 plot message), C2 (#194 article): independent of A and B
 ── Checkpoint 1: release 0.7.2 (author), done 2026-12-23
G1 ─ G2 ─ G3   #243, #241, #242   lavaan fixes
 ── release 0.7.4 (author)
D1 ─ D2 ─ D3 ─ D4   #190   closed form
 └─ E1 ─ E2 ─ E3 ─ E4 ─ E5   #191   NIE
     └─ F1 ─ F2   #195   as.data.frame, confint, autoplot
 ── Checkpoint 2: release 0.8.0 (author)
```

- One slice at a time. A, B and #218 all edit `R/compute-parallel.R`; D and E both edit the bootstrap files.
- D before E is a choice, not a need: the NIE does not use the closed form. It avoids editing the same
  bootstrap loops twice at once, and E1 can reuse D1's helper for `theta(h)`.

## Every slice

1. Write the failing test first and confirm that it fails for the stated reason.
2. Run the filtered tests, then the full suite with `NOT_CRAN=true`.
3. Break each new branch on purpose; a test must catch it.
4. Compare seeded results with an installed v0.7.1 where the spec says results do not change.
5. Add the NEWS entry with the change. Run `devtools::document()` if roxygen changed.

Each letter group ends with `rcmdcheck` (0 errors, 0 warnings, 0 notes) and one independent
`probmed-reviewer` pass on the code. That pass also covers the parts of the rev 3 specs that were not
reviewed again.

## 0.7.2

### S0: finish #218
- [x] Independent review of the final #218 code (it changed after its last review).
- [x] Commit #218 (local, approved by the author 2026-12-22). A2 and B3 edit the same file, so it comes first.

### A: #223 (`SPEC-223`)

- [x] **A1. Preserve the stream, single mediator.** Add `.with_preserved_rng()`; wrap the checks in
  `.pmed_compute()` and the whole of `.pmed_mbco()`.
  - Done when: the Gaussian, binary, marked `X:M` and MBCO cases leave `.Random.seed` unchanged, also when
    the check stops and when no seed exists; all seeded results equal 0.7.1.
  - Files: `R/utils.R`, `R/compute-core.R`, new `tests/testthat/test-refit-rng.R`. Size S.
- [x] **A2. The same for parallel models and the sensitivity function.** Wrap the refit, reproducibility and
  residual-correlation checks and parallel MBCO; `.mbco_parallel_starts()` uses the new helper.
  - Done when: those spec cases pass, and an unseeded parallel plug-in or MBCO call leaves the stream alone.
  - Files: `R/compute-parallel.R`, `R/compute-parallel-mbco.R`, `R/sensitivity-probability.R`, `test-refit-rng.R`. Size S.
- [x] **A3. Name the `L`/`LTRUE` pair.** One hint builder, appended by all five stops.
  - Done when: each stop names the pair; a weighted fit without a pair keeps its message exactly; a correct
    numeric `LTRUE` fit still verifies.
  - Files: `R/refit-check.R`, `R/xm-interaction.R`, `R/compute-parallel.R`, `R/sensitivity-probability.R`,
    `test-refit-gaps.R`. Size S.

### B: #219 parts 1 and 3 (`SPEC-219`)

- [x] **B1. The detector alone.** `.product_column()`, called by nothing yet.
  - Done when: every calibration row in the spec is a test, with false-flag rates in the documented range;
    `NA` rows, a constant mediator and a column that cannot be rebuilt give no error.
  - Files: new `R/product-column.R`, new `tests/testthat/test-product-column.R`. Size M.
- [x] **B2. Stop on single-mediator paths** (formula, `lm`/`glm`, lavaan), after the family guard and before
  the refit check.
  - Done when: the three column forms stop under every method with the right message; every "not flagged"
    row gives the 0.7.1 estimate; `X * M` through the formula still runs.
  - Files: `R/compute-core.R`, `R/product-column.R`, `test-product-column.R`. Size S.
- [x] **B3. Stop on parallel models and the sensitivity function.**
  - Done when: a product with the second mediator stops; a lavaan FIML extract with `NA` rows runs as in
    0.7.1 without a product column and stops with one.
  - Files: `R/compute-parallel.R`, `R/sensitivity-probability.R`, `test-product-column.R`. Size S.
- [x] **B4. lavaan `X:M` message and documentation.** NEWS says that calls which returned a wrong value now
  stop, and the help page lists the known gaps.
  - Files: `R/xm-interaction.R`, `R/methods-pmed.R`, `vignettes/lavaan-integration.qmd`, `NEWS.md`,
    `test-xm-interaction.R`. Size S.

### C: messages and article (`SPEC-194-195a`)

- [x] **C1. `plot()` messages,** three cases, built by one helper that F2 reuses.
  - Files: `R/methods-print.R`, `test-pmed-print.R`. Size XS.
- [x] **C2. Makarov bound** in the article and the help page. Confirm the journal volume and pages at the
  source first; if that is not possible, leave them out and say so.
  - Files: `vignettes/sensitivity-analysis.qmd`, `R/sensitivity-probability.R`, `NEWS.md`,
    `test-docs-site.R`. Size XS.

### Checkpoint 1
- [x] Full suite, `rcmdcheck`, the release gate, the no-skip runner and `scripts/parity-manuscript.R` (0 FAIL; every DRIFT row reported).
  - 2026-12-23, `79e96d7` plus the review fixes, gate, parity, no-skip and sites on a scratch copy set to 0.7.2: suite 6,968
    passed, 0 failed, 1 skipped; `R CMD check` 0/0/0; gate passed; 0 accuracy FAIL, 0 DRIFT; 90 no-skip tests; both sites checked.
  - 2026-12-23, final code (with the parallel-term stop and the security fix): suite 7,780 passed, 0 failed, 1 skipped (the release
    version test; it passed in the rehearsal); `R CMD check` 0/0/0; gate passed; 0 accuracy FAIL, 0 DRIFT; 90 no-skip tests; both
    sites checked; 1,104 calls against 0.7.1: no returned value changed, 2 now stop on purpose; 22 of 22 planted defects caught.
- [x] Adversarial review of everything since `main`. The release itself is the author's decision.
  - The first review and two reviews of the fixes found defects, all fixed or triaged; the last review passed.
  - Open, already in 0.7.1: a hand-built transformed column in a parallel model (`X2 <- X^2`) is not found and gives a wrong
    P_med (documented; terms such as `I(X^2)` now stop, added after the checkpoint at the author's request, together with a security fix for factor-level text and outcome names run as R code); an asymmetric hand-edited covariance passes the strict check; a forged `probmed_xm`
    label; `Y ~ X*M + XM` and an aliased mediator covariate with `X:M` give raw error text.

## 0.7.4

### G: #243, #241, #242 (`SPEC-241-242-lavaan-stops-2026-12-24.md`)

Before 0.8.0, because #243 and #241 give wrong results today and D3, D4, E3 and E4 edit the same bootstrap files.
The spec sets the process: tests first, one full check run.

- [x] **G1. Intercepts (#243, rule 3).** Both refitting bootstraps use an intercept column for SEM extracts.
  - Done when: the spec's rule 3 tests, on uncentered data, fail on the 0.7.3 code and pass.
  - Files: `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, tests.
- [x] **G2. Standardized lavaan extracts (#241, rule 1)** stop for every method except `plugin`.
- [x] **G3. Covariates in `model_bootstrap` (#242, rule 2)** stop with a clear message.

## 0.8.0

### D: #190 (`SPEC-190`)

- [ ] **D1. The formula.** `.pmed_closed_form()` with `X:M`, zero-variance and missing-sigma rules, called by nothing yet.
  - Done when: it matches an oracle written separately in the test; the version without the factor 2 fails.
  - Files: `R/compute-core.R`, new `tests/testthat/test-evaluator.R`. Size S.
- [ ] **D2. The argument and the plug-in.** Exact matching on all four methods, the MBCO and parallel rules,
  the diagnostics. The three bootstraps stop under `"auto"` and `"closed_form"` until D3 and D4.
  - Done when: an omitted argument gives results identical to the commit before; every refusal in the spec is tested.
  - Files: `R/methods-pmed.R`, `R/generics.R`, `R/compute-core.R`, `R/compute-parallel.R`, `test-evaluator.R`. Size M.
- [ ] **D3. Parametric and nonparametric bootstraps,** including the fallback point estimate.
  - Files: `R/compute-bootstrap.R`, `test-evaluator.R`. Size S.
- [ ] **D4. Model bootstrap, `summary()`, documentation;** then the comparison script for two installed
  builds and a small coverage run (reported, not a gate). A large run would go to hopper with a pilot first.
  - Files: `R/compute-model-bootstrap.R`, `R/methods-print.R`, `vignettes/confidence-intervals.qmd`, `NEWS.md`,
    `test-evaluator.R`, plus the script. Size M.

### E: #191 (`SPEC-191-195`, Part A)

- [ ] **E1. The NIE formulas alone,** all four family pairs and the trapezoid rule, called by nothing yet.
  - Done when: each agrees with `stats::integrate()` or the exact value; `a*b` and `2 * P_med - 1` fail for a
    binary mediator with a Gaussian outcome.
  - Files: new `R/nie.R`, new `tests/testthat/test-nie.R`. Size M.
- [ ] **E2. Properties, validator, accessor and printing.** A result saved by an installed 0.7.1 still prints and summarizes.
  - Files: `R/classes.R`, `R/methods-print.R`, `test-nie.R`, `test-pmed-print.R`, one small fixture. Size S.
- [ ] **E3. Gaussian models:** plug-in, three bootstraps, MBCO and parallel.
  - Done when: `ie_*` is unchanged, endpoints are ordered for a negative contrast, and a withheld interval stays missing.
  - Files: `R/compute-core.R`, `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, `R/compute-mbco.R`,
    `R/compute-parallel.R`, `test-nie.R`. Size M.
- [ ] **E4. Binary models:** the same quantity for every bootstrap draw, over the original rows.
  - Files: `R/compute-core.R`, `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, `test-nie.R`. Size M.
- [ ] **E5. Speed and documentation.** Time 1000 draws at n = 5000. Add interpolation for n > 1000 only if its
  error is below 1e-8; otherwise keep the direct rule.
  - Files: `R/nie.R`, `test-nie.R`, `NEWS.md`, `vignettes/introduction.qmd`. Size S.

### F: rest of #195 (`SPEC-191-195`, Part B)

- [ ] **F1. `as.data.frame()` and `confint()`.**
  - Files: new `R/methods-result.R`, new `tests/testthat/test-result-methods.R`, `_pkgdown.yml`, `NEWS.md`. Size S.
- [ ] **F2. `autoplot()`,** with ggplot2 in Suggests. The package loads and the suite passes without it.
  - Files: `DESCRIPTION`, `R/methods-result.R`, `test-result-methods.R`, `_pkgdown.yml`, `NEWS.md`. Size S.

### Checkpoint 2
- [ ] As Checkpoint 1, plus a `probmed-math-review` of D and E.

## Risks

| Risk | Where | Guard |
|---|---|---|
| A legitimate model is stopped as a product column | B2, B3 | Calibration tests; the message says "in these data"; NEWS |
| A half-built `evaluator` ships | D2 | The unbuilt bootstraps stop; no release before D4 |
| Restoring the stream hides a seeded change | A1, A2 | Seeded comparison with 0.7.1 for every method |
| NIE per draw is slow for large n | E4, E5 | Measured timing; rows evaluated in blocks |

## Not in this plan

#47 (held), #193 (spec only), #219 part 2 (waits on medfit#750). No release, CRAN, win-builder or manuscript step is authorized.
