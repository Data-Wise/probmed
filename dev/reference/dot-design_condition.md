# Condition number of a design, each column scaled to length 1

The columns are not centered: an intercept beside a predictor with a
mean far from 0 is what makes some fits wrong, and centering would hide
it.

## Usage

``` r
.design_condition(X)
```
