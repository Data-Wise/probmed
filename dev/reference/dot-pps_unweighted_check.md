# Does the extract reproduce an unweighted OLS fit of its stored data?

medfit's `lm` extractor does not record case weights, so they are
detected by refitting both equations without weights on `extract@data`
and comparing `a`, `b` and both residual SDs. With `strict = TRUE` (the
interaction path) every coefficient, the covariance block of each
equation and a zero cross-equation block must match too. This is a
consistency check of the numbers
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
uses, not a record of how the model was fitted. Returns `TRUE`
(reproduced), `FALSE` (does not, or the refit itself picked up weights
or an offset from a column named `(weights)` or `(offset)`) or `NA`
(cannot be checked: no stored data, variables that are not columns of
it, or predictor names that are not formula terms).

## Usage

``` r
.pps_unweighted_check(extract, strict = FALSE)
```

## Arguments

- extract:

  A
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html).

- strict:

  Compare every coefficient and the covariance matrix as well.
