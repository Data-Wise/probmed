# Compute P_med from InteractionMediationData

Converts a
[`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
(a Gaussian outcome model with a treatment-by-mediator term) into an
extract evaluated at the outcome-model treatment level, then continues
as the `MediationData` method.

## Usage

``` r
## S7 method for class <medfit::InteractionMediationData>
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

The mediator and outcome must be continuous Gaussian variables. `medfit`
already rejects a non-Gaussian or non-identity family with an
interaction;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
adds its own check on the stored data and stops, naming GitHub \#192,
when the mediator or outcome column is not numeric (factor, logical or
character) or has at most two distinct non-missing values (this column
check needs the data stored in the object and is skipped when `@data` is
`NULL` or lacks the column), or when either residual standard deviation
is not finite and positive. A linear-probability fit of a binary
mediator or outcome with an interaction is therefore not supported.

The object must also pass a consistency check: an unweighted refit of
both equations from the data stored in it must reproduce every
coefficient, the covariance matrix and both residual standard
deviations. Otherwise
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops, because it cannot verify that the stored data and unweighted fits
without an offset give this extract. The check therefore also rejects a
robust (sandwich) covariance matrix and an outcome model without an
intercept. Factor and logical covariates with default contrasts are
rebuilt from their coefficient names. The check cannot be run when
`@data` is `NULL`, with [`poly()`](https://rdrr.io/r/stats/poly.html) or
spline terms, or when a coefficient name could be either a data column
or a factor level;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
then stops. The formula interface of
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
fits both models itself and covers these cases.

The outcome-model treatment level, the closed form, the scale of
`ie_estimate` and the single outcome residual variance are described
under "Treatment-by-mediator interaction" in
[pmed-formula](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md).
