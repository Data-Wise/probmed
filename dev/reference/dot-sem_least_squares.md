# What least squares gives for an SEM fit with several mediators

Least squares must reproduce the paths and the residual SDs, these with
a known divisor.

## Usage

``` r
.sem_least_squares(extract)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

## Value

`NULL` when it does not. Else a list: `df`, the residual degrees of
freedom of the mediator models and the outcome model; `V_b`, the
covariance matrix of the `b` paths; `ordinary`, whether the standard
errors of the `a` paths follow from the residual SDs as in least
squares.
