# A uniformly valid disk test has an unbounded inversion

**Result:** a small target-indexed disk gives a simple finite-sample uniform
size bound and acceptable ideal-origin coverage, but its inverted confidence
set has hull `[0,1]` for every finite observation. It cannot meet the width
goal.

## Test family

In the canonical experiment, `X ~ N_2(mu,I)` and the target is
`theta=mu_1*mu_2`. For each `theta`, select the minimum-norm point on its
product contour,

$$m_\theta=(\sqrt{|\theta|},\;\operatorname{sgn}(\theta)\sqrt{|\theta|}),
\qquad m_0=(0,0).$$

Test `H_theta` by rejecting when the observation falls in the disk
`D_theta={x: ||x-m_theta|| <= r}`, with

$$r=\sqrt{2\log(1.05)}.$$

## Uniform size bound

For any mean `mu`, put `d=||mu-m_theta||`. On `D_theta`, the density ratio is

$$\frac{f_\mu(x)}{f_{m_\theta}(x)}
=\exp\{(\mu-m_\theta)^T(x-m_\theta)-d^2/2\}
\le \exp(dr-d^2/2)\le \exp(r^2/2).$$

Under mean `m_theta`, the disk probability is
`1-exp(-r^2/2)=1-1/1.05=1/21`. Therefore, for every `mu` (and hence uniformly
over every null contour),

$$\Pr_\mu(X\in D_\theta)
\le e^{r^2/2}(1-e^{-r^2/2})=1.05-1=0.05.$$

At `theta=0, mu=(0,0)=m_0`, the rejection probability is exactly the disk
mass `1/21`; origin coverage is `20/21`, about 95.24%. This is within the
ideal 94%–97% coverage range.

## Inversion obstruction

The nonrejection set is

$$C(x)=\{\theta: ||x-m_\theta||>r\}.$$

Since `||m_theta||=sqrt(2|theta|)`, the reverse triangle inequality gives
`||x-m_theta|| >= sqrt(2|theta|)-||x|| -> infinity` as `theta -> +/-infinity`.
Thus `C(x)` contains both sufficiently large positive and negative targets
for every finite `x`. Its hull is the whole real line. Under the monotone
target map `theta = k*Phi^{-1}(P_med)` with nonzero `k`, the probability-scale
hull is `[0,1]`, width 1. This is not a useful interval and cannot meet the
paired-width objective.

This is a proof about the specified disk family, not a general impossibility
result for non-LR tests. A hybrid that uses profile-LR rejection in the tails
could bound the inversion, but would need a new uniform-size proof and a
probability-scale width analysis. The frozen archive also lacks signed path
summaries for empirical scoring of such an ordering.

No simulations, fits, or numerical integrations were run. Phase 8 remains
NO-GO; I7, package release, and pmed submission remain on hold.
