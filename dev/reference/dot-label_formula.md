# Build a model formula from model-matrix column labels

Fitting the formula evaluates the labels, so a label that is not a
column name or a product of terms read by
[`.label_parts()`](https://data-wise.github.io/probmed/dev/reference/label-parts.md)
stops here. The response is a column name; when the data lack it, only a
plain call such as `log(Y)` is read as one.

## Usage

``` r
.label_formula(labels, response = NULL, data, env = parent.frame())
```
