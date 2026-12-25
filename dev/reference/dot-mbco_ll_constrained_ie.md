# Maximized log-likelihood under the constraint `a*b` = ie0

The exact null is the union of a = 0 and b = 0. For nonzero targets,
pins b = ie0 / a and profiles linear nuisance terms by OLS. The interval
comes from
[`.mbco_ie_limits()`](https://data-wise.github.io/probmed/dev/reference/dot-ie_result.md);
this search is kept as a numerical comparison for the tests.

## Usage

``` r
.mbco_ll_constrained_ie(prep, ie0)
```
