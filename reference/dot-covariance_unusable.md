# Has the covariance matrix lost the digits that the parametric bootstrap needs?

A binary model needs the linear predictors, and a model with `X:M` needs
the mediator's slope at a treatment level, `b + d * h`. With nearly
dependent predictors or a mean far from 0 the matrix has lost both.
Other Gaussian models need only the paths, which stay right. The limit
is on the smallest eigenvalue, relative to the largest, of the
correlation matrix of each equation's coefficients; around it, the draws
from the matrix and the draws from the design are both right
(tasks/SPEC-dependent-predictors-2026-12-29.md).

## Usage

``` r
.covariance_unusable(extract)
```
