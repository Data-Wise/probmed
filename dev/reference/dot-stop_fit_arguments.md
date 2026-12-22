# Stop on model-fitting arguments passed through `...`

`weights`, `offset` and `subset` are arguments of
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html), not of
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
Passed through `...` they would otherwise be ignored without notice
(GitHub \#228). The arguments are matched by name and never evaluated.

## Usage

``` r
.stop_fit_arguments(dot_names)
```

## Arguments

- dot_names:

  [`...names()`](https://rdrr.io/r/base/dots.html) of the caller.
