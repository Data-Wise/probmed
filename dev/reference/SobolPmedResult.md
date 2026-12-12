# Sobol / Variance-Scale Proportion Mediated Result

S7 class for the **Sobol (functional-ANOVA) proportion mediated**
`P_med^{sigma2} = V_med / V_T` (Paper 3 of the
P_med-for-modern-estimands program). On the variance scale the
proportion mediated is the first-order Sobol sensitivity index of the
outcome with respect to the mediated pathway: the share of the total
interventional outcome variance `V_T` explained by the mediated
component `V_med`. Unlike the additive split `TE = NDE + NIE`, the
variance decomposition `V_T = V_dir + V_med + V_int` always holds (the
interaction variance `V_int` is a separate non-negative term), so
`P_med^{sigma2}` is well defined even under treatment-by-mediator
interaction.

## Usage

``` r
SobolPmedResult(
  p_med = integer(0),
  se = integer(0),
  ci = integer(0),
  ci_wald = integer(0),
  ci_A = NA_real_,
  ci_B1 = NA_real_,
  ci_B2 = NA_real_,
  procedure = "B",
  boundary = logical(0),
  Pmed_upper = integer(0),
  S1_med = integer(0),
  ST_med = integer(0),
  Vd = integer(0),
  Vm = integer(0),
  Vdm = integer(0),
  VT = integer(0),
  Dm = integer(0),
  se_Dm = integer(0),
  se_B = NA_real_,
  vmed_split_p = NA_real_,
  vmed_split_reject = NA_integer_,
  theta = integer(0),
  method = character(0),
  se_method = "analytic",
  reps = 1L,
  n = integer(0),
  ci_level = integer(0),
  call = NULL
)
```

## Arguments

- p_med:

  Numeric: Sobol proportion mediated `V_med / V_T`.

- se:

  Numeric: standard error of `p_med` (delta-method, ratio identity).

- ci:

  Numeric length-2: **reported** confidence interval, selected by
  `procedure` – Procedure B (default, ungated) or Procedure A (gated).

- ci_wald:

  Numeric length-2: ungated symmetric Wald interval (always the Wald
  interval, even at the boundary).

- ci_A:

  Numeric length-2: Procedure-A (gated, pre-test) interval – the Wald
  interval off-boundary, or `[0, Pmed_upper]` at the boundary.
  Pointwise- but **not** uniformly-valid (see Coverage caveat).

- ci_B1:

  Numeric length-2: Procedure-B interval from the **same-sample**
  `Delta_m +/- z * se_B` mapped through `delta -> (c_m/V_T) delta^2`
  (efficient), intersected with `[0, 1]`.

- ci_B2:

  Numeric length-2: **experimental** Procedure-B variant from a single
  decorrelated split (`Delta_m` point on one half, `se_B` on the
  independent half) mapped through the same square. Intended to break
  `Delta_m`/se coupling, but the half-sample center makes it
  high-variance and it did **not** improve near-null coverage in
  simulation – a K-fold-decorrelated se keeping the full-sample point is
  the open fix. Not recommended; use `ci` (B1).

- procedure:

  Character: `"B"` (default, same-sample `ci_B1`) or `"A"` (legacy
  gated). Controls which interval is returned in `ci`.

- boundary:

  Logical: `TRUE` when the split test does not reject `H0: V_med = 0`
  (the symmetric Wald CI is non-regular there).

- Pmed_upper:

  Numeric: one-sided Procedure-A upper bound for `p_med`.

- S1_med:

  Numeric: first-order Sobol index `V_med / V_T` (equals `p_med`).

- ST_med:

  Numeric: total Sobol index `(V_med + V_int) / V_T`.

- Vd, Vm, Vdm, VT:

  Numeric: direct, mediated, interaction, and total variance components.

- Dm:

  Numeric: mediated antecedent contrast `Delta_m`.

- se_Dm:

  Numeric: standard error of `Delta_m` (used by the boundary test).

- se_B:

  Numeric: standard error Studentizing the Procedure-B intervals: the se
  of `psi = Delta_m / sqrt(V_T)` rescaled to the `Delta_m` scale,
  `sqrt(V_T) * se(psi_hat)`. It accounts for the sampling error of
  `V_T`; equals `se_Dm` asymptotically at `Delta_m = 0`. The ratio
  `se_Dm / se_B` is the factor by which the pre-#67 interval was
  mis-scaled.

- vmed_split_p:

  Numeric: p-value of the sample-split boundary test of `H0: V_med = 0`.

- vmed_split_reject:

  Integer: `1L` if the boundary test rejects, `0L` otherwise (`NA` when
  the test was not run).

- theta:

  Numeric length-4: corner means `theta(a, a')`.

- method:

  Character: estimation method.

- se_method:

  Character: `"analytic"` (default, influence-function se, calibrated
  from strong effects to the null) or `"bootstrap"` (nonparametric
  resample-and-refit se; an option, not a remedy). See the boundary
  coverage section.

- reps:

  Integer: number of repeated cross-fitting fold draws averaged for the
  point estimate (default `1`); `reps > 1` makes the point estimate
  reproducible across fold draws (mean DML aggregation; small efficiency
  effect).

- n:

  Integer: sample size.

- ci_level:

  Numeric: confidence level.

- call:

  Call: original call.

## Details

Writing the four corner means as `theta(a, a') = E[Y(a, M(a'))]`, the
contrasts are the direct antecedent `Delta_d`, the mediated antecedent
`Delta_m`, and the interaction remainder
`R = theta_11 - theta_10 - theta_01 + theta_00`. With Bernoulli tilt
variances `c_d = p_d(1 - p_d)` and `c_m = p_m(1 - p_m)`,
`V_dir = c_d Delta_d^2`, `V_med = c_m Delta_m^2`, `V_int = c_d c_m R^2`,
and `V_T = V_dir + V_med + V_int`. The estimator is the cross-fitted
one-step estimator built on the shared triply-robust corner
pseudo-outcomes (the same engine as
[`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md)
and
[`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md));
the delta method propagates the corner influence functions through the
quadratic `V`-components and the ratio identity to a standard error for
`P_med^{sigma2}`.

**Boundary remedy.** Because `V_med = c_m Delta_m^2` is a squared
quantity, its influence function
`phi_{V_med} = 2 c_m Delta_m phi_{Delta_m}` degenerates as
`Delta_m -> 0`, deflating the Wald standard error and collapsing
coverage at the null `V_med = 0`. The null is equivalent to
`Delta_m = 0`, which has a regular root-`n` influence function.
Following Williamson et al. (2021, *Biometrics*), the boundary is tested
with a sample-split statistic that estimates `Delta_m` on one half and
its standard error on the independent other half (so `z ~ N(0, 1)` even
at the boundary).

**Two interval procedures.** The default reported `ci` is **Procedure
B**: the image of the regular two-sided Wald CI for
`psi = Delta_m / sqrt(V_T)` under `psi -> c_m psi^2`, written on the
`Delta_m` scale as `Delta_m +/- z * se_B` mapped through
`delta -> (c_m/V_T) delta^2` (`ci_B1`/`ci_B2`).
`se_B = sqrt(V_T) * se(psi)` uses the influence function of `psi`,
`(phi_Delta - Delta_m phi_VT / (2 V_T)) / sqrt(V_T)`, so it accounts for
the sampling error of `V_T`; it equals the `Delta_m` se only at
`Delta_m = 0` (#67: Studentizing by `se_Dm` instead gave limiting
coverage `2 Phi(z rho) - 1`, `rho = se_Dm / se_B`, e.g. 0.67 at nominal
0.95). Procedure B avoids pre-test selection. See below for coverage
near zero and full mediation. The reported `ci` is `ci_B1`, the
same-sample image (centered at the full `Delta_m`, so it always brackets
`p_med`); `ci_B2` is an *experimental* single-split variant that did not
improve coverage (see its note). **Procedure A** (`procedure = "A"`,
`ci_A`) is the legacy *gated* rule: Wald on rejection, one-sided
`[0, Pmed_upper]` otherwise.

**Coverage near the boundary (A-15).** Two distinct issues.

*(1) Procedure A is not uniformly valid.* As a pre-test (gating) rule A
is only pointwise valid: near the boundary it routes downward-selected
`Delta_m_hat` to the contracting one-sided bound, a Leeb-Potscher
post-selection effect. Prefer B, which does not gate. (Measured
2026-08-22: A covers 0.90-0.92 at the transition, B 0.95-0.97.)

*(2) The near-null `Delta_m` standard error – exact after the
corner-weight fix (2026-08-22).* Against exact truth in six cells (n =
800 and 3000; strong, intermediate and near-null `Delta_m`; 250 datasets
each; `inst/sim/sobol_shipped_check.R`,
`inst/sim/results/sobol_postfix_summary.csv`,
`docs/specs/FINDINGS-2026-08-22-sobol-pmedw-postfix.md`) the analytic
influence-function se of `Delta_m` matches its sampling SD (ratio 0.99,
CV 0.08) from strong effects to the null, with `Delta_m` Wald coverage
0.95-0.96; the estimator's empirical SD is within 3% of an oracle's with
known nuisances; and `p_med`'s Procedure-B1 interval covers 0.952-0.996
(conservative under a strong interaction; 0.952 at the boundary with 98%
of draws gated). Those figures predate \#67 and used the `Delta_m` se;
away from the boundary they reflect cells with `rho >= 1` and do not
generalize (a binary-mediator cell with `rho = 0.5` covered 0.67; with
`se_B` it covers 0.87 at n = 2000 and 0.92 at n = 10000, alongside
`ci_wald`'s 0.84 and 0.92). With `se_B` (n = 2000, 400 draws each): at
the exact null `Delta_m = 0` the interval is conservative (0.998, about
20% wider than with `se_Dm`, because `se_B` carries the estimated
`Delta_m` and so grows with `|Delta_m|`; the boundary test is
unaffected); near the null (`p_med = 0.027`) it covers 0.925 (`se_Dm`:
0.853). **Full-mediation caveat:** `Delta_d = R = 0` is a second
degenerate point – there `V_T = c_m Delta_m^2`, `psi` is constant and
its influence function vanishes – so Procedure B under-covers in its
neighborhood (0.887 at `Delta_d = 3/sqrt(n)`, 0.920 at `Delta_d = 0.05`,
`p_med` about 0.97-0.98); a message flags `P_med >= 0.9`. The `se_Dm`
interval over-covered there (1.000) only because it was too wide. The
symmetric Wald interval for `p_med` under-covers near zero (0.74 at the
boundary – the same for the oracle: the square map, not the se), which
Procedure B avoids by construction.

*History.* Before the fix this entry reported three "pinned facts": that
a single fold partition was ~80% of `Var(Delta_m_hat)` near the null,
that the analytic se was ~0.8x its sampling SD so Procedure B covered
~0.85, and that a refit bootstrap (~1.25x, coverage ~0.97) was the
remedy. All three measured the corner-EIF weight bug fixed in PR \#34
(`.corner_fit()` weighted every row of a fold by its first row's
propensity; NEWS 0.4.0). Post-fix `reps > 1` has nothing left to remove,
and the bootstrap se is 0.84-1.05x the sampling SD (slightly *narrower*
at the transition); both remain options, not remedies.

**Practical guidance.** The analytic Procedure-B interval is the
default. See the coverage results above for the near-zero and
full-mediation cases. `reps > 1` makes the point estimate reproducible
across fold draws (small efficiency effect). `se_method = "bootstrap"`
is an option costing `B` (x `reps`) refits; post-fix it is not better
than the analytic se and slightly anti-conservative at the transition.
`V_T` is well calibrated throughout. Use `procedure = "A"` only to
reproduce the legacy gated behavior.

## References

Williamson, B. D., Gilbert, P. B., Carone, M., & Simon, N. (2021).
Nonparametric variable importance assessment using machine learning
techniques. *Biometrics*, 77(1), 9–22.
