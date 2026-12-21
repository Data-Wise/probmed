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

The outcome-model treatment level, the closed form, the scale of
`ie_estimate` and the single outcome residual variance are described
under "Treatment-by-mediator interaction" in
[pmed-formula](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md).
