# Say when the nonparametric bootstrap's refit has other paths than the SEM extract (#219, \#243)

The bootstrap refits each equation by unweighted least squares with a
free intercept. Weights, a fixed intercept or path, or a residual
covariance are not carried over. The paths are reported when changing
them alone, at the refit's residual SDs, moves P_med by more than 0.01,
the limit used for correlated parallel mediators.

## Usage

``` r
.sem_refit_note(extract, design, x_ref, x_value)
```
