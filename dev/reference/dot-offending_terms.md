# Model terms that involve a variable other than as its own main effect

Returns the term labels (e.g. `"X:M"`, `"I(M^2)"`, `"log(X)"`) that
mention any of `vars` without being exactly one of them. For the terms
of a formula, which are R code;
[`.offending_columns()`](https://data-wise.github.io/probmed/dev/reference/dot-offending_columns.md)
reads the coefficient names of an extract.

## Usage

``` r
.offending_terms(labels, vars)
```
