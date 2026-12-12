# Fitted parameters and contrast for the sensitivity analysis

`fit` is a `PmedResult` (uses its own `x_ref`, `x_value`) or a
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
(uses `x_ref`, `x_value`, default 0 and 1 as in
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)).
Returns `a`, `b`, `sM` (mediator residual SD), `s` (outcome residual
SD), the contrast `Delta` and `mu = a * b * Delta`.

## Usage

``` r
.pps_prepare(fit, x_ref = 0, x_value = 1)
```
