# Require that refitting from `extract@data` reproduces the supplied fit.

The nonparametric bootstrap and MBCO rebuild unweighted least-squares
models with intercepts from the data. A fit that used weights, no
intercept, another estimator, or predictors that cannot be rebuilt from
the data would otherwise get intervals for a different model. MBCO
always puts the treatment in the outcome model, so it also needs the
treatment among the supplied outcome predictors.

## Usage

``` r
.pmed_parallel_require_reproducible(extract, method)
```
