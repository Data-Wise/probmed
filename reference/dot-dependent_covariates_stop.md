# Stop when the covariates of a binary model are too nearly dependent for the parametric bootstrap

Such a model needs the linear predictors, and the covariance matrix from
[`glm()`](https://rdrr.io/r/stats/glm.html) has lost them. Gaussian
models need only the paths, which stay right. The limit is on the
smallest eigenvalue of the correlation matrix of each equation's
coefficients (tasks/SPEC-bootstrap-draws-2026-12-27.md).

## Usage

``` r
.dependent_covariates_stop(extract)
```
