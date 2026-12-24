# SPEC: count and ordinal outcomes in `pmed()` (#193)

Status: draft rev 4, 2026-12-22. Rev 1 and rev 2 were reviewed NOT READY by `probmed-reviewer` (source
`dc20a27`): the estimand held each time; rev 1 had 8 major and 7 minor gaps in the inference design, rev 2
had 3 major and 3 minor (Review record, at the end). Rev 3 applies author decisions A and B (2026-12-22,
under "Author decisions"); review 3 found one major (test 4's planted defects) and three minors, all
fixed in rev 4. Not implemented. Plan: `tasks/plan-open-issues-2026-12-22.md`, decision 3 (spec now,
build later, unscheduled). Source: issue #193, the code on `origin/dev` at `dc20a27`, the installed medfit
0.21.3.9000, MASS 7.3.66 and ordinal 2026.7.26, and the manuscript (`~/projects/research/pmed/pmed.qmd:203`,
`:265`, `:306-308`; read only). Scratch: `/Users/davood/.claude-personal/jobs/25c12067/tmp/spec193/`
(`exact.R`, `probe*.R`, `ties.R`, `rev2.R`, `rev3.R`); reviewer scripts in `.../tmp/review193/`.

## Author decisions (2026-12-22)

- **A. NB original fit at the theta boundary:** proceed as Poisson with a warning and a diagnostic, not a
  stop (settles rev 2's Q8; D5).
- **B. Advertising:** only undercoverage blocks. A cell that FAILs low blocks the (family, method) pair; a
  cell with high coverage is reported as conservative in the docs; an INCONCLUSIVE-low cell is rerun once
  at R = 8000 (study section). Replaces rev 2's PASS-only rule.
- **C. Ordinal extraction route** (`polr`/`clm`: medfit issue or probmed converter): decided after slices 1
  and 2 (Q1).
- **D. A rerun still INCONCLUSIVE-low at R = 8000** does not block; the docs report that cell's coverage as
  possibly slightly low (Q10, confirmed 2026-12-22).

## Goal

Let `pmed()` estimate P_med when the outcome is a count (Poisson or negative binomial, log link) or ordinal
(cumulative link, logit or probit), with a Gaussian or binary mediator. Each (family, method) pair is
advertised only after its slice passes a coverage study.

## Facts checked (2026-12-22)

1. The guard stops every family other than `gaussian(identity)` and `binomial(logit|probit)`
   (`R/support-guard.R:114-123`). `.check_supported_data()` treats every non-Gaussian response as Bernoulli
   and stops unless it is coded 0/1 (`R/support-guard.R:246-258`).
2. The core draws Gaussian or Bernoulli responses only (`R/compute-core.R:185-241`), with a common-random-number
   (CRN) path that maps uniforms through the inverse CDF (`u`, `:203-232`). Only the model bootstrap uses it
   (`.crn_uniforms()` at `R/compute-model-bootstrap.R:62`, with a control variate: each draw is shifted by
   the fitted model's value on the same `u`, `:76-78`). The parametric and nonparametric bootstraps draw
   fresh pairs for every bootstrap draw.
3. Existence checks in refits are binary-only: the nonparametric bootstrap calls `.extract_separation()` for
   any non-Gaussian model (`R/compute-bootstrap.R:137`, `:152`), the model bootstrap calls the Bernoulli
   `.detect_separation()` (`R/compute-model-bootstrap.R:210-212`), and `.pmed_compute()` requires a completed
   binary separation check for any non-Gaussian refit bootstrap (`R/compute-core.R:36-41`).
4. **Poisson extracts work today.** `extract_mediation(lm(M ~ X), model_y = glm(Y ~ X + M, poisson))` returns
   a `MediationData` with `family_y = poisson(log)`, an 8 x 8 `vcov` (model coefficients plus derived `a`,
   `b`, `c_prime` rows), a zero-length `sigma_y` and `source_package = "stats::lm"`. A binary mediator with
   a Poisson outcome also extracts.
5. **Negative binomial extracts work, without theta's uncertainty or provenance.** A `MASS::glm.nb()` fit
   extracts as above. `family_y$family` is `"Negative Binomial(1.9466)"` (rounded); the exact theta is
   `environment(family_y$variance)$.Theta`. The `vcov` has no theta row and no theta SE is stored.
   `MASS::theta.ml(y, fitted_mu)` on the stored data reproduces `fit$theta` and `fit$SE.theta` (1.946585,
   0.452095). A fixed-theta `glm(family = negative.binomial(2))` fit gives the same family layout and
   `.Theta`; its class `glm/lm` differs from `negbin/glm/lm`, but the extract does not keep the class.
6. **Ordinal fits do not extract.** medfit stops for `MASS::polr` and `ordinal::clm`: "Assertion on
   'model_y' failed: Must inherit from class 'lm'/'glm'". `MediationData@family_y` is typed `<list> or
   <NULL>` with no validator, so a probmed-built extract with a custom family list is accepted by S7.
7. Both ordinal fitters use `logit P(Y <= k | M) = zeta_k - eta`, `eta = b M + c' x + gamma' C`, with no
   intercept. `vcov(polr)` is named `X`, `M`, `1|2`, `2|3`, `3|4` for two predictors and four levels.
8. **Empty categories.** With an unobserved top level, `polr` "converged" with a spurious cutpoint 17.65;
   `clm` silently dropped the level. Neither stops.
9. **Theta at infinity is common.** Reviewer `nb.R`, 300 fits per row: on Poisson data (N = 300) 69% of
   `glm.nb` fits set `th.warn` and 61% have theta > 1e4; at theta = 5, `i_y = -1`, N = 250, 27% set
   `th.warn` and 26% have theta > 100; at `i_y = 1` none do.
10. **Ordinal separation.** Reviewer `sep.R`: a top category determined by `m > 1.2` (separation on one
    cumulative split) still gave finite `polr` and `clm` estimates with convergence code 0 (slope 1.76);
    full separation made `polr` stop ("attempt to find suitable starting values failed").
11. MASS is in Suggests; ordinal is not a dependency. `.pps_gaussian_identity()` already stops the
    probability sensitivity tool for any non-Gaussian family (`R/sensitivity-probability.R:252`).
12. The manuscript defines P_med for count and ordinal outcomes (`pmed.qmd:203`). Its invariance argument
    (`:306`) compares pairwise scores and holds for discrete outcomes with ties; P_med is collapsible across
    covariate strata (`:308`). The reviewer confirmed both carry over.

## Estimand

Definition 1 is unchanged: `P_med = P(Y1 > Y0) + 0.5 P(Y1 = Y0)`, with `Y1 = Y(x, M(x))`,
`Y0 = Y(x, M(x*))`, treatment held at `x` in both, and `M(x)`, `M(x*)` drawn independently. For an outcome
with ordered discrete support `k = 0, 1, 2, ...` (or categories `1..K`), let

`p_t(k) = E[ f(k | M(t), x) ]`, `t in {x, x*}`,

the pmf of `Y` with the mediator drawn under arm `t` and the outcome model at treatment `x`. The two draws are
independent, so

`P_med = sum_k p_x(k) * ( F_{x*}(k - 1) + 0.5 * p_{x*}(k) )`, with `F_{x*}(k) = sum_{j <= k} p_{x*}(j)`.

Properties used as tests:

- If `a = 0` or `b = 0`, then `p_x = p_{x*}` and `P_med = 0.5` exactly.
- Swapping the arms gives `1 - P_med` (0.434881 both ways for O-logit-G).
- `c'` and the intercept (or cutpoints) do **not** cancel under a log or cumulative link. P-G gives 0.544021
  with `c' = 0` and 0.568623 with `c' = 1`.
- Ties are common: P(tie) is 0.233 for P-G, 0.490 for a low-mean Poisson outcome (`i_y = -1`), 0.265 for
  O-logit-G. Without the half credit P-G reads 0.4298 instead of 0.5463. Ties pull P_med toward 0.5; this is
  a property of the estimand, and the output must say so (D7).
- With covariates the core standardizes over one analysis row shared by both arms (`R/compute-core.R:191-201`).
  The target is the average over rows of the conditional P_med, which is the collapsibility of `pmed.qmd:308`.

### Conditional pmfs by family

| Outcome | `f(k | m, x)` | Linear predictor | Extra parameters |
|---|---|---|---|---|
| Poisson (log) | `dpois(k, exp(eta))` | `eta = i_y + b m + c' x (+ gamma' C)` | none |
| Negative binomial (log, NB2) | `dnbinom(k, size = theta, mu = exp(eta))` | as Poisson | theta > 0; theta = Inf is Poisson |
| Cumulative logit | `G(zeta_k - eta) - G(zeta_{k-1} - eta)`, `G = plogis`, `zeta_0 = -Inf`, `zeta_K = Inf` | `eta = b m + c' x (+ gamma' C)`, no intercept | `zeta_1 < ... < zeta_{K-1}` |
| Cumulative probit | as above with `G = pnorm` | as above | as above |

The mediator law is `N(i_m + a t, sigma_m^2)` or `Bernoulli(linkinv(i_m + a t))`.

### Exact references (independent of the estimator)

- **Binary mediator:** a two-component mixture, `p_t(k) = pi_t f(k | 1, x) + (1 - pi_t) f(k | 0, x)`.
- **Gaussian mediator:** Gauss-Hermite quadrature with 100 nodes (Golub-Welsch in base R); it matches
  `stats::integrate()` at `rel.tol = 1e-12` to 9.4e-16. The reviewer reproduced all eleven values below to six
  decimals with `integrate()`.
- **Cumulative probit, Gaussian mediator:** closed form
  `P(Y_t <= k) = Phi( (zeta_k - c' x - b mu_t) / sqrt(1 + b^2 sigma_m^2) )`; it matches quadrature to 2.8e-15.
- **Count support:** truncate at `K` with mixture tail mass below 1e-12 and assert the pmf sums to 1 within
  1e-10 (`K = 200` in the checks).
- **Covariates:** the row-weighted mean of the conditional exact values.

The reference lives in a test helper (`tests/testthat/helper-discrete-exact.R`) that shares no code with `R/`
and uses `integrate()`, not the quadrature of any `R/` evaluator.

### Numeric checks (2026-12-22, `exact.R`, seed 20261222, 1e6 Monte Carlo pairs per case)

`x = 1`, `x* = 0`, `i_m = 0` and `sigma_m = 1` for every Gaussian mediator. Binary mediator:
`logit pi_t = -0.2 + 0.8 t`. `z = (MC - exact) / MCSE`.

| Case | Inputs | Exact | MC | MCSE | z |
|---|---|---|---|---|---|
| P-G | Poisson Y, Gaussian M; a = .5, i_y = .2, b = .3, c' = .1 | 0.546260 | 0.546345 | 0.000435 | 0.20 |
| P-B | Poisson Y, binary M; log mu = .5 + .6m + .1x | 0.547361 | 0.547963 | 0.000455 | 1.32 |
| NB-G | as P-G, theta = 2 | 0.533853 | 0.533720 | 0.000437 | -0.31 |
| NB-B | as P-B, theta = 0.7 | 0.520011 | 0.519135 | 0.000451 | -1.94 |
| NB-B rerun | 4e6 pairs, seed 7 | 0.520011 | 0.519951 | 0.000225 | -0.27 |
| O-logit-G | K = 4, zeta = (-1, 0, 1.2), b = .8, c' = .3; Gaussian M, a = .6 | 0.565119 | 0.565625 | 0.000424 | 1.19 |
| O-probit-G | as O-logit-G, probit (closed form) | 0.594560 | 0.594071 | 0.000415 | -1.18 |
| O-logit-B | zeta = (-1, 0, 1.2), b = 1.1, c' = .3; binary M | 0.531150 | 0.531197 | 0.000416 | 0.11 |
| P-null | P-G with b = 0 | 0.500000 | 0.499970 | 0.000431 | -0.07 |
| P-G-cov | P-G plus binary C (P = .3; +.4 on M, -.5 on log mu), one row per pair | 0.543795 | 0.543692 | 0.000430 | -0.24 |
| P-G-c1 | P-G with c' = 1 | 0.568623 | 0.568774 | 0.000461 | 0.33 |

All `|z| < 2`; NB-B at -1.94 was rerun at 4e6 pairs (z = -0.27).

### Indirect effect

`ie_estimate` stays `a * b` on the outcome's link scale, as for binary outcomes today (Q5).

## Scope (v1)

| Item | In v1 | Note |
|---|---|---|
| Outcome Poisson (log) | slice 1 | other links and `quasipoisson` stop |
| Outcome NB2 (log), theta estimated | slice 2 | a fixed theta that the stored data contradict stops (D6) |
| Outcome cumulative logit, probit | slice 3 | extraction route decided after slices 1 and 2 (Q1); other links stop |
| `clm` scale, nominal or structured thresholds | no | `clm(scale = , nominal = )` and `threshold` other than `"flexible"` stop explicitly; `polr` methods other than `"logistic"`, `"probit"` stop |
| Mediator Gaussian, binary | yes | count or ordinal mediators are out |
| Covariates | yes | standardization over shared rows |
| `X:M` interaction | **no** | the held-level rules (#192) are Gaussian-only and `c'` does not cancel here; the guard keeps stopping it |
| Exposure offsets | no | needs P_med at a stated exposure (Q4); the formula guard already stops offsets |
| Weights, `subset` | no | unchanged (#228) |
| Parallel mediation, sensitivity tools, `mbco` | no | each stops with a probmed message; tests required |

### Methods by family

| Method | Poisson | NB2 | Cumulative link |
|---|---|---|---|
| plugin | core draw `rpois(exp(eta))` at `100 * n_sim` | `rnbinom(size = theta, mu)` | inverse CDF on `G(zeta - eta)` |
| parametric_bootstrap | `MASS::mvrnorm` on the coefficients, CRN (D2) | plus `log theta* ~ N(log theta_hat, (SE / theta_hat)^2)`, independent | joint draw of slopes and cutpoints; an unordered draw is invalid |
| nonparametric_bootstrap | `glm.fit(poisson())` per resample, CRN | `MASS::glm.nb()` per resample | `MASS::polr()` per resample |
| model_bootstrap | simulate `M*`, `Y* ~ Poisson`, refit (CRN as today) | `Y* ~ NB(theta_hat)`, refit | `Y*` from the fitted category probabilities, refit |
| mbco | stops | stops | stops |

The independent theta draw relies on the block-diagonal Fisher information of the NB2 log-link model
(cited, not re-derived; slice 2 checks it by simulation). Failed draws are counted by reason. The parametric
bootstrap gains the 99% completion rule of the refit bootstraps (`R/compute-model-bootstrap.R:115`) for the
new kinds only. This is new behavior: today a parametric draw is never invalid, and the Gaussian and binary
paths keep stopping on a non-finite draw. Unordered cutpoint draws were 0 in 1e5 in the reviewer's `ord.R`,
including a sparse top category (10 of 250), so the rule should rarely bind. New failure reasons:
`"empty_category"`, `"unordered_cutpoints"`, `"theta_nonconvergence"`, `"nonexistence"`.

## Design

**D0. Family-kind refactor, its own PR before slice 1.** One helper, `.family_kind(family)`, returns
`"gaussian"`, `"binomial"`, `"poisson"`, `"negbin"`, `"cumulative"` or `NA`. Every site that reads
`.is_gaussian()` as "Bernoulli otherwise" switches to the kind: the core, `.check_supported_data()`,
`.check_original_separation()` and the stop at `R/compute-core.R:36-41`, `.mb_draw()`, the nonparametric
refit and `.refit_equation()`. Re-grep `is_gaussian\|rbinom\|linkinv\|separation` before editing. No new
family is accepted in this PR. **Invariance:** `scripts/invariance-family-kind.R` installs `dc20a27` into a
temporary library, runs seeded calls under all five methods (Gaussian and binary mediator and outcome, with
and without covariates, a separated binary draw, an `X:M` model, the parallel path) and records estimates,
`boot_estimates`, `ie_boot_estimates`, interval ends, `diagnostics$failures` and `.Random.seed` after each
call. Each build runs in its own `callr::r()` subprocess with its own library path (two builds of one
package cannot share a session); the refactored build must reproduce every value with `identical()`, on the
same machine. This is the gate; it is part of the PR evidence and is repeated in each slice PR. A second,
weaker tripwire is committed: `tests/testthat/fixtures/family-kind-golden.rds` holds the same values rounded
with `signif(, 10)`, and a test compares `signif(current, 10)` with it, so CI catches a gross change on any
platform without the last-bit problem the X:M spec (rev 8) found for exact `.rds` values. The in-suite frozen copy of `.pmed_core_simple()` (as in `tasks/SPEC-xm-interaction-2026-12-20.md`)
covers the core only.

**D1. Kinds and theta.** NB is recognized by `startsWith(family$family, "Negative Binomial(")` with link
`log`; theta is read from `environment(family$variance)$.Theta`, never the rounded string, and must be
positive. `.supported_family()` accepts a kind only once its slice is advertised (D8).

**D2. Core and Monte Carlo error (finding 1).** `.pmed_core_simple()` gains `theta_y = NULL` (`Inf` is Poisson)
and `cuts_y = NULL` and draws by kind. The CRN path uses `qpois(u, lambda)`, `qnbinom(u, size, mu = )` and
`1 + rowSums(u > G(outer(-eta, cuts, "+")))`. **For the new kinds the parametric and nonparametric
bootstraps use the model bootstrap's scheme:** one `u <- .crn_uniforms(n_sim)` per call, reused for every
draw, and the control variate `draw_i - p_u(theta_hat) + point`, with `point` the plug-in at `100 * n_sim`.
Measured (`rev2.R`, 400 parametric draws, Poisson Y, Gaussian M, `n_sim = 1e4`), the SD of the Monte Carlo
draws over the SD of exact per-draw values:

| `i_y` | N | Exact SD | Fresh pairs | CRN |
|---|---|---|---|---|
| -1 | 250 | 0.0093 | 1.084 | 1.019 |
| -1 | 1000 | 0.0040 | 1.281 | 1.030 |
| 1.5 | 250 | 0.0199 | 1.014 | 1.017 |
| 1.5 | 1000 | 0.0103 | 1.110 | 1.006 |

This reproduces the reviewer's inflation (1.31 at `i_y = -1`, N = 1000; 1.281 here). The shared uniforms cut
it to 1.006 to 1.030 for these parametric runs without covariates; the reviewer measured 1.035 and 1.073 for
the nonparametric bootstrap with two covariates (`crn_np.R`). The control variate removes the bias on
average but not per dataset: one fixed `u` shifts both interval endpoints of a given dataset together. The
reviewer measured the SD of that shift (`crn_shift.R`) at 0.21 to 0.23 bootstrap SDs at N = 1000,
`i_y = -1`, `n_sim = 1e4`; 0.08 to 0.09 at `i_y = 1.5`; and 0.12 to 0.13 at `n_sim = 4e4`, for a net coverage
effect of about half a point. **`n_sim` choice:** the default stays 1e4 (the argument keeps its meaning for
every family). The study runs at 1e4, and the stability subset at 4e4 measures the remaining effect. If the
subset's coverage moves by more than 2 MCSE in any cell, slice 1 raises the default for the new kinds to 4e4
(Q9). The help text recommends `n_sim >= 4e4` for outcomes with a tie probability above 0.3. Alternatives rejected: (a) exact per-draw evaluation costs 1.4 ms without covariates but 1.39 s per
draw with 1000 distinct covariate rows (about 23 minutes for `n_boot = 1000`); it stays an option for later
(Q6). (b) Scaling `n_sim` with N cannot keep pace: the MC variance is fixed while the sampling variance falls
as 1/N. The Gaussian and binary paths keep their current draws (D0 invariance); switching them is #190's
decision, not this spec's.

**D3. Ordinal extract.** Both routes produce the same layout: `estimates` `y_X`, `y_M`, `y_<cov>`, cutpoints
`y_1|2`, ..., the joint `vcov`, `family_y = list(family = "cumulative", link = "logit" | "probit")`. The route
(a medfit issue for `polr`/`clm`, or a probmed converter) is decided after slices 1 and 2 (Q1).

**D4. Formula interface.** `family_y = poisson()` fits through `stats::glm`. New strings
`family_y = "negative_binomial"` (`MASS::glm.nb`), `"cumulative_logit"` and `"cumulative_probit"`
(`MASS::polr(Hess = TRUE)`), each after `requireNamespace("MASS")` (Q2). The formula method fits these itself,
so it knows the class; a `negative.binomial(theta)` family object passed as `family_y` stops (Q3). The
prior-weights and offset stop applies to each fit. The saved ordinal design omits the intercept column.

**D5. Guard and data checks.**

- Count outcome: finite non-negative whole numbers.
- Ordinal outcome: at least 3 levels, **every level observed** in the analysis rows (an empty level stops,
  Fact 8), cutpoint count equal to levels minus 1, cutpoints strictly increasing.
- **Theta at infinity (finding 2).** In every refit, a `glm.nb` result with `th.warn` set and theta above
  100, or any theta above 1e4, is a valid Poisson draw (`theta = Inf`, refit with `glm.fit(poisson())` for
  its coefficients). The Poisson limit is numerically close: P-G gives 0.545901 at theta = 100 and 0.546256
  at 1e4, against 0.546260 for Poisson (differences -3.6e-4 and -3.6e-6). `th.warn` with theta at most 100 is
  `"theta_nonconvergence"` (about 1 in 300 fits in the reviewer's low-mean cell). In the parametric bootstrap a
  `theta*` above 1e4 is drawn as Poisson.
- **Original fit at the boundary (decision A).** When the original fit has `th.warn` set with theta above 100,
  or theta above 1e4, `pmed()` proceeds with `theta = Inf` (Poisson), warns ("theta is at the boundary; the
  outcome is treated as Poisson"), and records `@diagnostics$theta_boundary = TRUE` and the fitted theta. The
  parametric bootstrap then draws no theta (all draws Poisson); the nonparametric and model bootstraps refit
  `glm.nb` with the per-refit rule above (the model bootstrap simulates `Y*` as Poisson). The mapping moves
  P_med by at most 3.6e-4 (about 0.04 bootstrap SD, reviewer). Rev 2's stop fired in 25.0% of datasets at
  N = 250 in the NB (theta 5, `i_y = -1`) cell, and in 4.3% (Gaussian M) and 6.3% (binary M) at N = 1000
  (reviewer `nb2.R`), so that cell could never have passed.
- **Fixed theta** is detected by the NB refit check in D6 (rev 2's separate `theta.ml` check is merged there).
- The guard message lists only advertised families.

**D6. Refit agreement (#209 semantics; findings 4 and review-2 M2).** Agreement is not provenance. Each refit
starts from the fitter's default start with tight control: `glm.control(epsilon = 1e-10, maxit = 100)`;
`polr` with `control = list(reltol = 1e-12)`. The tight `glm.nb` refit is wrapped in `tryCatch()`: it errored
on 10 of 200 simulated datasets (`rev3.R`; boundary data, per the reviewer). On error the refit is repeated at
default control; if that also errors, the status is `NA` (unverifiable, warns), as for other refit failures.

**Tolerances are in SE units** for the iterative fitters (NB and ordinal): each coefficient, and NB's theta,
must satisfy `|refit - extract| <= 0.01 * SE`, with the SE from the tight refit (`sqrt(diag(vcov))`,
`SE.theta`). Relative tolerances fail here: `glm.nb(epsilon = 1e-6)` is off by 4.75e-4 in theta and fits at
`epsilon = 1e-4` by 2.2e-3, so rev 2's 1e-6 relative tolerance rejected fits from its own grid. Measured against
the tight refit on the 180 interior datasets (`rev3.R`; N in {60, 250, 1000}, theta in {0.5, 2, 5}, `i_y` in
{-1, 1}), maximum over datasets:

| `glm.nb` variant | theta, SE units | coefficients, SE units | theta, relative |
|---|---|---|---|
| default control | 3.0e-7 | 2.9e-6 | 2.3e-7 |
| `maxit = 5` | 4.1e-8 | 8.1e-7 | 5.1e-9 |
| `init.theta = 1` | 1.8e-6 | 7.0e-6 | 1.0e-6 |
| `epsilon = 1e-6` | 1.3e-4 | 4.5e-4 | 4.8e-4 |
| `epsilon = 1e-4` | 1.8e-3 | 4.1e-3 | 2.2e-3 |

The 0.01 SE tolerance accepts every variant, with a margin of 2.4 over the loosest. **Fixed theta:** the NB
refit estimates theta, so a fixed-theta fit stops when its theta lies more than 0.01 SE from the ML value. On
the rev 1 dataset (theta-hat 1.9466, SE 0.4521) `negative.binomial(2)` is 0.12 SE away and stops; the reviewer's
dataset (theta-hat 2.1541, SE 0.4218) gave 0.365 SE. A theta fixed within 0.01 SE of the MLE (1.95: 0.007 SE) passes; that fit is the ML fit
to within the tolerance, and the theta SE comes from the refit, so nothing is lost. **Theta SE for the
parametric bootstrap** comes from the refit's `SE.theta` (or the formula interface's own fit). If the refit is
unavailable, the fallback is `MASS::theta.ml(y, mu_hat, limit = 100)`; its default `limit = 10` reported
"iteration limit reached" on 31 of 181 default fits, with relative errors up to 0.86 (reviewer `nb3.R`). If the
fallback warns, the parametric bootstrap stops for that extract. Theta is not compared when either theta is at
the boundary (D5); the coefficients still are.

Ordinal: the same 0.01 SE rule. Its grid (reviewer `ord.R`: another `polr` start 3.3e-4 relative, `clm` vs
`polr` 2.1e-4) is re-measured in SE units in slice 3 before the value is fixed. Poisson: `glm.fit` is
not iterative in theta, so the existing relative rule of `R/refit-check.R:164` is kept; slice 1 adds
`epsilon = 1e-4` and `1e-6` fits to its grid and switches to the 0.01 SE rule if they fail. Each slice states
the final tolerance in the code with its grid maximum. Covariance blocks only warn (as binomial, #209 Q3).
Risk R4 states what a 0.01 SE tolerance cannot detect.

**D7. Existence per draw and output (findings 5, 7).** Existence is checked by kind on the original fit and
on every refit draw, replacing the binary-only calls of Fact 3; a failure is reason `"nonexistence"`.

- Bernoulli: the existing LP, unchanged.
- Poisson: the MLE fails to exist when some direction `delta != 0` has `x_i' delta = 0` on every row with
  `y_i > 0` and `x_i' delta <= 0` on every row with `y_i = 0`, strict for at least one zero row (Santos Silva
  and Tenreyro 2010, *Economics Letters*). Implemented as a linear program with lpSolve beside
  `.detect_separation()`; slice 1 confirms the condition with a planted all-zero stratum.
- NB: the same recession directions as Poisson for any fixed theta (zero rows push `mu` to 0, positive rows
  bound it). Stated, not proved; slice 2 checks it on planted data.
- Cumulative link: the exact condition is not derived (R3), and a per-split binary screen is wrong: a
  separated split still gave a finite MLE (Fact 10). Rev 1's absolute bound of 30 on slopes is **dropped**: it
  depends on units (a valid slope of 76.35 after rescaling `m` by 1/100). Slice 3 stops on fitter error,
  non-convergence, an empty category, unordered cutpoints, or a Hessian that is not positive definite, until
  the condition is derived and reviewed.
- `@diagnostics$outcome_family` records the kind and `@diagnostics$tie_probability` records `P(Y1 = Y0)`
  from the point-estimate draws. `print()`/`summary()` state that ties get half credit and show the tie
  probability above 0.05.

**D8. Advertising.** Each slice lands in two PRs. PR (a) adds the code behind an internal option
(`getOption("probmed.family_<kind>", FALSE)`); the guard stops by default. PR (b), after the study passes and
the author accepts it, opens the guard for the passing (family, method) pairs only and adds NEWS, help, a
vignette section and the guard message.

## Slices

Order: D0 (refactor PR), then Poisson, NB, ordinal. Slice 1 carries D2 and the exact-reference helper.

### Slice 1: Poisson outcome

**Tests first (each must fail on `dev`):**

1. Guard: a Poisson extract with the option set passes; `quasipoisson`, `poisson("identity")` and a
   non-integer count stop.
2. Positive control: the core at `n_sim = 1e6` (seeded) lies within 4 MCSE of the exact value for P-G, P-B,
   P-null, P-G-cov and P-G-c1, in the RNG and the `u` paths.
3. Planted defects (mutation checks by `probmed-tester`), each must fail test 2: drop the half-tie credit
   (P-G to 0.4298); hold `c'` at 0 (P-G-c1 to 0.5440); swap arms (`1 - P_med`); evaluate `Y0` at `x*`
   instead of `x` (P-G-c1 to 0.859619).
4. CRN, spread and location: on the low-mean case (`i_y = -1`, N = 1000), the parametric and
   nonparametric draw SD is within 8% of the SD of exact per-draw values (fails with fresh pairs: 1.281;
   reviewer's nonparametric value with covariates 1.073). Over 40 seeded datasets, the SD of the interval
   endpoint shift (CRN minus exact per-draw endpoints) is at most 0.3 bootstrap SDs (reviewer: 0.21 to 0.23;
   with 40 datasets the SD estimate has a relative SE near 11%) and its mean is within 3 MCSE of 0. Planted
   defects, one per check: dropping the control variate must fail the shift-SD check (reviewer: 0.806
   bootstrap SDs, `crn_shift.R`); it cannot fail the mean check, because the anchor's Monte Carlo error has
   mean 0 over `u`. An anchor computed on a different `u` (or at a different `n_sim`) must fail the mean
   check. Drawing fresh `u` per draw must fail the spread check.
5. Each bootstrap method counts failures by reason and applies the 99% rule; a planted all-zero stratum
   gives `"nonexistence"` in refits and stops the original fit.
6. Refit check: a weighted and an offset Poisson extract stop; an unweighted one records
   `refit_verified = TRUE`; the D6 grid variations pass.
7. `mbco`, `pmed_sensitivity()`, `pmed_probability_sensitivity()` and the parallel path stop for a Poisson
   outcome.

**Acceptance:** tests pass; D0 invariance rerun identical; full suite with `NOT_CRAN=true`; `rcmdcheck`
0 errors, 0 warnings; `Rscript scripts/parity-manuscript.R` 0 FAIL, 0 DRIFT; `probmed-math-review` of the
estimand and the existence LP.

### Slice 2: negative binomial outcome

**Tests first:** NB-G and NB-B positive controls; theta read from the environment (a planted rounded theta
changes the estimate); the theta draw widens the interval (a planted defect that drops it must fail a
width test against a reference run); a boundary original fit warns, sets `theta_boundary = TRUE` and gives
the Poisson estimate (decision A); boundary refits become Poisson draws (a planted `th.warn` refit is counted
valid); on the rev 1 dataset `negative.binomial(2)` (0.12 SE) stops and `negative.binomial(1.95)` (0.007 SE)
passes; a planted error in the tight `glm.nb` refit falls back to default control; the `theta.ml` fallback
uses `limit = 100` (a planted `limit = 10` must fail on a dataset where it warns); the formula interface
reproduces a direct `glm.nb` fit; refit check as D6. **Acceptance:** as
slice 1, with the measured theta tolerance in the PR.

### Slice 3: cumulative-link outcome (logit, probit)

**Precondition:** Q1 settled. **Tests first:** O-logit-G, O-probit-G (closed form) and O-logit-B positive
controls; relabeling levels in the same order leaves P_med unchanged and reversing the order gives
`1 - P_med`; empty-level, two-level, unordered-cutpoint, `clm` scale, nominal and structured-threshold stops;
the formula interface reproduces a direct `polr` fit; unordered parametric draws are counted; refit check as
D6. **Acceptance:** as slice 1.

### Coverage validation study (one per slice, on hopper)

Truth for every cell comes from the exact reference. Main block (no covariates):

| Factor | Slice 1 (Poisson) | Slice 2 (NB) | Slice 3 (ordinal) |
|---|---|---|---|
| Mediator | Gaussian, binary | Gaussian, binary | Gaussian, binary |
| (a, b) | (0, 0), (.4, 0), (0, .3), (.4, .3), (.4, -.3) | same | same, b on the latent scale |
| Outcome level | `i_y` in {-1, 1.5} | (theta, `i_y`) in {(0.7, 1), (5, 1), (5, -1)} | K = 3 or 5, cutpoints symmetric or skewed (below) |
| Link | log | log | logit, probit |
| N | 250, 1000 | 250, 1000 | 250, 1000 |
| Cells | 40 | 60 | 160, or 80 pairing K with shape (Q7) |

The (5, -1) NB cell is the low-mean case where 27% of fits reach the theta boundary (finding 2). Cutpoints
are set at `eta = 0` from category probabilities: symmetric, equal probabilities (`zeta_k = G^{-1}(k/K)`);
skewed, (0.6, 0.3, 0.1) for K = 3 and (0.4, 0.25, 0.15, 0.12, 0.08) for K = 5. Mediator: `i_m = 0`,
`sigma_m = 1`; binary `logit pi = -0.2 + a t`. Outcome `c' = 0.1`.

**Covariate block:** per slice, mediator x (a, b) in {(.4, .3), (0, .3)} x N x the slice's outcome levels,
with `C1 ~ Bernoulli(0.3)` and `C2 ~ N(0, 1)`, effects 0.4 and 0.2 on M and -0.3 and 0.2 on the outcome's
linear predictor (16, 24 and 32 cells for slices 1 to 3, the last with logit only).

Methods: `parametric_bootstrap`, `nonparametric_bootstrap`, `model_bootstrap` (`n_boot = 1000`,
`n_sim = 10000`); the plug-in for bias only.

- **Replications:** R = 2000 per cell; MCSE of a coverage near 0.95 is 0.0049. Reported per cell: coverage
  over all attempts (incomplete = miss), coverage among complete runs, completion rate, mean bias with MCSE,
  median width, and failure reasons.
- **Decision rule (frozen, `docs/reports/CALIBRATION-2026-10-14.md`):** an exact 95% binomial interval for
  coverage; PASS inside [0.93, 0.97], FAIL wholly outside, INCONCLUSIVE otherwise. At R = 2000 PASS means an
  observed coverage in [0.9415, 0.9620]; FAIL-low is k <= 1836 (observed coverage <= 0.9180), and 0.9185 is
  the first INCONCLUSIVE value. FAIL-high is above 0.9770 (`rev2.R`; reviewer's exact check, review 3).
- **Advertising rule (decision B): only undercoverage blocks.** Recomputed exact-binomial thresholds
  (`rev3.R`): at R = 2000 a cell FAILs low when the observed coverage is at most 0.9180 (k <= 1836) and is
  INCONCLUSIVE-low in [0.9185, 0.9415); at R = 8000 FAIL-low is at most 0.9243 (k <= 7394) and
  INCONCLUSIVE-low is [0.9244, 0.9356).
  - A FAIL-low cell blocks the (family, method) pair.
  - An INCONCLUSIVE-low cell is rerun once at R = 8000 with fresh seeds; the rerun replaces its result. A
    FAIL-low rerun blocks. A rerun that is still INCONCLUSIVE-low does not block (undercoverage is not shown)
    and is reported in the docs as possibly slightly low (Q10).
  - A FAIL-high or INCONCLUSIVE-high cell does not block; the docs report the pair as conservative there.
  - The rule applies to every cell, the double null (0, 0) included.
  - Operating characteristic, P(block) for one cell by true coverage: 1.000 at 0.910, 0.953 at 0.920, 0.480
    at 0.925, 0.045 at 0.930, 0.000 at 0.940. So true coverage of 0.92 or less is caught reliably, and a cell
    near 0.93 (as in #47's 0.9345) usually is not. Rev 2's PASS-only rule failed the other way: at true
    coverage 0.975 P(PASS) = 0, and with 39 cells all truly at 0.95 at least one misses PASS with
    probability 0.82 (reviewer).
- **Stability subset:** R = 500 (MCSE 0.0097) in 8 cells (`i_y = -1` or theta = 5 with `i_y = -1`, or
  K = 5 skewed; N = 1000; both mediators; (a, b) in {(.4, .3), (0, .3)}) at 4 x `n_boot` and 4 x `n_sim`. A
  coverage shift above 2 MCSE against the main run flags residual Monte Carlo inflation.
- **Pilot first:** `sbatch` an array of 2 cells x 50 replications per method to measure time and memory, then
  size the main array. Pilot output is not pooled and uses its own seed family; main-run seeds are
  `20261222 + cell index` per slice, fixed in the study script before launch.
- Study code and results go where the author directs (earlier studies: the research repository), with the
  author's per-instance permission to write there.

## Open questions for the author

1. **Ordinal extraction (`polr`/`clm`):** a medfit issue or a probmed converter. Author decided 2026-12-22 to
   decide after slices 1 and 2.
2. **MASS:** move from Suggests to Imports once NB or ordinal formulas are advertised (recommended), or keep
   `requireNamespace()` stops?
3. **Fixed-theta NB in the formula interface:** stop on a `negative.binomial(theta)` family object
   (recommended), or fit `glm.nb` instead with a message?
4. **Exposure offsets:** out of v1 (recommended); later, P_med needs a stated reference exposure.
5. **IE scale:** keep `a * b` on the link scale (recommended for v1), or a mean-scale NIE with #191?
6. **Exact evaluator:** per-draw exact sums for the new kinds without covariates (1.4 ms per draw), after
   #190 settles its interface (recommended: later, opt-in)?
7. **Ordinal study size:** 80 or 160 main cells?
8. ~~Boundary original NB fit~~: settled by decision A (proceed as Poisson with a warning and a diagnostic).
9. **`n_sim` for the new kinds:** keep 1e4, raising it to 4e4 only if the stability subset shifts coverage by
   more than 2 MCSE (recommended, D2), or set 4e4 now?
10. ~~A rerun still INCONCLUSIVE-low at R = 8000~~: settled by decision D (does not block; reported as possibly slightly low).

## Risks

| ID | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | Residual Monte Carlo error after CRN: SD ratio up to 1.073 (nonparametric, covariates) and a per-dataset endpoint shift of 0.21 to 0.23 bootstrap SDs at low means | about half a point of coverage | stability subset at 4e4; Q9; Q6 |
| R2 | `glm.nb` or `polr` refits fail often at N = 250 | completion below 99%, NA intervals | failure reasons; completion reported; such pairs are not advertised |
| R3 | Ordinal MLE existence condition not derived | a silent estimate from a degenerate fit | interim stops in D7; derive and review in slice 3 |
| R4 | A 0.01 SE refit tolerance misses edits, weights or a fixed theta within 0.01 SE | an edited extract passes | such a fit is the ML fit within 1% of an SE; stated in docs; formula interface recommended |
| R5 | The refactor changes Gaussian or binary numbers or the RNG stream | published values move | D0 as its own PR; same-session golden values from `dc20a27` with `.Random.seed`; parity script 0 DRIFT |
| R6 | High tie mass makes P_med near 0.5 for a real effect | misreading | tie probability in diagnostics and print; vignette |
| R7 | Ordinal extraction stalls slice 3 | delay | slices 1 and 2 independent of it |
| R8 | The Poisson-limit rule (theta above 100 with `th.warn`) misclassifies a real but poorly estimated overdispersion | slightly narrow intervals | P_med differs by 3.6e-4 at theta = 100 (P-G); the NB study's (5, -1) cell tests the rule |

## Not verified

- The Poisson existence condition is cited; the NB one is argued, not proved; the ordinal one is not derived.
- Asymptotic orthogonality of theta and the NB2 coefficients is cited, not simulated.
- No timing for `glm.nb` or `polr` refits; the pilot measures it.
- The nonparametric CRN ratios with covariates (1.035, 1.073) and the endpoint shifts come from the
  reviewer's `crn_np.R` and `crn_shift.R`; they were not rerun for rev 3. Slice 1 test 4 rechecks them.
- The 0.01 SE grid covers `glm.nb` only; the ordinal and Poisson grids are measured in their slices.

## Review record

### Review 1 (rev 1, 2026-12-22): NOT READY (estimand confirmed; 8 major, 7 minor)

| # | Finding | Resolution in rev 2 |
|---|---|---|
| M1 | Fresh MC pairs in the parametric and nonparametric bootstraps inflate the spread (SD ratio 1.31) | D2: CRN with the control variate for the new kinds; ratio 1.281 to at most 1.03 measured; exact evaluation and scaling `n_sim` rejected with costs; slice 1 test 4 |
| M2 | Theta at infinity is common; calling it failure cuts the bootstrap selectively | D5: boundary refits are Poisson draws; only `th.warn` with theta at most 100 fails; low-mean NB cell added; original boundary fit still stops, with the reason stated (Q8; superseded in rev 3 by decision A) |
| M3 | A fixed-theta NB is undetectable in a bare extract | D4 (formula interface knows the class) and D5 (`theta.ml` on the stored data must match `.Theta` to 1e-6; 2.7e-2 for `negative.binomial(2)`; replaced in rev 3 by the 0.01 SE rule of D6) |
| M4 | A 100x multiple of a same-call refit difference is 0 | D6: grid of control, start and fitter variations; abs + rel rule of `R/refit-check.R:164`; preliminary tolerances (rev 3: SE units for NB and ordinal) |
| M5 | Refit existence checks are binary-only | D7: per-kind checks on every draw, reason `"nonexistence"`; call sites in Fact 3 |
| M6 | "No FAIL" lets a 0.93 coverage through | Study: PASS required outside the double null; INCONCLUSIVE rerun at R = 8000; thresholds stated (superseded in rev 3 by decision B: the disagreement was settled by the author) |
| M7 | The ordinal bound of 30 depends on units | D7: dropped; stops on fitter error, non-convergence or a non-PD Hessian instead |
| M8 | A frozen core copy cannot cover five methods or the RNG stream | D0: refactor in its own PR; golden values from `dc20a27` for all five methods and `.Random.seed`. Partial disagreement: generated in the same session, not committed fixtures, because of the cross-platform last-bit issue in the X:M spec |
| m1 | Table omits `i_m`, O-logit-B's `c'` and zeta | Added |
| m2 | Mutation "Y0 at x*" missing | Added (0.568623 to 0.859619) |
| m3 | Parametric 99% rule is new behavior | Stated, new kinds only; 0 of 1e5 unordered draws cited |
| m4 | Covariate cells, cutpoint shapes and the stability subset unspecified or small | Covariate block, cutpoint probabilities and R = 500 stability subset specified |
| m5 | Existence wording lacks `delta != 0` | Fixed |
| m6 | `clm` scale and nominal effects | Stop explicitly (Scope) |
| m7 | Manuscript invariance can be closed | Closed: `pmed.qmd:306-308` (Fact 12) |

### Review 2 (rev 2, 2026-12-22): NOT READY (3 major, 3 minor)

| # | Finding | Resolution in rev 3 |
|---|---|---|
| M1 | The original-fit boundary stop fired in 25.0% of datasets (NB theta 5, `i_y = -1`, N = 250), so that cell could never pass | Decision A: proceed as Poisson with a warning and `theta_boundary` diagnostic (D5); Q8 settled |
| M2 | The theta check stops valid fits: `theta.ml` at `limit = 10` warned on 17% of default fits; 1e-6 relative fails `epsilon = 1e-6` and `1e-4` fits | D5's check merged into D6; tolerances 0.01 SE, grid in SE units (`rev3.R`, max 4.1e-3 SE); `theta.ml` only as fallback, `limit = 100`; `negative.binomial(2)` still stops (0.12 SE on the rev 1 dataset, 0.365 on the reviewer's) |
| M3 | PASS-only advertising cannot pass conservative cells and fails healthy pairs by multiplicity | Decision B: only undercoverage blocks; thresholds at R = 2000 and 8000; operating characteristic stated; Q10 |
| m1 | CRN: endpoints shift per dataset; "at most 1.03" understated (1.035, 1.073 nonparametric with covariates) | D2 corrected; endpoint shift stated; `n_sim` choice (Q9); test 4 checks spread, mean shift and endpoint-shift SD |
| m2 | Golden values from two builds need separate processes; add a CI tripwire | D0: one `callr` subprocess per build with its own library; committed `signif(, 10)` fixture |
| m3 | Tight-control `glm.nb` refit errors on boundary data | D6: `tryCatch()`, fallback to default control, then status `NA` (10 of 200 errored in `rev3.R`) |

### Review 3 (rev 3, 2026-12-22): NOT READY (1 major, 3 minor), all fixed in rev 4

| Finding | Issue | Resolution |
|---|---|---|
| M1 | Test 4 tied "drop the control variate" to the mean check, which cannot catch it (the anchor's Monte Carlo error has mean 0 over `u`) | Test 4: that defect now targets the shift-SD check (0.806 bootstrap SDs vs the 0.3 bound); the mean check gets its own defect (an anchor on a different `u` or `n_sim`) |
| m2 | A 0.3 bound on an SD from 20 datasets is tight (relative SE about 16%) | 40 datasets |
| m3 | Rev 2 wording "FAIL below 0.9185" | FAIL-low is k <= 1836 (0.9180); 0.9185 is the first INCONCLUSIVE value |
| m4 | Reviewer's `negative.binomial(2)` distance was 0.34 SE with the rev 1 SE | 0.365 SE (theta-hat 2.1541, SE 0.4218); still stops |

Checks that passed in review 3: the 0.01 SE tolerance gives no false stops (max 1.3e-3 to 1.8e-3 SE at
N = 1000 and 10000, `epsilon = 1e-4`; 9e-4 at N = 50000) and still catches a fixed theta; decision A is
coherent (boundary bias about 0.13 bootstrap SD in the (5, -1) cell; mixed NB/Poisson refits move P_med by
at most 3e-4); the thresholds and P(block) reproduce exactly; Q10 matches decision B.
