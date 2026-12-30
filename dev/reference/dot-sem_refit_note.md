# Say when the nonparametric bootstrap's refit gives another P_med than the SEM extract (#219, \#243)

The bootstrap refits each equation by unweighted least squares with a
free intercept. Weights, a fixed intercept or path, or a residual
covariance are not carried over. The refit is reported when its paths
alone, at its own residual SDs, or its paths and residual SDs together
move P_med by more than 0.01, the limit used for correlated parallel
mediators. A difference in the SDs counts only when it stays above the
limit with the variances of maximum likelihood, which divides by n.

## Usage

``` r
.sem_refit_note(extract, design, x_ref, x_value)
```
