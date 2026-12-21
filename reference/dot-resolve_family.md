# Resolve a `family` argument the way `stats::glm()` does

A function (`binomial`), a string (`"binomial"`) or a family object all
work. Returns `NULL` when the argument cannot be resolved, so that
[`glm()`](https://rdrr.io/r/stats/glm.html) reports it.

## Usage

``` r
.resolve_family(family)
```
