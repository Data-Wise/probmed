# SPEC: use medfit's record of how each model was fitted

Status: rev 2, 2026-12-25, after one adversarial review (last section). Requested by the author on 2026-12-25. Base `dev` b7c17415.
Release (0.7.4 or later) and merge: the author's decision.

Built in 0.7.6 with the changes of part C of `SPEC-0.7.6-2026-12-25.md`, which replace R1's tolerance for offsets and the order of the checks.

## Problem

`pmed()` finds weights and offsets by refitting each equation of an `lm()` or `glm()` extract on the stored data (#209, #218).
That check has two gaps:

1. A refit cannot see what leaves the numbers unchanged. Constant weights in a binary equation change only the covariance, so
   `pmed()` warns and continues, although the intervals use a covariance for a weighted fit.
2. When the design cannot be rebuilt from coefficient names (`poly()`, splines, a factor with its own contrasts), the refit is
   not run. The estimate comes with a warning, and a weighted fit of that kind gets the same warning as a valid one.

medfit 0.26.0.9000 (Data-Wise/medfit#790) records each regression in `equations`: `weighted`, `has_offset`, `data_rows`,
`terms`, `xlevels`, `contrasts`. `NULL` means not recorded, never unweighted.

## Rules

- **R1. A recorded weight or offset stops**, in any equation, under every method, for `MediationData`, `ParallelMediationData`,
  the `X:M` route and `pmed_probability_sensitivity()`. It comes before the refit. The message names the equation (in a
  parallel extract, the mediator) and says that medfit recorded it. A value counts when it differs from 1 (weights) or 0
  (offset) by more than 1e-8: `n * w / sum(w)` differs from 1 by rounding, and the refit check decides there.
- **R2. An extract that cannot be refitted still warns**, but the warning no longer says that weights and offsets are unknown
  when medfit recorded that there are none. It says that the coefficients could not be checked against the stored data.
  `print()` follows, through `@diagnostics$refit_recorded`.
- **R3. The refit check stays.** The record describes the fit at extraction, so it does not see an edited extract, and older
  medfit versions have no record.
- **R4. No new requirement.** probmed keeps `medfit (>= 0.21.3)`. The property is read from the object only if it exists;
  `NULL`, `NA` and a missing equation mean unknown, and then everything behaves as in 0.7.3.
- **R5. `.xm_as_mediation()` carries the record** by assignment, only when both objects have the property. An extract saved
  under one medfit version and read under another then still works.
- **R6. No estimate, interval or random draw changes** for an extract that still runs.

## Behavior changes

An extract with a recorded weight or offset stops where 0.7.3 only warned:

- a binary equation with constant weights (spec #209, Q3: the refit could not tell weights from a robust covariance);
- an equation whose design cannot be rebuilt from names (`poly()`, splines, set contrasts), or without stored data.

## Tests (`tests/testthat/test-recorded-fit.R`)

With a medfit that has the property (skipped otherwise): R1 for weights and offsets in either equation, constant weights in a
binary and a Gaussian equation, `poly()`, no stored data, parallel mediators, `X:M`, the sensitivity function, and rounding
near 1; the R2 texts; an edited extract with a clean record stops; the estimate of a plain extract equals that of the same
extract without its record. Always: an extract whose record is missing, `NULL` or `NA` behaves as in 0.7.3. The existing
tests of the refit check use `extract_unrecorded()`, so they test the refit under every medfit version.

Mutations: ignore the record; treat `NA` as recorded plain; drop the rounding rule; drop the record in `.xm_as_mediation()`.

The full suite runs twice: with medfit 0.21.3 and with medfit `dev`.

## Dropped after the review: verifying more designs from the record

Rev 1 also refitted on the recorded design when names were not enough. The review showed, by experiment, that this would mark
wrong results as verified and remove their only warning:

| Extract | P_med | Correct |
|---|---|---|
| binary outcome, factor with sum contrasts | 0.641 | 0.573 |
| stored product `XM` inside `poly(XM, 2)` | 0.562 | 0.671 |
| parallel mediators with residual correlation -0.92 and `poly(C, 2)` | 0.704 | 0.911 |
| `log(M)` with `poly(C, 2)` | 0.6625 | 0.768 |

These numbers are the same in 0.7.3, where they come with the "could not check" warning. The computing methods rebuild designs
from names on their own, so the record must first be used there. That is a separate change and needs its own spec.
