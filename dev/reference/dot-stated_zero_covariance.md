# Did the user state that the mediators' residuals are not correlated?

medfit records `residual_cov = M1 ~~ 0*M2` (medfit after 0.31.0). It
counts only when every pair has it. No property and `NULL` mean "not
recorded", and `"not_computed"` is not a statement. Only for
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) fits: those of an SEM need
the standard errors of its variances
(tasks/SPEC-stated-zero-covariance-2026-12-31.md).

## Usage

``` r
.stated_zero_covariance(extract)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

## Value

`TRUE` or `FALSE`.
