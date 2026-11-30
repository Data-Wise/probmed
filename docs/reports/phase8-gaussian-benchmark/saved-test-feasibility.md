# P8-R2: Frozen-data feasibility and scoring objective

**Disposition:** The frozen archive can score candidates whose true-target
decision and paired interval endpoints are determined by stored summaries.
It cannot score an arbitrary new signed-path ordering. Such a candidate must
first prove that its required statistic is reconstructible from the saved
fields; otherwise offline T5 replay is infeasible. This audit did not score a
candidate.

## Frozen input inventory

The input is
`inst/sim/results/calibration/mbco_null/replications.csv.gz`, SHA-256
`68afde94d6767b941dfc5397bb8c578d7ab47566352fe68061ba7792aa3a048c`.
Read-only inspection found 200,000 rows and 12 columns:

`task, h_a, h_b, N, cov, rep, truth, lr_true, lr_a0, lr_b0, ci_lower, ci_upper`.

The design is 100 cells with 2,000 rows each: `h_a,h_b` each range over
`0, 0.5, 1, 2, 4`, crossed with `N=100,1000` and `cov=FALSE,TRUE`.
The true probability range is 0.5 to 0.5418300073. `ci_lower` and `ci_upper`
are present only for replications 1–50 in each cell: 5,000 paired endpoint
rows total. Both endpoints are missing on the other 195,000 rows. There are
no signed fitted path coefficients, raw mediator/outcome observations, or
residualized treatment sums of squares in the archive.

## What can be reconstructed

- The truth and the stored profile LRs permit coverage replay for a proposed
  decision rule when that rule's true-target decision is a function of the
  saved fields. The absolute standardized fitted paths can be recovered as
  `x_j = sqrt(N * expm1(lr_j0 / N))` from `lr_a0` and `lr_b0`.
- Baseline probability-scale endpoint pairs are available for 50 replications
  per cell. The existing feasibility audit reconciled all 5,000 pairs to the
  canonical χ²₁ profile to a maximum probit-scale discrepancy of
  `7.20e-10`; it also documents a route to candidate paired widths for
  profile-LR cutoff changes.
- A new candidate can be evaluated offline only if its true-target decision
  and its paired width calculation are both determined by the archived
  summaries/endpoints, with the needed sign behavior proved. The old
  profile-LR endpoint reconstruction does not automatically apply to a new
  acceptance ordering.

## What is missing for a general changed ordering

The archive does not retain signed `a_hat` and `b_hat`, their joint fitted
product sign, or raw datasets from which to refit them. `lr_a0` and `lr_b0`
recover magnitudes only. `lr_true` is one likelihood-ratio value at the
simulation truth, not the candidate test statistic for every hypothesized
`P_med`. Therefore a sign-sensitive non-LR ordering, or an inversion needing
the full observed statistic as a function of candidate target, cannot be
scored from this file unless a separate reconstruction identity is proved.
The width endpoints on 50 rows per cell do not restore missing sign data for
the other 195,000 rows. The T5 grid also covers only the listed nonnegative
`h_a,h_b` values; it is a finite design screen, not a uniform-coverage proof.

**R2 conclusion:** theoretical work on a changed ordering can continue, but
candidate-specific saved-data scoring is conditional. Prefer an ordering
whose test statistic is provably a function of the saved summaries and whose
inversion endpoints can be conservatively bounded. If it requires absent
signed or raw data, do not substitute the old LR values or claim a T5 pass;
with the no-new-simulations constraint, empirical replay is then unavailable.

## Frozen acceptance objective

Keep the gates unchanged and score all 100 cells:

1. **Minimum coverage:** each cell uses its exact two-sided 95% Clopper–Pearson
   interval with 2,000 trials. A cell passes if its lower limit is at least
   0.94, fails if its upper limit is below 0.94, and is otherwise
   inconclusive. The aggregate passes only if all cells pass, fails if any
   cell fails, and is otherwise inconclusive. The exact lower limits at 1,900
   and 1,901 inclusions are 0.9395183 and 0.9400627, respectively; at least
   1,901 inclusions are needed to pass a cell.
2. **Origin coverage ceiling:** apply the same pointwise exact interval rule
   to each of the four `(h_a,h_b)=(0,0)` cells, with upper limit at most 0.97
   required to pass. Aggregate with the same fail/pass/inconclusive logic.
   These are pointwise Monte Carlo screening gates, not a familywise
   guarantee.
3. **Paired width:** on the `P_med` scale, divide the mean candidate width by
   the mean baseline χ²₁ width over the 50 archived endpoint pairs in each
   cell. Require ratio ≤0.995 in each of four origin cells and ≤1.01 in each
   of the 96 nonorigin cells. Propagate conservative candidate endpoint and
   saved-baseline endpoint/scale bounds through both means; the existing
   screen allows absolute probability error `1e-7` at each archived baseline
   endpoint, while candidate endpoint error needs its own bound. Pass if the upper
   ratio bound meets the threshold, fail if its lower bound exceeds it, and
   otherwise mark it inconclusive. Report the 95th percentile of paired
   width changes and all endpoint failures separately.
4. **Inversion validity:** the reported interval is the hull of all accepted
   target values in `[0,1]`. Evaluate coverage and width for that hull, even
   if the raw inverted set is disconnected, and report its components. An
   empty inversion fails the nonempty-interval requirement and counts as a
   coverage miss; do not record it as a zero-width success.

No candidate has been scored under these criteria. No simulation, model fit,
or profile re-optimization was run for this audit. Phase 8 remains NO-GO;
I7, package release, and pmed submission remain on hold.
