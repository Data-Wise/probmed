# Coefficients of the two fitted equations, one per design column

SEM extracts name a covariate's coefficient `M~C`, not `m_C`, so it is
not found: stop, because every draw would fail (#242). They carry no
`m_(Intercept)` either. The intercept that
[`.refit_design()`](https://data-wise.github.io/probmed/dev/reference/dot-refit_design.md)
adds gets the coefficient 0: both equations are Gaussian there, and a
constant shift changes neither the refitted slopes and residual SDs nor
P_med (#243).

## Usage

``` r
.model_boot_coefs(extract, design)
```
