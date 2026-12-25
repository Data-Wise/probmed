# Check the independence of the mediator residuals that the parallel kernel assumes.

The closed form uses only the marginal mediator SDs, so correlated
mediator residuals make it describe a different joint distribution. When
`extract@data` can be refit, the residual correlation is measured, the
full-covariance plugin probability is computed, and a warning is raised
if the two differ by more than 0.01. The result is recorded in
`@diagnostics$parallel`. Without data, or when the mediator models
cannot be rebuilt from the data (a factor covariate,
[`poly()`](https://rdrr.io/r/stats/poly.html)), the check cannot run:
the diagnostics then say `residual_correlation_checked = FALSE` with the
reason, and a warning says so (GitHub \#247). The same holds when the
rebuilt mediator models do not reproduce the extract's a paths (GitHub
\#210). The extract does not say enough to rebuild factors safely: `G1`
can be a dummy, another contrast or a column, and an a path can be the
mean of a group. Do not guess here.

## Usage

``` r
.pmed_parallel_residual_check(res, extract, x_ref, x_value)
```
