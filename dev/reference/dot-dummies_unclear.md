# Could the dummy columns of a model stand for something else than the default dummies?

An extract keeps only the column names. `G1` may be a dummy of `G` or a
data column `G1` with other values, and part of a factor's dummies, or
another set than R's default, shows that the model used other contrasts.
A complete set gives the same residuals under any contrasts.

## Usage

``` r
.dummies_unclear(labels, data, intercept)
```
