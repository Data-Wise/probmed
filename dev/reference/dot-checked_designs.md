# Designs of the mediator models of an extract with factors

[`.label_formula()`](https://data-wise.github.io/probmed/dev/reference/dot-label_formula.md)
needs predictors that are columns of the data. A factor, as treatment or
covariate, is not: its coefficients are named after its levels. The
refit check rebuilds such a design and compares every coefficient,
standard error and residual SD with the extract, so a design that passes
it is the fitted one, not a guess.

## Usage

``` r
.checked_designs(extract)
```

## Value

As `designs` in
[`.mediator_correlation()`](https://data-wise.github.io/probmed/dev/reference/dot-mediator_correlation.md),
or `NULL`.
