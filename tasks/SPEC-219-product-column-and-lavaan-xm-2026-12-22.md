# SPEC: stop on a hand-built `X*M` product column; clear message for lavaan `X:M` (#219 parts 1 and 3)

Status: rev 3 approved by the author 2026-12-22; implemented as rev 5, whose changes to the column source, the row rule and the advice came from the two code reviews (recorded at the end) and were accepted by the author with the commit, 2026-12-22. Plan task T4, release 0.7.2. Part 2 of #219 (`sampling.weights`) waits on medfit#750 and is not covered.

## Problem

1. **A product column gives a wrong P_med.** If the user builds `XM <- X * M` and enters it as a covariate, probmed holds `XM` fixed while `M` varies, so the interaction part of the mediated effect is lost. The issue reports this for lavaan. It is broader: every source is affected, and only lavaan warns, generically.

   | Outcome model (data from the issue, seed 11) | Closed-form P_med |
   |---|---|
   | `X * M` (correct) | 0.5917 |
   | `XM` column | 0.5505 |
   | centered product column | 0.5728 |

   These are exact values for the fitted models with df-corrected SDs. A plug-in call scatters around them with SD 0.005 at the default `n_sim`. The `lm` and formula routes, a binary outcome, parallel mediators and `pmed_probability_sensitivity()` all run on such a column with no message.
2. **lavaan `X:M` with `meanstructure = TRUE`** stops with "missing: `m_X`, `y_M`, `y_X`, `y_X:M`", which does not say what to do. With `meanstructure = FALSE`, medfit itself stops and advises `meanstructure = TRUE`, sending the user into this message.

## Design

1. **Detector `.product_column(extract)`.** For each mediator `M` and each other outcome-model column `z`, on the rows complete in `X`, the mediators and `z` (a lavaan FIML extract keeps `NA` rows in `@data` and runs today; rows were common to all columns until rev 4). Skip the check when no more rows remain than `base` has columns, plus one:
   - `P = (X - mean(X)) * (M - mean(M))`.
   - `base` = columns (1, `X`, all mediators), centered, projected with QR tolerance 1e-11 (relative to each column's length, so no scaling is needed).
   - `r` = residual of `P` on `base`. Skip if `||r|| <= 1e-8 ||P||` (for example a mediator constant in one arm).
   - For **each** other outcome-model column `z`: `u` = residual of centered `z` on `base`. Skip `z` if `||u|| <= 1e-11 ||z||`.
   - Flag `z` when the residual of `r` on `u` is at most `1e-6 ||r||`.

   This asks whether one column equals the product up to a linear function of `X` and the mediators, so it catches rescaled and centered products under any name. It names the column, and it needs no rank decision.
   - Rev 1 used all columns together. With small discrete designs that stopped legitimate additive models: 14.5% at n = 10 with a binary mediator and five binary covariates.
   - All columns, `X` and the mediators included, come from the saved design on the formula path and from `.design_column()` otherwise. Skip the check only when the data, `X` or a mediator is missing; a covariate that cannot be rebuilt (for example `poly()`) is passed over.
2. **Calibration** (prototype, local probe):

   | Case | Ratio | Result |
   |---|---|---|
   | `XM`; `2*XM + 3`; centered with a factor covariate | about 1e-15 | flagged |
   | `XM` rounded to 7 significant digits | 2.5e-7 | flagged |
   | mediator with offset 1e6; 1e7; 1e8 | 3e-9; 4e-8; 4e-7 | flagged |
   | `XM` rounded to 3 decimals | 4e-4 | not flagged |
   | product plus noise (SD 0.1) | 0.2 | not flagged |
   | precomputed `X*C`; plain `C`; near-collinear `X + M` | 0.999 or more | not flagged |
   | `M*C`; `X*(M - C)` | 0.999; 0.79 | not flagged (gaps, item 6) |

   False flags on additive models with binary covariates (3000 runs each):

   | n, covariates | binary mediator | mediator in 1 to 5 |
   |---|---|---|
   | 10, 3 | 2.7% | 0.3% |
   | 10, 5 | 5.0% | 0.5% |
   | 12, 6 | 1.4% | 0.07% |
   | 20, 15 | 0 | 0 |

   Here the covariate happens to equal the product in the data, so the fitted model cannot be told apart from an interaction model. The stop is accepted, and the message must say so.
3. **Action: stop, before any random draw,** for the formula, `lm`/`glm`, lavaan and parallel paths and for `pmed_probability_sensitivity()`. Marked `X:M` extracts skip the detector.
   - Name the mediator and the column: "in these data, `XM` equals the product of `X` and `M` up to a linear function of them".
   - Single mediator, both responses Gaussian with more than two distinct values: "fit the interaction with the formula interface, `Y ~ X * M + ...`".
   - Every other model (binary, 0/1 fitted by `lm()`, parallel): "a treatment-by-mediator interaction is not supported for this model".
   - Sensitivity function: reuse its existing interaction stop text.
4. **Order.** On the single-mediator and sensitivity paths the detector runs after `.check_supported_extract()` and before the refit check. The parallel path has no such call: place it after the Gaussian check and before the refit and reproducibility checks. A lavaan user then sees this message and not the generic warning. Its column rebuilds run under `.with_preserved_rng()` (#223).
5. **lavaan `X:M`.** `.xm_as_mediation()` checks the source first: "lavaan extracts with a treatment-by-mediator interaction are not supported; for a continuous mediator and outcome, use the formula interface, `pmed(Y ~ X * M + ..., formula_m = ...)`". Other sources keep the present message.
6. **Known gaps, documented:** rounded or noisy products, `M^2` and other nonlinear functions of the mediator, products of two mediators, a hand-built `M*C` column (the formula `M:C` is refused, the column is not), and `X*(M - C)`, whether or not `C` is in the model (closed form 0.5658 against 0.5917 on the issue data). Also a product residualized on `C` as well as on `X` and `M` (review: P_med 0.5707), a product split over the levels of a factor (review: 0.5505), `X*(M1 + M2)`, a product with `M` centered at group means, a product declared as one of the parallel mediators, a product split by sign or multiplied by a factor, an extract covariate that cannot be rebuilt, such as `poly(XM, 1)`, and, in a parallel FIML model, a product when the mediators are observed together on too few rows. A plug-in is wrong in each of these for the same reason: the column is held fixed while `M` varies.

## This is a behavior change

Calls that return a value today will stop. The value is wrong for the stated estimand, and NEWS must say so.

## Tests

The stops and the lavaan message must fail first; the rest are regression controls.

- `XM`, `2*XM + 3` and the centered product stop for formula, `lm`, lavaan, binary-outcome, parallel (second mediator too) and sensitivity calls, under each method that accepts it, with the message for its model type.
- Every "not flagged" row runs, with an estimate identical to 0.7.1.
- `X * M` through the formula interface still runs, within 4 Monte Carlo SDs of its closed form (0.5917 with the issue data).
- Mediator offsets of 1e6 and 1e7 are flagged where the model itself can be fitted.
- A precomputed `XC` column runs; the formula `X*C` already stops as an unsupported term and must keep doing so.
- Missing data slot, a mediator constant in one arm, and a covariate that cannot be rebuilt: no new error.
- A parallel lavaan FIML extract with `NA` rows runs without a product column, with an estimate identical to 0.7.1, and stops with one.
- Row order and column order do not change the result; a 0/1, a -1/1 and a continuous treatment are all covered.
- With a term that draws random numbers in the model, `.Random.seed` is unchanged after a stop.
- lavaan `X:M`: `meanstructure = TRUE` gives the new message; a non-lavaan unreadable extract keeps the old one.

## Documentation

NEWS; `?pmed` details; one paragraph beside the `sampling.weights` note in the lavaan article.

## Out of scope

Estimating P_med from a product column; lavaan `X:M` support; `M^2`; the calibration thresholds as user options.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "product-column|xm|lavaan|parallel|sensitivity-probability")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today (beyond what this spec lists).
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL. Applied: the "true value" 0.6011 was one Monte Carlo draw and is replaced by closed forms, recomputed independently; the detector now tests one column at a time, after the joint test stopped small discrete designs (rates re-run, table above); QR tolerance, design source and parallel order are specified; two known gaps, the `X*C` test and the test labels are corrected.
- Rev 2, second independent review, 2026-12-22: FAIL on one major finding, applied: missing rows made the detector error on FIML extracts. Known gaps extended. The detector and the closed forms were reproduced independently.
- Rev 3 was not reviewed again before the build.
- Code review 1, independent `probmed-reviewer`, 2026-12-22: FAIL, two major findings, both applied (rev 4). `X` and `M` were rebuilt from the raw data on the formula path, so an unrelated factor `trt` beside `trt1` hid the product. Common rows for all columns hid a product when two covariates were never observed together, and could stop an additive model that matched on a few rows only. The advice now names the formula interface only where it accepts the model.
- Code review 2, three independent angles (wrong stops, missed products, text) each followed by a refutation pass, 2026-12-22. Applied (rev 5): a formula without an intercept gave a raw subscript error, because medfit drops the first column from the saved outcome design; an ambiguous treatment or mediator name (`trt1` beside a factor `trt`) switched the check off for `lm`/`glm` extracts; the advice repeated `extract@outcome`, which is `YP` for a model of `log(YP)`; the lavaan article still said that a product column runs. Centered columns are scaled to a largest absolute value of 1, because products beyond the double range gave a raw error or a miss; the message names a very small treatment group as well as a small sample. Verdict of the wrong-stops angle: PASS, 4272 calls against `af302eb` with no changed value. Not changed: a product is missed when the mediator has an offset of 1e9 or more.
- Implementation: the full suite found one existing `X:M` test that uses `(X - h) * M` as its MBCO reference. The test now checks the stop and then bypasses it for that reference fit only.
