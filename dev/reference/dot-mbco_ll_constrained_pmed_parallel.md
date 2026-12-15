# Maximized log-likelihood under the constraint joint P_med = pnorm(qstar).

Returns `NA_real_` when no start reaches a feasible fit; callers treat
that as a failed profile, never as a statistical rejection. The
constraint `delta * S / sqrt(2 sum(b^2 Vm) + 2 Vy) = qstar`,
`S = sum(a*b)`, is solved exactly for one path: the mediator `k` with
the largest fitted `|b|` has
`a_k = (S_target - sum_{j != k} a_j b_j) / b_k`, where
`S_target = qstar * sqrt(2 sum(b^2 Vm) + 2 Vy) / delta`. The optimizer
works over `(a_j for j != k, log Vm_1..k, b_1..k, log Vy)` (3k coords)
with intercepts / direct effect / covariates OLS-profiled. There is no
penalty wall and no special case at `qstar = 0` (`S_target = 0`), so the
profile is smooth through the null, for any treatment contrast. Pinning
the path with the largest `|b|` keeps `b_k` away from zero near the
optimum; a start with `|b_k|` below `1e-9` is infeasible.

## Usage

``` r
.mbco_ll_constrained_pmed_parallel(prep, qstar)
```
