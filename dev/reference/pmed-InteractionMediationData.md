# Compute P_med from InteractionMediationData

Converts a
[`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
(a Gaussian outcome model with a treatment-by-mediator term) into a
held-level extract, then continues as the `MediationData` method.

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
  hold_at = c("x_value", "x_ref"),
  ...
)
```
