# The disk/LR hybrid cannot reduce interval width

**Result:** replacing profile-LR tests by the target-indexed disk tests on a
bounded target range preserves uniform ideal-model coverage, but cannot
shorten the interval hull. Its width is at least the profile-LR width for
every observation, so it fails the origin width requirement of at most
0.995 times baseline.

## Hybrid construction

In the canonical experiment `X ~ N_2(mu,I)`, write
`H_theta={(u,v): uv=theta}`. For each target, let `m_theta` be the selected
minimum-norm point on `H_theta` from the [disk-test note](disk-test-obstruction.md).
The disk rejection set is

$$D_\theta=\{x:||x-m_\theta||\le r\},\qquad
r=\sqrt{2\log(1.05)}.$$

The profile-LR rejection set is

$$R_\theta^{LR}=\{x:\operatorname{dist}(x,H_\theta)>c\},
\qquad c=\sqrt{\chi^2_{1,.95}}.$$

Use the disk test for `theta` in any prespecified bounded local range `L`,
and the profile-LR test for `theta` outside `L`. Each targetwise test has
size at most 0.05 in the ideal Gaussian model, so this targetwise hybrid also
has uniform size at most 0.05. No joint or simultaneous test selection is
being made: the rule for each hypothesized target is fixed in advance.

## Why the hull cannot get shorter

Because `m_theta` belongs to `H_theta`,

$$\operatorname{dist}(x,H_\theta)
\le ||x-m_\theta||\le r<c\quad\text{for every }x\in D_\theta.$$

Thus `D_theta` lies wholly inside the profile-LR acceptance region. For a
fixed observation `x`, let `S_LR(x)` be the profile-LR accepted target set,
with endpoints `theta_L` and `theta_U`. If either endpoint lies outside `L`,
the hybrid leaves that target's LR decision unchanged. If it lies inside
`L`, it is on the LR acceptance boundary, where distance to `H_theta` is
`c`; it therefore cannot be in `D_theta` because `r<c`, and the disk test
also accepts it. Both LR endpoints remain accepted by the hybrid.

The hybrid's accepted-target hull therefore contains the LR endpoints, and
its hull width is at least the LR hull width for every observation. The
canonical target map from `theta` to `P_med` is monotone (possibly reversed
when the treatment contrast is negative), so the same endpoint containment
holds on the probability scale. The frozen origin requirement is a width
ratio at most 0.995; a pointwise ratio at least 1 cannot pass it. Some
observations may also gain extra accepted targets inside `L`, widening the
hybrid hull further.

This rules out the specified replacement of LR by these smaller disk tests
as a width-improving Phase 8 candidate in the ideal experiment. It does not
rule out hybrids with different local rejection regions, randomized rules, or
other orderings. The fitted-model transfer remains open and cannot rescue the
ideal width failure as stated.

No simulations, fits, or numerical integrations were run. Phase 8 remains
NO-GO; I7, package release, and pmed submission remain on hold.
