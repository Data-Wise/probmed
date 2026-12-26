# Spec: probmed 0.7.6 (stops for wrong estimates, recorded weights)

Status: rev 2, approved by the author on 2026-12-25. **Part B (section 3) was taken out of 0.7.6 on the same day** under the review rule of section 7: its
code was rejected by two independent reviews, after rev 1 of its spec had been rejected. Both searches can stop at the same local best fit, so the
check approves a P_med limit that is too narrow; 0.7.5 gives the same wrong limits on the cases compared. The work and both reviews are kept on the local branch
`wip/parallel-mbco-limits`. The rest of this file is the text as approved.

Scope from the author's answers (questions 1, 2, 6, 7 and 9 of
`GRILL-0.7.6-0.8.0-2026-12-25.md`). Rev 1 was rejected by two independent reviews; section 8 lists each finding and what changed.

## 1. Goal and scope

A patch release. No public function or argument changes. Three parts, one commit each, in the order C, A, B (A uses the record reader of C):

| Part | Issue | Result for the user |
|---|---|---|
| A. Stops | #247 | Models that `pmed()` computes wrongly stop and say what to use |
| B. Parallel `mbco` | #248 | Limits for P_med and the total indirect effect that are not cut short, missing or slightly off |
| C. Recorded weights | #219, PR #245 | Extracts whose models medfit recorded as weighted or with an offset stop |

**Not in scope:** computing the models of part A correctly; weights as a supported feature; clusters; the check for correlated mediator
residuals (0.7.5 warns when it cannot run); the 0.8.0 features.

**Compatibility:** `medfit (>= 0.21.3)` stays. medfit 0.27.0 records for each `lm()`/`glm()` equation: `terms`, `xlevels`, `contrasts`,
`weighted`, `weights`, `has_offset`, `offset`, `data_rows`. The property is read only after `S7::prop_exists()`; it is `NULL` for lavaan and
the SEM engine, and `terms`, `contrasts`, `weighted` and `has_offset` can be `NULL` or `NA`. **Unknown is its own state:** it never
counts as "plain", and 0.7.5 behavior then stays (a refit, or its warning or error).

**Order of checks, all before `set.seed()`:** arguments and model family, part C, part A, the 0.7.5 product-column stop, the refit check.

## 2. Part A: stops

Rule: stop when the extract **shows** a pattern that `pmed()` computes wrongly. A case the extract cannot show keeps the 0.7.5
behavior and is listed under "Not detected". Every method of `pmed()` stops, also `"plugin"`; `pmed_probability_sensitivity()` applies A2 and A3.

| # | Pattern | Stop when |
|---|---|---|
| A1 | Factor covariate whose dummy columns are not level indicators | P_med standardizes over the covariates, and in an equation that matters a column named `<factor><level>` is not the 0/1 indicator of that level. The equations that matter: the mediator model, and the outcome model only if the outcome is binary |
| A2 | Stored product `X * M` inside another term | a data column used in any outcome term other than as itself (`poly(XM, 2)`, `I(XM^2)`, `C:XM`, splines) passes the 0.7.5 test of `.product_column()` |
| A3 | Mediator model for a transformed mediator, `log(M) ~ ...` | the recorded response, after removing `(`, `I()` and `as.numeric()`, is not the mediator named in the extract. Each parallel mediator is checked. Needs the record |
| A4 | Parallel, factor treatment whose coefficient is not the active-minus-reference difference | the contrast column behind the treatment label is neither a level indicator with a zero reference row, nor, for two levels, a column whose two values differ by exactly +1. Each mediator model is checked |
| A5 | Parallel mediator model without an intercept and with a coefficient for every arm | the treatment label is `<variable><level>`, no intercept estimate, and every observed level of the variable has a coefficient. Covers factor, character and logical arms and `factor(T)1`. Each mediator model is checked |

**Where the coding comes from (A1, A4):** the equation's record first (`contrasts`, `xlevels`); otherwise the `contrasts` attribute of the data column. A
recorded name counts as indicators only for `contr.treatment` and `contr.SAS`; any other name counts as not indicators; a matrix is compared
numerically. No contrast function is called and no label is evaluated. Without a record or an attribute the coding is unknown.

**How a label is read (A2, A5):** as text. With the record, variable names come from `all.vars()` on the stored terms. Without it, a data column counts as used when
its whole name appears in the label outside a `<factor><level>` part. `poly(XM, 2)1` is not valid R code, so it is not parsed, and
`.coef_label_vars()` is not used, because it can evaluate a call.

**A5 is a restriction, not a proof of a wrong number:** when all reference-arm means happen to be 0 the number is right. The message says "not supported", as the message of A3 does.

**Must keep running:** Gaussian models with a sum-coded covariate; a Gaussian outcome with a sum-coded covariate in the outcome model only; `contr.treatment` with any
base and `contr.SAS`, also when set as an attribute; arms coded -0.5 and 0.5; `lm(I(M) ~ ...)`; `mediator = "log(M)"` when both models use `log(M)`; a
transformed outcome (P_med does not change under an increasing transformation); `0 + X + site` with a numeric `X`; `poly(C, 2)` without a product.

**Not detected (named in NEWS):** two numeric arm indicators (`0 + control + active`); a product plus another covariate (`H = X * M + C`); a product term when `data` was
not kept in the extract; a mediator transformed in the data before fitting, under the same name; and, without the record, `lm(contrasts = )` or
`options(contrasts = )` together with a term such as `poly()`, and all of A3.

Messages name the pattern, the variable and the alternative: default contrasts (A1, A4); `X:M` in the outcome model for a linear Gaussian interaction, and otherwise "not supported"
(A2; there is no parallel version); an intercept and a reference arm (A5); "not supported" (A3).

## 3. Part B: parallel MBCO limits

### Model

k mediators, `M_j = ... + a_j X + e_j`, `Y = ... + c' X + sum_j b_j M_j + e_y`, independent Gaussian errors, common complete rows. With the other terms
of each equation projected out: `S_j` = sum of squares of X and `R_j` = residual sum of squares for mediator j, estimate `ah_j`; for the
outcome (X also projected out) `G` = cross-product matrix of the mediators (not diagonal in general), `Ry` = residual sum of squares, estimates `bh`. Variances
`Vm_j`, `Vy`. `c` = chi-square(1) cutoff, `LR` = -2 log likelihood ratio.

### Why the accepted set is an interval

For fixed `(a, b)` the statistic is unimodal in each log variance, so every accepted point is joined inside the set to the one with its best
variances. There the statistic is `n * sum_j log1p((a_j - ah_j)^2 S_j / R_j) + n * log1p((b - bh)' G (b - bh) / Ry)`, which falls along the straight line to the
estimate. The set is therefore connected; it is also closed and bounded, because the statistic grows without limit in every direction. P_med and
`sum(a_j b_j)` are continuous, so their accepted values form a closed interval, and its limits are the smallest and largest value over the set. No search
range and no scan for a second piece are needed. Both reviewers derived this independently.

### The search (largest and smallest value over the set)

- **Total indirect effect.** For a given `a` the best `b` is explicit; maximize over `a` (k coordinates) where `LR_a <= c`:
  `dir * a'bh + sqrt(Ry * expm1((c - LR_a) / n) * a' G^-1 a)`. The result is per unit of X and does not depend on the contrast.
- **P_med.** For given `b`, `Vm`, `Vy` the best `a` is explicit. With `B = c - LR(ah, b, Vm, Vy) >= 0`, `delta` = contrast, maximize over 2k + 1 coordinates:
  `|delta| * (dir * sign(delta) * ah'b + sqrt(B * sum_j b_j^2 Vm_j / S_j)) / sqrt(2 * (sum_j b_j^2 Vm_j + Vy))`.
  All work stays on this normal-score scale; `pnorm()` is applied once, at the end.

### The check (smallest statistic at the limit)

Rev 1 checked that a point slightly outside the limit is rejected. That can approve a limit that is too narrow, because a poor constrained fit also looks like a
rejection. **New rule:** at a correct limit `t`, the smallest statistic over all parameters that give exactly `t` equals `c`. It is found by a second search in other
coordinates and from other starts:

- indirect effect: minimize over `a`: `n * sum_j log1p((a_j - ah_j)^2 S_j / R_j) + n * log1p((t - a'bh)^2 / (Ry * a' G^-1 a))`;
- P_med: minimize over `b`, `Vm`, `Vy`: `LR(ah, b, Vm, Vy) + (u - ah'b)^2 / sum_j(b_j^2 Vm_j / S_j)`, `u = t * sqrt(2 * (sum_j b_j^2 Vm_j + Vy)) / delta`.

| Smallest statistic minus `c` | Meaning | Action |
|---|---|---|
| within 1e-5 | the two searches agree | report the limit, `verified = TRUE` |
| below -1e-5 | the limit is too narrow, and the better point is known | restart the search from that point, at most 3 times |
| above 1e-5 | the second search did not get as far as the first | 24 more fixed starts, then as unresolved |
| still not within 1e-5, or not finite | unresolved | withhold **both** limits of that quantity, with a reason |

Before that, the parameters found are put into the raw-data likelihood: the statistic must be `c` within 1e-6 and the quantity must equal the limit. This catches a wrong
formula, not a poor search. Two searches that agree are strong numerical evidence, not a proof; the help page says "numerically checked", not "exact".

### Numerical rules

- Divide each mediator by `sqrt(R_j)`, Y by `sqrt(Ry)` and X by the root of its sum of squares **before** any factorization. Use QR and triangular
  solves, never `solve(G)`. Search steps are scaled to the size of the accepted set, `sqrt(expm1(c / n))`.
- Starts are fixed: the estimate and one per sign pattern of the paths, at most 32 patterns (k = 5); above that the 32 patterns nearest to the
  estimate. The user's random-number stream is not touched.
- Stops as today: a contrast of 0, models outside `mbco`'s support. **Withheld with a reason:** a residual sum of squares at rounding level, a rank-deficient design, a search that does not end.
- The point estimate stays as it is in 0.7.5 (corrected residual variances). The likelihood is centered at the maximum likelihood estimate, so with few rows the point
  estimate need not satisfy `LR <= c`; the limits are not widened for it.
- `diagnostics$pmed` and `diagnostics$ie` keep `status`, `endpoint_status` and `verified`; `reason` is added. P_med and the indirect effect are judged separately. `converged` keeps its
  meaning (P_med only). `"truncated"` no longer occurs for parallel models; `vignettes/parallel-mediation.qmd` and the tests that name it change.
- One mediator: the code of 0.7.5 stays.

### Evidence so far (scratch code, no package code)

- 60 random data sets (k = 2 to 4, n = 12 to 200, residual correlation of the mediators 0, 0.9, 0.999, paths from 0 to large): limits made too short by 0.01% of the
  width were found in **240 of 240** cases. In the same run the check found 18 limits that the unscaled first search had itself left short, by up to 0.04 in the statistic.
- With scaled steps, restarts and the extra starts: all 1,124 limits of 281 data sets were settled, 5 of them by one restart. Median time 0.5 s for all four limits. The run without the extra
  starts left 1 of 800 limits unresolved.
- The 2e-5 difference that rev 1 could not explain is an overshoot of 0.7.4 (coarse root tolerance): .1920341 is right, .1920538 is not.

## 4. Part C: recorded weights and offsets

Take PR #245, merged with current `dev`. An extract with a recorded weight or offset stops in every method of `pmed()` and in `pmed_probability_sensitivity()`, also
where the refit check cannot run. Changes to the pull request:

- **Order:** the original `X:M` extract is checked before it is converted, because the conversion can drop the record. The second check, on converted objects, stays.
- **Weights:** weights that all equal 1 within 1e-8 run (weights have no unit); any other weights stop, also constant ones.
- **Offsets:** only an offset of exactly 0 in every row runs. The pull request allowed 1e-8 in the units of the outcome, which is not small for an outcome in small units.
- `NA` flags are unknown, not plain.
- From 0.7.5 stay: the stop for a missing residual SD, the SEM refit note, the warning that the residual correlation could not be checked, and the stronger test for a formula without an intercept.
- lavaan extracts carry no record, so `sampling.weights` keep the 0.7.5 warning, and #219 stays open for them.

## 5. Tests (first, and failing for the stated reason)

- **A:** each pattern in every method, with the record and with the record removed; every item under "Must keep running", with its number compared to the default coding; one affected
  mediator among several; an unused factor whose dummy names clash; a planted malicious label that must not be evaluated.
- **B:** (1) k = 1 through the new code equals the 0.7.5 limits where those have status ok; (2) limits against an independent solver over all 3k + 2 parameters; (3) paths of 0.001 and 0.01 with k = 2 (cut
  short or missing today); (4) **the check itself:** limits planted 1e-4 and 5e-3 of the width too short are found, on a fixture whose old constrained fit accepts them (seed 469091, k = 4, n = 60); (5) X, each mediator
  and Y multiplied by constants from 1e-6 to 1e6: P_med unchanged, the indirect effect scaled; (6) reversed contrast, negated treatment and permuted mediators, as separate tests; (7) different covariates per equation; (8) P_med
  limits near 0 and 1; (9) a perfect fit is withheld; (10) `.Random.seed` unchanged.
- **C:** the tests of #245; an `X:M` extract with weights in the outcome model only, and with an offset of 1e-7; saved extracts from both medfit versions; medfit's own error class or probmed's message is accepted.
- Planted defects for every rule and every row of the check table.
- Seeded estimates, draws, limits and the final random-number state of unaffected calls are identical to 0.7.5; diagnostics may gain `reason`. No coverage simulation: the statistic and the cutoff do not change.
- **Both medfit versions:** hosted checks install CRAN medfit and never see the record. The suite is run by hand on medfit 0.27.0 before the release pull request, and the count of skipped tests is recorded.

## 6. NEWS and risks

NEWS says which models now stop, what is not detected, that parallel `mbco` limits change slightly in general and more near zero, and which results to rerun: parallel `mbco`, and any
result from a model named in part A or C, also when it was fitted with an older medfit.

| Risk | Guard |
|---|---|
| A stop hits a model that was right | the "Must keep running" tests; a run over all examples, articles and existing tests |
| A limit is too narrow | the check of section 3, restarts, the independent solver |
| Both searches miss the same better point | different coordinates and starts; not excluded, and the help says so |
| Large k is slow | the cap on starts; time for k = 6 and n = 50,000 recorded |

## 7. Work, if approved

One branch from `dev`: C, then A, then B, one commit each, tests first; one review of the code; full checks on both medfit versions; pull request into `dev`.
**Review rule:** after two rejected rounds on the same part, that part is simplified to the 0.7.5 behavior or moved out, and the author is told. Rev 1 counts as the first
round for A and B. Part B can be released separately.

## 7a. Changes to parts A and C during the code review (2026-12-25 and 26)

- **A3** accepts another spelling of the mediator (`factor(M)`, `d$M`) when the unweighted refit reproduces the extract.
- **A4** accepts every coding in which two rows of the contrast matrix differ by exactly 1 in the treatment's column and nowhere else.
- **A1, A4:** only `contr.sum`, `contr.helmert` and `contr.poly` count as "not indicators" by name; another function is unknown (section 2 said any other name).
- **A2** also finds a product when the treatment is made in the formula or has contrasts such as (-0.5, 0.5). Columns of a **matrix covariate** went back to
  the 0.7.5 behavior after two rejected fixes (review rule); NEWS lists them as not detected.
- The messages say "no weights other than 1", because unit weights are accepted.

## 8. Review log (rev 1: Codex, and a second reviewer without shared context)

| Finding | Raised by | Result |
|---|---|---|
| B: checking just outside the limit can approve a limit that is too narrow | both | Accepted. Replaced; the new check was tested on planted errors (section 3) |
| B: restart impossible, the 0.7.5 fit returns no parameters | both | Accepted; the new check returns them |
| B: step outside [0, 1] near the ends | both | Accepted; normal-score scale throughout |
| B: no rule for failed or perfect fits, `solve(G)` fails after rescaling, random starts | both | Accepted; numerical rules |
| B: the 2e-5 difference is the overshoot of 0.7.4 | Codex | Accepted; the open question is removed |
| B: the 50-row case with an error of 0.0015 cannot be identified | Codex | Accepted; replaced by a named fixture |
| A1, A4: the existing test flags every contrast attribute | both | Accepted; the coding itself is compared. (-.5, .5) reproduced: same P_med as default coding |
| A1: a sum-coded covariate only in a Gaussian outcome model is harmless | Codex | Accepted; only equations that matter |
| A2: misses `I(XM^2)` and `C:XM` | second | Accepted, reproduced: they run without a warning |
| A2: a real baseline covariate can equal `X * M` in the data, so only warn | Codex | **Not accepted.** An exact match in every row is what the 0.7.5 stop for a plain product column already uses; a warning would let the wrong number through |
| A2: `H = X * M + C` is missed | Codex | Accepted as "not detected" |
| A3: stops `lm(I(M) ~ ...)` and `mediator = "log(M)"` | both | Accepted; reproduced for `I(M)` |
| A5: character arms and `factor(T)1` | second | Accepted, reproduced: 0.811 instead of 0.592 |
| A5: the number can be right by coincidence | Codex | Accepted; worded as a restriction |
| A4: `lm(contrasts = )` and `options()` with `poly()` | both | Accepted, reproduced on both medfit versions: 0.454 instead of 0.592; found only with the record |
| A2, A3 also reach `pmed_probability_sensitivity()` | both | Accepted |
| C: the record is lost when an `X:M` extract is converted | Codex | Accepted; checked before the conversion |
| C: the offset tolerance depends on units, and "any weight stops" contradicts the pull request | Codex, second | Accepted; unit weights run, only an exact zero offset runs |
| Order C, A, B | second | Accepted |
