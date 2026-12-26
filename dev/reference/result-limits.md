# Limits, draws and warnings behind the result methods

Limits, draws and warnings behind the result methods

## Usage

``` r
.stored_limits(x)

.interval_draws(x, effect)

.warn_limits(x, effects, withheld = FALSE)
```

## Arguments

- x:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md).

- effect, effects:

  `"p_med"`, `"nie"` or both.

- withheld:

  Also warn about an NIE interval that a bootstrap withheld?
