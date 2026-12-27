# The `evaluator` argument of [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)

The `evaluator` argument of
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)

## Usage

``` r
.check_evaluator(evaluator, supplied, n_sim_supplied = FALSE, simulates = TRUE)
```

## Arguments

- evaluator:

  The argument as supplied.

- supplied:

  Was it supplied?

- n_sim_supplied:

  Was `n_sim` supplied?

- simulates:

  Can this method simulate P_med? `FALSE` for `"mbco"` and for several
  mediators.

## Value

`"exact"` or `"simulate"`. Gives one message when `n_sim` was supplied
and no longer matters.
