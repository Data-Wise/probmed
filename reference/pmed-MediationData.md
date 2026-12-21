# Compute P_med from MediationData

Compute P_med from MediationData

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
