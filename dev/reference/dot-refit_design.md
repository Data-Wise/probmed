# Design matrices for refitting both equations

SEM extracts carry no `m_(Intercept)` or `y_(Intercept)`, even with a
mean structure, so
[`.design_matrices()`](https://data-wise.github.io/probmed/dev/reference/dot-design_matrices.md)
leaves the column out and a refit would go through the origin (#243). An
`lm`/`glm` extract without an intercept was fitted without one and stays
so.

## Usage

``` r
.refit_design(extract, equations = c("m", "y"))
```
