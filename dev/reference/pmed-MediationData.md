# Compute P_med from MediationData

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
assumes unweighted fits without offsets, and an extract may have been
edited or, from medfit before 0.27.0, carry no record of them. Before
any computation,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
therefore refits each equation without weights on the data stored in the
object (`@data`), rebuilding factor, logical and transformed predictors
from their coefficient names, and compares every coefficient and, for a
Gaussian equation, the residual standard deviation. A binary equation is
refitted with its own family and link. This is an agreement check, not a
record of how the model was fitted: it detects weights, offsets, a
`subset`, models fitted to different rows and edited extracts (including
the `a_path`, `b_path` and `c_prime` slots) when they change a compared
quantity, not in every case. A factor coded with a custom contrast
matrix passed to `lm(contrasts = )` can stop as well.

## Usage

``` r
## S7 method for class <medfit::MediationData>
pmed(
  object,
  x_ref = 0,
  x_value = 1,
  method = c("parametric_bootstrap", "nonparametric_bootstrap", "plugin", "mbco",
    "model_bootstrap"),
  n_boot = 1000,
  ci_level = 0.95,
  seed = NULL,
  n_sim = 10000,
  outcome_treatment = c("x_value", "x_ref"),
  evaluator = c("exact", "simulate"),
  ...
)
```

## Details

Three kinds of model stop before the refit, because P_med would usually
be wrong (GitHub \#247):

- With a binary mediator or outcome, a factor covariate that is not
  coded by level indicators, such as one with sum contrasts. Use the
  default contrasts or the formula interface. A sum-coded covariate in a
  Gaussian model is accepted, because it cancels.

- A mediator model fitted for a transformed mediator, such as
  `log(M) ~ X`. Only medfit 0.27.0 or later records the response.
  Without the record the refit finds such a model, and when the refit of
  the mediator model cannot run, a warning says that this was not
  checked. Another spelling of `M`, such as `I(M)`, or `factor(M)` for a
  binary mediator, is accepted when the refit confirms the model.

- An outcome model that uses a stored product of the treatment and the
  mediator inside another term, such as `poly(XM, 2)`; see
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  for a formula.

Without medfit's record, contrasts are found only when they are stored
with the factor in the data, not when they came from `lm(contrasts = )`,
`options(contrasts = )` or `C(G, contr.sum)`.

- Extracts made by medfit 0.27.0 or later record the weights and the
  offset of each model. Recorded weights or a recorded offset stop
  first, also when a refit could not show them. Weights that are all 1
  (within 1e-8) and an offset that is exactly 0 in every row are
  accepted.

- A mismatch stops and points to the formula interface of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
  which fits both models itself.

- When the check cannot be run (no stored data, a variable missing from
  it, [`poly()`](https://rdrr.io/r/stats/poly.html) or spline terms, a
  coefficient name with two possible meanings, a factor with stored
  non-default contrasts, or an extract from a source other than `stats`,
  such as lavaan),
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  computes the estimate, warns once and
  [`print()`](https://rdrr.io/r/base/print.html) notes it; if the
  computation stops, no warning is given.

- A binary equation whose covariance matrix differs from its model-based
  covariance (a robust covariance matrix, or constant weights that
  medfit did not record) also warns; a Gaussian equation's covariance
  matrix is not compared, so a robust covariance matrix is accepted.

The outcome is recorded in `@diagnostics$refit_verified` (`TRUE` or
`NA`), `@diagnostics$refit_reason` and `@diagnostics$refit_vcov_agrees`.
`@diagnostics$refit_recorded` is `TRUE` when medfit recorded no offset
and no weights other than 1 (within 1e-8) in either model.

An extract also stops when a Gaussian model has no residual standard
deviation (`sigma_m` or `sigma_y`), as in an object pooled over
imputations with missingmed. Only `method = "nonparametric_bootstrap"`
can run without them, for a lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
extract that holds its data: it takes them from its refits.

An extract stops when a model has the treatment or the mediator inside
an interaction with a covariate or a transformation, such as
`X * poly(C, 2)`, `X * factor(G)` or `I(M > 0)`. The check reads the
coefficient names, so it does not find a column that you computed
yourself, such as `XC <- X * C`, or a term that names the variable in a
string, such as `I(get("M")^2)`. Without stored data it also misses a
term built from the factor behind the treatment, such as
`I(arm == "B"):C` with treatment `armB`. With stored data it misses that
term when `armB` disagrees with `arm` in some row.

An extract with a treatment-by-mediator interaction, such as the
`@source_extract` of a formula result with `X:M`, gets the strict check
described in
[pmed-InteractionMediationData](https://data-wise.github.io/probmed/dev/reference/pmed-InteractionMediationData.md)
instead (on its saved design when it has one, where a model without an
intercept is accepted); a mismatch, a non-Gaussian model or a check that
cannot be run stops (GitHub \#216).

For an extract from lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html):

- `"nonparametric_bootstrap"` and `"model_bootstrap"` refit both
  equations with an intercept, which these extracts do not carry (GitHub
  \#243). An intercept that your model fixes at 0 is refitted as free;
  use `"parametric_bootstrap"` for such a model.

- `"nonparametric_bootstrap"` warns and names both sets of paths, or
  both sets of residual SDs, when the other paths of its unweighted
  refit alone move P_med by more than 0.01, or the other paths and
  residual SDs together do (beyond the usual difference between dividing
  by n and by the degrees of freedom), for example with sampling weights
  or with fixed intercepts, paths or residual variances. It does not
  find clusters (GitHub \#219). For such a model use
  `"parametric_bootstrap"` with an unstandardized extract.

- `"parametric_bootstrap"` draws a residual variance with the standard
  error of the fit, also under a label. One that the model fixes stays
  fixed. That needs a medfit after 0.31.0, which records where the
  variances are; with an older one, or a saved extract, a variance is
  found by its own name only, such as `M~~M`, and a label or a fixed
  value keeps it fixed, with a warning. The draws do not respect bounds,
  and other constraints on a variance only approximately. In small
  samples the intervals stay too narrow, because lavaan's variances and
  standard errors do not count the estimated coefficients; use
  [`lm()`](https://rdrr.io/r/stats/lm.html) fits there.

- `"mbco"` stops when the model fixes one of the two paths, because it
  estimates both.

- `"model_bootstrap"` stops when the model has covariates (GitHub
  \#242).

- A lavaan extract made with `standardized = TRUE` works with `"plugin"`
  only; every other method stops (GitHub \#241), because each
  standardized path moves together with its residual SD, which the draws
  do not follow. For the same P_med with an interval, extract without
  `standardized = TRUE` and multiply the contrast by the SD of the
  treatment.
