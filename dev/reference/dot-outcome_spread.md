# Standard deviation of the outcome given treatment, the scale on which P_med compares `a * b`

Standard deviation of the outcome given treatment, the scale on which
P_med compares `a * b`

## Usage

``` r
.outcome_spread(views, r = NULL)
```

## Arguments

- views:

  The extract, or one view per mediator.

- r:

  Correlation matrix of the mediator residuals: with paths that cancel,
  the spread is smaller than without.

## Value

`NA` where it is not worked out: binary models, `X:M`, or a missing
coefficient.
