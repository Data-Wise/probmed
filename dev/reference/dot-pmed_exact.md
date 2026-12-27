# Exact P_med of one set of coefficients

The value that
[`.pmed_core_simple()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_core_simple.md)
estimates by simulation (#190), and the natural indirect effect (NIE)
where it comes from the same calculation. Spec:
`tasks/SPEC-190-exact-pmed-2026-12-26.md`.

## Usage

``` r
.pmed_exact(
  a,
  b,
  c_prime,
  x_ref,
  x_value,
  sigma_y = 1,
  sigma_m = 1,
  family_y = NULL,
  family_m = NULL,
  i_y = 0,
  i_m = 0,
  lp_m0 = NULL,
  lp_y0 = NULL
)

.pmed_gaussian(a, theta, sigma_m, sigma_y, delta)

.pmed_in_range(p)
```

## Arguments

- a, b, c_prime:

  Path coefficients; `b` is the mediator slope at the held treatment
  level.

- x_ref, x_value:

  Treatment levels.

- sigma_y:

  Residual SD of a Gaussian outcome.

- sigma_m:

  Residual SD of a Gaussian mediator.

- family_y, family_m:

  Families; `NULL` is Gaussian.

- i_y, i_m:

  Intercepts, used where there are no rows.

- lp_m0, lp_y0:

  Each row's linear predictors without the treatment and mediator terms,
  or `NULL`.

- theta:

  Mediator slope of the outcome at the held treatment level.

- delta:

  Treatment contrast.

- p:

  A computed probability. The numerical integration can leave `[0, 1]`
  by a rounding error.

## Value

`c(pmed = , nie = )`, `NA` where a value is not finite. For Gaussian
models `nie` is `NA`:
[`.attach_nie()`](https://data-wise.github.io/probmed/dev/reference/dot-attach_nie.md)
scales it from the indirect effect.

## Details

- Gaussian models: `.pmed_gaussian()`.

- Binary mediator, Gaussian outcome: the difference of the two outcomes
  is `N(b * k, 2 * sigma_y^2)` for a mediator difference `k` of -1, 0 or
  1, so P_med is
  `1/2 + (pnorm(b / (sqrt(2) * sigma_y)) - 1/2) * mean(q1 - q0)`, with
  `q1` and `q0` each row's P(M = 1).

- Binary outcome: `(1 + NIE) / 2`.
