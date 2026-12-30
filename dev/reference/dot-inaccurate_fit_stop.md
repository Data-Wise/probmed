# Stop when an equation's coefficients are not accurate

With a condition number up to 1e14 and a rounding error up to 0.1,
converged fits were within 0.015 standard errors of the exact solution;
beyond, they can be off by one or more
(tasks/SPEC-dependent-predictors-2026-12-29.md).

## Usage

``` r
.inaccurate_fit_stop(extract, x_ref = 0, x_value = 1, r = NULL)
```

## Arguments

- x_ref, x_value:

  The treatment levels that are compared.

- r:

  Correlation matrix of the residuals of several mediators, or `NULL`.
