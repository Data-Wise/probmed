# SPEC: use medfit's record of how each model was fitted

Status: rev 1, 2026-12-25, draft for review. Requested by the author on 2026-12-25. Base `dev` b7c17415.
Release (0.7.4 or later) and merge: the author's decision.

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
  the `X:M` route and `pmed_probability_sensitivity()`. The message names the equation and says that medfit recorded it. This
  comes before the refit.
- **R2. The recorded design replaces a missing one.** Where the refit check now gives up because the design cannot be rebuilt
  from coefficient names, it builds the design from the record and refits on that. Conditions: `data_rows` is every stored row
  in order, and `terms` is present. Agreement verifies the extract; disagreement stops.
- **R3. The refit check stays.** The record describes the fit at extraction, so it does not see an edited extract, and older
  medfit versions have no record.
- **R4. Level names.** A check that agreed only on a recorded design does not settle whether a coefficient name is a factor
  level or an interaction, so `.unverified_level_stop()` still applies to it.
- **R5. The strict `X:M` check does not use R2.** It keeps stopping when the design cannot be rebuilt from names. R1 applies.
- **R6. No new requirement.** probmed keeps `medfit (>= 0.21.3)`. The property is read only if it exists; `NULL`, `NA` and a
  missing equation mean unknown, and then everything behaves as in 0.7.3.
- **R7. Nothing else changes.** No estimate, interval or random draw changes for an extract that ran without a warning in
  0.7.3. The objects that probmed rebuilds internally (`.xm_as_mediation()`, `.parallel_view()`) carry the record along.

## Behavior change

A binary equation with constant weights stops when medfit recorded them; it warned before (spec #209, Q3: the check could not
tell weights from a robust covariance; now it can).

## Tests (`tests/testthat/test-recorded-fit.R`)

With a medfit that has the property (skipped otherwise): R1 for weights and offsets in either equation, constant weights in a
binary and a Gaussian equation, parallel mediators, `X:M`, the sensitivity function; R2 for `poly()`, a spline and set
contrasts, verified with no warning; an edited extract of that kind stops; R4 with an ambiguous level name; R5; estimates equal
to those of the formula interface. With and without the property: an extract whose record is `NULL` behaves as in 0.7.3.
Mutations: ignore the record; treat `NA` as unweighted; accept partial `data_rows`; skip R4.

The full suite runs twice: with medfit 0.21.3 and with medfit `dev`.
