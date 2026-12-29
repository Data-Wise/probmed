# Stop when a binary model did not converge

Its coefficients can be wrong. `converged` is what the fit itself
recorded, so a user's own `maxit` counts. Separation is the more common
cause and has its own message, so it is checked first.

## Usage

``` r
.not_converged_stop(extract)
```
