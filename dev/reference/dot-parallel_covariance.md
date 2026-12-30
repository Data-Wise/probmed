# Residual covariance of the mediators, and what the default method draws from

Several mediators are one vector within a world, so P_med needs the
covariance of their residuals, and the `a` paths of two mediators are
correlated: `cor(a_i, a_j) = r_ij * w_i'w_j / (|w_i| |w_j|)`, where
`a_j = w_j'M_j` is least squares. Derivation and evidence:
tasks/SPEC-correlated-mediators-2026-12-30.md.

## Usage

``` r
.parallel_covariance(extract, a_paths = TRUE)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- a_paths:

  `FALSE` skips the comparison with the extract's `a` paths; for tests.

## Value

A list. `ok` is `FALSE` when the covariance is not available, with the
`reason`. `r`, `shared`, `nu` and `bases` as in
[`.mediator_correlation()`](https://data-wise.github.io/probmed/dev/reference/dot-mediator_correlation.md),
`cos_w` the cosines between the `w`, `df_y` the residual degrees of
freedom of the outcome model, `V` the covariance matrix of the `a` and
`b` paths to draw from (`NULL` when the extract has none), and
`draw_matrix` where it comes from. `NULL` with one mediator.

## Details

The covariance matrix of an [`lm()`](https://rdrr.io/r/stats/lm.html)
extract gets those correlations. An SEM extract needs more care: its
standard errors of the `b` paths are wrong when the model leaves
`M1 ~~ M2` out or fixes it at another value, and a fixed value cannot be
told from an estimated one. So when least squares reproduces the fit and
its standard errors are ordinary, the matrix of least squares replaces
it. Robust, clustered and bootstrap standard errors are kept.
