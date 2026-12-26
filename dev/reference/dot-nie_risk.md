# Risk averaged over a normal mediator residual

`E[g(v + s * Z)]` with Z standard normal, for each `v`. Probit: exact.
Logit: the trapezoid rule on `[-8.5, 8.5]` up to s = 300 (error below
2e-9), and above it the expansion of the logistic variable around a
steep normal one (error at most 1.3e-10).

## Usage

``` r
.nie_risk(v, s, link)

.nie_panels(s)
```

## Arguments

- v:

  Linear predictor at the mean of the mediator, one value per row.

- s:

  Residual SD on the linear predictor's scale, one number \>= 0.

- link:

  `"logit"` or `"probit"`.
