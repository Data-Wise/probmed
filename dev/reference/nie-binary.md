# Natural indirect effect on the response scale for binary models (#191)

`E[Y(x, M(x))] - E[Y(x, M(x*))]`, averaged over the covariate rows that
P_med uses, with the treatment held at x in both terms. Computed exactly
from the coefficients (no random numbers), so for a binary outcome it is
`2 * P_med - 1` of the exact P_med and not of a simulated one. The
arguments are those of
[`.pmed_core_simple()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_core_simple.md):
`lp_m0` and `lp_y0`, when given, already contain the intercepts and
replace them.

## Usage

``` r
.nie_binary(
  a,
  b,
  c_prime,
  x_ref,
  x_value,
  sigma_m,
  family_y,
  family_m,
  i_y = 0,
  i_m = 0,
  lp_m0 = NULL,
  lp_y0 = NULL
)

.nie_link(family)

.nie_inverse(v, link)

.nie_finite(x)
```

## Arguments

- family:

  A family object, or `NULL` for Gaussian.

- x:

  Numeric.

## Value

One number; `NA` when it is not finite (overflow).
