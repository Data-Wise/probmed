# Compute P_med from MediationData

A
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
object records no case weights, offset, row index or formula, and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
assumes unweighted fits without offsets. Before any computation,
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
matrix passed to `lm(contrasts = )` is not recorded in the extract and
can stop as well.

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
  ...
)
```

## Details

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
  covariance (a robust covariance matrix, or constant weights, which
  leave the coefficients unchanged) also warns; a Gaussian equation's
  covariance matrix is not compared, so a robust covariance matrix is
  accepted.

The outcome is recorded in `@diagnostics$refit_verified` (`TRUE` or
`NA`), `@diagnostics$refit_reason` and `@diagnostics$refit_vcov_agrees`.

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

- `"nonparametric_bootstrap"` warns and names both sets of paths when
  its refit has other paths than your model and changing them alone, at
  the residual SDs of the refit, would move P_med by more than 0.01, for
  example with sampling weights or fixed intercepts or paths. It does
  not find clusters or fixed residual variances (GitHub \#219). For such
  a model use `"parametric_bootstrap"` with an unstandardized extract.

- `"mbco"` stops when the model fixes one of the two paths, because it
  estimates both.

- `"model_bootstrap"` stops when the model has covariates (GitHub
  \#242).

- A lavaan extract made with `standardized = TRUE` works with `"plugin"`
  only, because its data and covariance matrix are not standardized;
  every other method stops (GitHub \#241). An extract is not recognized
  as standardized when its paths are labeled `m_X` and `y_M` (treatment
  `X`, mediator `M`) and its residual variances are labeled. For an
  interval, standardize the columns before fitting the model.
