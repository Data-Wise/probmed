# One-sided signed-LR cutoff counterexample

**Disposition:** the fixed one-sided normal cutoff fails the ideal Gaussian
uniform-size requirement. This rejects this cutoff, not one-sided tests or
non-LR orderings in general.

## Candidate and claim tested

In the experiment `X ~ N_2(mu, I_2)`, test `H_theta = {mu: mu_1 mu_2 =
theta}` using the signed profile-LR root

`R_theta(X) = sign(X_1 X_2 - theta) * dist(X, H_theta)`.

For `theta > 0`, reject only in the direction toward zero when
`X_1 X_2 < theta` and `dist(X,H_theta) > z_.95`, where
`z_.95 = Phi^{-1}(.95) = 1.6448536269...`; reflect the rule for `theta < 0`.
Retain the existing two-sided profile-LR rule at `theta=0`. The one-sided
normal cutoff is motivated by the strong-path limit, where the signed root
approaches a standard normal variable.

## Counterexample

Take `theta=5` and the null mean `mu=(sqrt(5),sqrt(5))`. The deterministic
calculation certifies a rejection-probability lower bound of
`0.055832114696`, so this test's coverage at this null point is at most
`0.944167885304`, below 95%.

The certificate enumerates 1/40-by-1/40 rational squares in
`[-1.5,3.5] x [-0.5,4]`. For each retained square:

1. The maximum of `xy` over its four corners is below 5, so the whole square
   is on the signed-root rejection side.
2. At its center `(x,y)`, the polynomial

   `s^4 - 2*x*s^3 + (x^2+y^2-r^2)*s^2 - 10*y*s + 25`, with `r=1.663`,

   has no real roots, certified by an exact rational Sturm sequence. Since
   its value at zero is positive, the center is more than `r` from every
   point `(s,5/s)` on `H_5`.
3. Distance to a set is 1-Lipschitz. The farthest point in a grid square is
   less than `sqrt(2)/80 < 0.01768` from its center, so every point in a
   certified square is more than `1.663 - 0.01768 = 1.64532` from `H_5`,
   which exceeds `z_.95`.
4. The Gaussian density is bounded below on each square using a rational
   enclosure of `sqrt(5)` and the upper bound `pi < 3.141593`. Summing area
   times these density lower bounds over 16,852 certified squares gives
   `0.055832114696` after downward rounding.

Reproduce with:

```sh
python3 docs/reports/phase8-gaussian-benchmark/one-sided-signed-lr-counterexample.py
```

No simulations, fitted models, or saved-data rows were used. This pointwise
counterexample does not establish a general lower bound on one-sided cutoffs.
Targetwise least-favorable calibration could use a larger cutoff at `theta=5`;
whether that calibrated family has useful origin and strong-path widths is
unresolved. The frozen archive also lacks the signed paths needed to score a
new ordering directly. Phase 8 remains NO-GO; retain the existing interval.

## Targetwise least-favorable calibration

For `theta != 0`, define the inward one-sided root magnitude

`W_theta(X) = 1{theta * (theta - X_1 X_2) > 0} * sqrt(T_theta(X))`

and the exact targetwise cutoff

`c(theta) = sup_{mu in H_theta} q_.95(W_theta under X ~ N_2(mu,I_2))`.

This is a valid composite-null calibration by definition: every null mean has
upper-tail probability at most 0.05 at `c(theta)`. It is finite, with the
sharper bound `c(theta) <= sqrt(chi^2_{1,.95}) = 1.959964`. Indeed,
`W_theta(X)>c` implies `T_theta(X)>c^2`; at this cutoff the latter event has
probability at most 0.05 for every null mean by the uniform profile-LR result
in `target-mapping.md`. The more general bound
`sqrt(T_theta(X)) <= ||X-mu||` also gives the weaker upper bound
`sqrt(chi^2_{2,.95}) = 2.447747`. Conversely, along a strong-path sequence the
signed root converges to a standard normal variable, so
`c(theta) >= Phi^-1(.95) = 1.644854` for every fixed nonzero theta.

At the observation `X=(0,0)`, the distance to `H_theta` is exactly
`sqrt(2*abs(theta))`. Therefore the calibrated inversion at the origin must
include `abs(theta) <= (Phi^-1(.95))^2/2 = 1.35277` and must exclude
`abs(theta) > chi^2_{1,.95}/2 = 1.92073`. Its theta-scale hull width is
bounded between 2.70555 and 3.84146, the baseline origin width. This proves
the ideal-origin hull is no wider than the profile-LR hull, but it does not
prove strict improvement or pass the Phase 8 width gate. The gate is on mean
probability-scale widths over saved observations, not this single origin
observation.

**Next check:** rigorously enclose the 95th-percentile supremum over the
complete nuisance contour for targets near the origin-width boundary, then
invert and evaluate probability-scale widths. The saved archive still lacks
the signed path information needed for direct candidate replay. No simulations
were run; Phase 8 remains NO-GO.
