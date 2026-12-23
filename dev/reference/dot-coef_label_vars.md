# Variables used by the model term behind a coefficient label

The label is read by
[`.label_parts()`](https://data-wise.github.io/probmed/dev/reference/label-parts.md),
so a name inside a factor level does not count. A component that cannot
be read from the data is judged by its text.

## Usage

``` r
.coef_label_vars(label, data = NULL)

.label_factor(label, data)

.label_component_vars(part)
```
