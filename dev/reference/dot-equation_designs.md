# The design of every equation of an extract, without columns that have no coefficient

The design of every equation of an extract, without columns that have no
coefficient

## Usage

``` r
.equation_designs(extract, contrast = 1, r = NULL)
```

## Arguments

- contrast:

  Distance between the two treatment levels.

- r:

  Correlation matrix of the residuals of several mediators, or `NULL`.

## Value

A list named by equation, as a message calls it, of lists with the
design `X`, its coefficients `beta`, the residual standard deviation
`sigma` (1 for a binary equation), and what
[`.rounding_harmless()`](https://data-wise.github.io/probmed/dev/reference/dot-rounding_harmless.md)
needs; empty when the designs cannot be rebuilt.
