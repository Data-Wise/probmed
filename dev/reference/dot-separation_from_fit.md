# Prove overlap or complete separation from a logistic fit

Overlap: at the maximum the score is 0, `sum_i w_i s_i q_i = 0` with
`w_i = |y_i - p_i| > 0`. A direction that separates the data has no
margin below 0 and margins that sum to at least 1, so its weighted sum
would be at least `min(w)`. The score that the fit left and the rounding
error of the margins count against that. Separation: the coefficients
themselves are a direction, whether the fit converged or not.

## Usage

``` r
.separation_from_fit(basis, y)
```

## Arguments

- basis:

  The list from
  [`.separation_basis()`](https://data-wise.github.io/probmed/dev/reference/dot-separation_basis.md).

- y:

  0/1 response.

## Value

`"ok"`, `"separated"`, or `NA` when the fit proves neither.
