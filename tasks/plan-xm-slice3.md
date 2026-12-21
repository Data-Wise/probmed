# Plan: #192 slice 3, MBCO and `model_bootstrap` for `X:M` (DRAFT rev 3, awaiting approval)

Spec: `tasks/SPEC-xm-interaction-2026-12-20.md` rev 7 (Design call-site rows for `compute-mbco.R` and `compute-model-bootstrap.R`; tests 4, 5, 6, 12). Follows slice 2 (`feature/xm-slice2`, PR pending). Branch: a new `feature/xm-slice3` from `dev` after slice 2 merges. Line numbers are from `9e43929`; re-grep before editing.

## Gate before any code

The spec says: a blind `probmed-reviewer` pass on the slice 3 part of the spec before the build (MBCO centering and the `.mb_draw()` refactor are the two risky pieces). Rev 7's six minors have not been re-reviewed.

## Tasks (sequential)

| Id | Task | Files | Acceptance | Verify |
|---|---|---|---|---|
| S3-T0 | Regression guard before any refactor: copy the current loop function verbatim into `tests/testthat/helper-mb-frozen.R` as the frozen reference, and compare old and new in the same session (no `.rds`; a file made on macOS can differ in the last bit on CI). Cases: a seeded Gaussian run, and a seeded binary run that has separation or nonconvergence failures | `helper-mb-frozen.R`, test | `identical()` on `boot_estimates`, `ie_boot_estimates`, the interval and `diagnostics$failures`, for both cases | `devtools::test(filter="model-bootstrap")` |
| S3-T1 | Pull the loop body (`:92`-`:145`) out into `.mb_draw()`, a pure refactor with the same RNG order. Both rank checks stay inside it; it returns `coef_m, coef_y, dy, eta_y, sigma_m_hat, sigma_y_hat, reason` plus anything the loop reads later. Optionally ship this as its own PR | `R/compute-model-bootstrap.R` | The S3-T0 comparisons stay `identical()`, and `test-model-bootstrap.R` is unchanged and passes | as S3-T0 |
| S3-T2 | `X:M` in `model_bootstrap`. Pass `h` and `label` into `.pmed_model_boot` the way the bootstrap does in slice 2. Refresh `dy[, label]` right after `dy[, med] <- m_star` and **before** `eta_y`. Apply `.b_eff(cy[[med]], cy[[label]], h)` at all four sites, `:63` (`p_u`), `:77` (`ie_point`), `:139` and `:145`. Lift the stop | `R/compute-model-bootstrap.R`, `R/xm-interaction.R`, test | Spec test 5 (`dy`, `eta_y`, finite `theta_M(h)`, both label orders); `ie_estimate == a*theta_M(h)` exactly in the h != 0 cells; the SD of the `model_bootstrap` draws is within a stated band of the `parametric_bootstrap` SD at `n_boot = 200` (catches a raw slope in `p_u` alone, where the control variate keeps the center; ratio 0.74 to 0.83 under that defect); the spec test 6 stale-marker check; end-to-end, the mean of `ie_boot` is within 3 SE of `ie_point` | `devtools::test(filter="xm-interaction|model-bootstrap")` |
| S3-T3 | MBCO. Run `.mbco_free_fit`'s reproducibility check on the **uncentered** design. Then build `Dy` = `Dy_full` with column `label` replaced by `(X - h)*M`, and take **everything** on the outcome side from it: `quad_y`, `.mbco_ll_null`, `.mbco_branch_lr`, the IE constraint, `b_hat`, `se_b`. Do the second fit with `lm.fit`, not `.mbco_free_fit`, because the reproducibility check would reject the changed M coefficient. Pass `h` and `label` into `.pmed_mbco`. Compute `se_b` on the same `chol2inv` path as today. Assert that `Dy_full[, label]` equals X*M before replacing it. Document that the b0 statistic of `branch_lr` tests `theta_M(h) = 0`, and update the print note "near a = b = 0" in `methods-print.R`. Add the spec test 6 stale-marker check for MBCO. Lift the stop | `R/compute-mbco.R`, `R/xm-interaction.R`, test, the oracle in `helper-mbco.R` | Spec test 4: the oracle works in the **raw** parameters with no centering code. It profiles the intercepts and c' by OLS, optimizes (a, log Vm, b, d) from four starts (the fitted values; b = -d*h; b + d*h near 0; -a), then polishes with BOBYQA; a single Nelder-Mead/BFGS start misses by up to 0.074 at A `x_ref` lower, and gives an LR equal to the cutoff at each limit to 1e-6; the point equals the closed form with ML variances to 1e-12; `ie_estimate = a*theta_M(h)`; verified intervals at both levels and both contrasts. Spec test 10: MBCO with a main-effect covariate | `devtools::test(filter="xm-interaction|mbco")` |
| S3-T4 | Docs: NEWS (all five methods), the MBCO roxygen null paragraph (`theta_M(h) = 0` and what `branch_lr` means), the cookbook and troubleshooting method lists, the technical-note derivation section (spec docs table), `CLAUDE.md` code map and methods table | docs files | No "not yet supported" text remains except in history; docs tests pass; local site build | `devtools::test(filter="docs")` and a local `pkgdown::build_site` to the scratchpad |

## Housekeeping

- Amend the spec in the S3-T0 commit: replace the `.rds` fixture wording with the frozen in-session copy, use a single `reason` instead of a returned `rank`, and update test 4 to the raw-parameter oracle.
- Delete `helper-mb-frozen.R` once S3-T2 passes.
- The binary run in S3-T0 separates deterministically (n = 40, 5 of 60 draws). The nonconvergence and rank-loss branches are not reached; the plan says so instead of claiming coverage.

## Mutation checks (spec test 12)

- `.mb_draw()`: remove the refresh; separately, move it after `eta_y`. Test 5's assertions must fail for each.
- MBCO: center at 0 instead of `h`; test 4 must fail in contrast A at both levels and contrast B at `x_value` (contrast B at `x_ref` has h = 0 and cannot detect it).
- MBCO: center `b_hat` only and leave `Dy` raw; test 4 must fail.
- `model_bootstrap`: leave `ie_point` raw at `:77`; the exact IE assertion must fail.
- `model_bootstrap`: raw slope in `p_u` (`:63`) only; the spread check must fail.
- `.b_eff` in `model_bootstrap`: use the raw `cy[[med]]`. The S3-T2 tests must fail.

## Finish

Full suite with `NOT_CRAN=true`, `scripts/run-tests-no-skip.R`, rcmdcheck, and `scripts/parity-manuscript.R` (the MBCO code changes, so Layer B must still show 0 accuracy FAIL). Then a blind review of the diff and a PR into `dev`. Release target 0.7.0 (spec open question 2) is the author's call.

## Risks

- MBCO is the area with the most past failures (memory: converged is not optimal, so check against a reference profile). The oracle in S3-T3 must be independent of `.mbco_free_fit`.
- The `.mb_draw()` refactor touches every additive `model_bootstrap` result. The S3-T0 fixture is the guard.

## Review log

- Rev 1 reviewed blind at `8f83ad6`: NOT READY. Majors: (1) MBCO must center `Dy` and `quad_y`, not only `b_hat`; centering the point alone gives `NA` limits and `verified = FALSE` (scratch `review-slice3/mbco_check.R`; A at h = 1 centered gives 0.6716 [0.6615, 0.6818]); (2) `ie_point` at `:77` was missed; (3) an `.rds` fixture is platform-fragile, and the binary branches were not covered. Minors: a raw-parameter oracle; the contrast-B `x_ref` blind spot; documenting `branch_lr`; how `h` reaches the functions; spec test 10; a single rank. All are applied in rev 2, which has not been re-reviewed.
- Rev 2 reviewed blind at `3b41270`: NOT READY. The centered MBCO was verified in all four cells (A h=1 0.6716 [0.6615, 0.6818]; A h=-1 0.5038 [0.4934, 0.5142]; B h=2 0.7067 [0.6954, 0.7180]; B h=0 0.6060 [0.5976, 0.6146]; rss agrees to 9e-13, so `lm.fit` loses nothing). Majors: (1) a single-start optimizer oracle misses 1e-6 and finds the wrong basin; use profiled multistart plus BOBYQA (worst error 1.6e-7); (2) a raw slope in `p_u` alone is not caught; add a spread check and a mutant. The seven minors are applied. Rev 3 has not been re-reviewed.
