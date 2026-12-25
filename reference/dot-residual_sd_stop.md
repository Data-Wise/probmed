# Stop when a Gaussian model has no residual SD

With both SDs taken as 0, each simulated P_med would be 0 or 1. A pooled
object from missingmed has neither SD. An SD of 0 is a value and passes;
a binary model needs none.

## Usage

``` r
.residual_sd_stop(extract)
```

## Arguments

- extract:

  A `MediationData` extract.
