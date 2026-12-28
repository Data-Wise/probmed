# Plot a probability-sensitivity result

Plots of a
[PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
object, with [`plot()`](https://rdrr.io/r/graphics/plot.default.html)
(base graphics) or
[`ggplot2::autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html).
`"trace"` shows `P_med` against `rho` (Method 1) or against each
cross-world correlation with the other held at 0 (Method 2); `"contour"`
shows the `rho_m` by `rho_y` surface (Method 2, complete rectangular
grid); `"range"` compares the attainable and evaluated ranges, including
class A for Method 2. Open markers denote unattained endpoints. The
trace and range plots mark the stored threshold and the neutral
probability 0.5. The contour plot marks the threshold if the grid
reaches it. The value without confounding or at independence is marked
if it is in the plotted range. Every plot states that the ranges are
sensitivity ranges, not sampling uncertainty. A Method 2 trace draws the
two axis slices (one correlation varied, the other 0) whatever
`scenarios` were supplied, and marks where those curves cross the
threshold.

## Usage

``` r
## S7 method for class <probmed::PmedProbabilitySensitivity>
plot(x, type = c("trace", "contour", "range"), ...)
```

## Arguments

- x:

  A
  [PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  object. The first argument of `autoplot()` is named `object`; the
  others are the same.

- type:

  One of `"trace"` (default), `"contour"`, `"range"`.

- ...:

  Unused.

## Value

[`plot()`](https://rdrr.io/r/graphics/plot.default.html) returns `x`,
invisibly. `autoplot()` returns a ggplot object.

## Words in the plots

`P_med` compares two draws: the mediator and outcome error of the
outcome under one treatment level's mediator, and those under the
other's. "If the two draws are correlated" means a dependence beyond the
covariates. A2 and A5 are assumptions of the P_med paper; the article
"Sensitivity analysis" and
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
explain them.

With medfit 0.28.0 or later, the colors of the contour plot cover the
range of most cells, because the corner where both correlations are 1
has `P_med` 1 or 0. A note under the plot gives the full range.

## Drawing with medfit

With medfit 0.28.0 or later, which is on GitHub but not yet on CRAN,
both functions draw through medfit's plot class. `autoplot()` needs it.
With an older medfit,
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) uses its
earlier drawing: the same numbers and titles, with gray lines instead of
a color scale in the contour plot. To install it:
`remotes::install_github("data-wise/medfit@v0.28.0")`, then restart R.
The Data-Wise r-universe also has a medfit with the plot class.

Medfit's drawing stops with a message when the notes under the plot do
not fit, for example in a figure less than 3 inches high. Use a taller
figure.
