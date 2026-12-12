# Does the extract reproduce an unweighted OLS fit of its stored data?

medfit's `lm` extractor does not record case weights, so they are
detected by refitting both equations without weights on `extract@data`
and comparing `a`, `b` and both residual SDs. Returns `TRUE`
(reproduced), `FALSE` (does not) or `NA` (cannot be checked: no stored
data, variables that are not columns of it, or predictor names that are
not formula terms).

## Usage

``` r
.pps_unweighted_check(extract)
```
