# ADR-006 Residual variances in the default method, and what probmed may assume about SEM extracts

## Status

Proposed 2026-12-31; the author answered the open items the same day (`docs/ideas/GRILL-sem-residual-variances-2026-12-31.md`). The table under "Decisions" says which parts the author has accepted. Nothing here is built, and nothing authorizes a release, a CRAN submission or a manuscript submission.

## Date

2026-12-31

## Context

The default method, `"parametric_bootstrap"`, keeps the residual SDs of a one-mediator model fixed. With strong effects its P_med intervals are then too narrow. `tasks/SPEC-residual-sd-draws-2026-12-30.md` (rev 5) says how the variances will be drawn, with the evidence and the tests. This record keeps the decisions behind it that outlive the spec, above all the one that also binds medfit.

For `lm()` and `glm()` fits the degrees of freedom are known. For SEM fits (lavaan, `medfit::fit_sem()`) probmed needs the standard error of each residual variance. The extract has it, but does not say which estimate is the variance: `M~~M` is its name only without a label, `M ~~ v*M` is stored as `v`, and a variance that the model fixes is not stored.

## Decisions

| # | Decision | State |
|---|---|---|
| 1 | `evaluator = "simulate"` keeps the SDs fixed, because it exists to give results close to those of 0.8.0 | accepted 2026-12-30 |
| 2 | All model types with a Gaussian variable draw their residual variances, not only those with two | accepted 2026-12-30 |
| 3 | An SEM variance is identified by its name, never searched by its value. Otherwise it stays fixed, with a warning | accepted 2026-12-31, subject to the reviews |
| 4 | The named estimate must also equal the stored `sigma^2`, with a standard error above 0 and more than 2 degrees of freedom | proposed, from the reviews |
| 5 | SEM fits are part of 0.13.0, with their limits stated | accepted 2026-12-31 |
| 6 | The variance work does not wait for medfit | accepted 2026-12-31, with 3 |
| 7 | medfit records the source of each residual variance, in the same release as `residual_cov`. 0.13.0 uses the record if it is on medfit's `dev` in time, and does not wait for it | accepted 2026-12-31 |
| 8 | probmed respects a covariance of two mediators that the user states as 0 in medfit, in 0.13.0. For this, 0.13.0 waits for reviewed code on medfit's `dev`, not for its release | accepted 2026-12-31 |
| 9 | The bug with standardized lavaan extracts is fixed in 0.13.0, without a patch release | accepted 2026-12-31 |

## Alternatives considered

- **Find a labeled variance by its value** (rev 4 of the spec). Rejected: it takes a wrong parameter without a message. With `Y ~~ 1*Y` it found a covariate path that was 1 after a change of units, and `X~~X` for a balanced treatment of -1 and 1.
- **Leave SEM fits out until medfit records the source** (Codex Astra). Safer, because a name is no proof: a path with the label `"M~~M"` that equals the variance passes. Not chosen: that case is contrived, and SEM intervals would stay at 77% to 89% coverage in the simulated cases, against 82% to 94%.
- **Stop when the variance cannot be identified.** Rejected: it breaks right models that run today, such as those with a fixed variance.
- **Draw from the stored data by least squares instead.** Rejected: it gives uncertainty to variances that the model fixes, and ignores weights, clusters and constraints.

## Consequences

- SEM fits improve but stay below 95%, far below in small samples (82% with 20 rows and three covariates). Their variances and standard errors do not count the estimated coefficients. The help must say so.
- A right model with a fixed variance gets a warning. Its text must not advise to free the variance or to remove a label.
- If medfit adds the record, intervals of models with a labeled variance change once more, with the same version of probmed.

## What probmed and medfit agreed on

Between the two sessions on 2026-12-31. These are working agreements; each release stays the author's decision.

- Both use the divisor `tr(P_j P_l)` for the residual covariance of two mediators. Either side tells the other before changing it. `method = "mbco"` still assumes independent residuals.
- probmed replaces the covariance block of the `a` paths and never adds to it. medfit writes it to `m{j}_*` and `a{j}` alike. With such a block inserted into test extracts, the results of ordinary models did not change; for a mediator model with `poly()` the default method's did.
- probmed counts the fitted rows by `equations$<m or y>$row_names`, not by `n_obs` or `data_rows`.
- The new property `residual_cov` (names not final) tells a stated 0 (`status = "zero"`) from a pair that was not computed (`"not_computed"`). An extract without the property means "not recorded", never 0. Decision 8 must be on probmed's `dev` before medfit releases it.
- A record of the source needs more than position and free, fixed or tied: also bounds, sharing and constraints, and whether the extract is standardized.

## Bugs found on the way

All were reproduced on `1e8829ae` with medfit 0.29.0 and lavaan 0.7.4. The first is fixed; the others are open.

| Bug | Effect | Where it goes |
|---|---|---|
| A standardized lavaan extract passes the guard when the paths are labeled `m_X`, `y_M`, `y_X` (treatment `X`, mediator `M`) and both residual variances have labels; with several mediators, labels on the residual variances are enough | **Wrong P_med:** 0.987 instead of 0.773 in our example, and no message about the scale | fixed in `.sem_standardized_stop()` (decision 9). A first fix compared values and was wrong in Codex's review of the code; the covariance row now identifies the path. Still hidden, on purpose: a model whose paths are all exactly 0, because a check for it would stop right models |
| The covariance-row version of that check, reviewed on 2026-12-31 after it was merged: a variance label such as `m_2` was read as a coefficient name, and labels on paths were counted as variances | With several mediators and medfit up to 0.30.0, a standardized extract still passed: interval 0.496 to 0.627 instead of 0.552 to 0.588. A right model with fixed residual variances and labeled paths stopped (only on `dev`, never released). The tests did not notice when the row check was off for several mediators | fixed: only medfit's own names (`a1`, `b1`, `c_prime`) are read by spelling; labels of paths are found by their covariance row and value, or counted against the unnamed covariate paths. A rule that standardized residual SDs are at most 1 was tried and dropped: a residual covariance between mediator and outcome can bring one above 1. Accepted: a right model that fixes all residual variances and labels as many intercepts or covariances stops, and the message says to remove the labels |
| `fit_sem()` extracts are not checked for a `sigma` that disagrees with its variance | An edited extract runs without a message | decision 4 covers the default method |
| lavaan fits with one label for both variances (`M ~~ v*M`, `Y ~~ v*Y`) stop with "Rename the conflicting variables" | The advice does not fit: the name is a label | message only |
| `scripts/compare-builds.R`: calls share their arguments | Some calls labeled as seeded run without a seed, and all `X:M` calls use `outcome_treatment = "x_ref"`, so the script covers less than its labels say | acceptance 3 of the spec |
| Six test failures in `test-sem-extracts.R` with medfit's development version 0.30.0.9000, before and after the fix | It standardizes the covariance matrix too, so the default method is right for some standardized extracts where the tests expect a stop | tests updated for medfit 0.31.0. The author wants such extracts allowed, with a message about the units. The message waits for medfit's record (decision 7), because the extract does not say that it is standardized |
| The spec up to rev 4 claimed coverage for lavaan fits with missing values and for a shared label | `pmed()` stops for both | corrected in rev 5 |

## Review record

2026-12-31: the spec (rev 4) by Codex Astra and Neon, both not ready; those two reviews by Fable, ready after repairs; the name-only rule by Codex Astra (broken) and Neon (keep the design, change the rule). What was confirmed, adopted and rejected is in the review log of the spec.
