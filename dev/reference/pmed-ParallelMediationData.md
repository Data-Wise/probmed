# Compute parallel (joint) P_med from a ParallelMediationData object

Computes the joint P_med for k parallel mediators (all moved together
from their control to their treated levels). Gaussian outcome and
mediators only. See
[`vignette("parallel-mediation", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md)
for the estimand.

## Usage

``` r
## S7 method for class <medfit::ParallelMediationData>
pmed(
  object,
  x_ref = 0,
  x_value = 1,
  method = c("parametric_bootstrap", "nonparametric_bootstrap", "plugin", "mbco"),
  n_boot = 1000,
  ci_level = 0.95,
  seed = NULL,
  ...
)
```
