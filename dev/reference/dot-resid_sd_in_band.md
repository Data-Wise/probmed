# Is a supplied residual SD one that an unweighted refit could have produced?

An lm reports sqrt(rss / (n - p)), an ML fit sqrt(rss / n), and lavaan
with `likelihood = "wishart"` or `mimic = "EQS"` sqrt(rss / (n - 1)), so
accept any variance from rss / n to rss / (n - p) (this covers n - 1
whenever p \>= 1), widened by a relative 1e-3 at each end. lavaan
`estimator = "GLS"` is not covered for a parallel fit: that model fixes
the mediator residual covariance at 0, so it is overidentified, its GLS
mediator residual variances absorb the sample residual correlation and
can fall below rss / n, and the check can stop. Used by the
single-mediator MBCO refit and the parallel reproducibility check.

## Usage

``` r
.resid_sd_in_band(sigma_given, rss, n, p)
```

## Arguments

- sigma_given:

  The extract's residual SD.

- rss, n, p:

  Residual sum of squares, rows and coefficients of the unweighted
  refit.

## Value

`TRUE` when the variance lies in the band, `FALSE` otherwise (also when
`sigma_given` is not a single finite number).
