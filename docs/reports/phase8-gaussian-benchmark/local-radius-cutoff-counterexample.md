# A nonempty local-radius adjustment still fails size

**Disposition:** reject this candidate. Its inversion is always a nonempty
interval and its ideal origin coverage is 96.886%, but a rational rectangle
inside the rejection region has probability greater than 5.25% at one null
mean. Thus it fails uniform 95% coverage.

## Candidate

In `X ~ N_2(mu,I)`, let `H_theta={(a,b):ab=theta}` and
`T_theta(X)=dist(X,H_theta)^2`. Keep the profile-LR cutoff
`c=sqrt(chi^2_{1,.95})` outside the observation disk of radius `R=0.52`.
Inside that disk, use the smaller cutoff `r=0.20`:

$$\text{reject }\theta\quad\text{if}\quad
T_\theta(X)>c^2\quad\text{or}\quad
(\|X\|\le0.52\text{ and }T_\theta(X)>0.20^2).$$

For every observation, `theta=X_1 X_2` has `T_theta(X)=0`, so it remains
accepted. The inversion is nonempty. It is an interval: inside the local disk
it is the continuous product image of the radius-0.20 disk centered at `X`;
outside, it is the corresponding image of the radius-`c` disk.

At the origin, the added rejection event is
`||X||<=0.52` and `min(|X_1|,|X_2|)>0.20`. Deterministic integration gives
probability `0.028644365115`; because `0.52<c`, it is disjoint from the
baseline origin rejection probability `0.0025`. Ideal origin coverage is
therefore `0.968855634885`, within the 97% ceiling.

## Uniform-size counterexample

Take the null mean `mu=(0.56,0.56)`, so `theta=0.3136`. For every observation
`x` in the square `Q=[-0.35,0.35]^2`,

$$\|x\|\le\sqrt2(0.35)<0.49525<0.52,\qquad
|x_1x_2-\theta|\ge0.3136-0.35^2=0.1911.$$

For any displacement `h` with `||h||<=0.20`,

$$|(x_1+h_1)(x_2+h_2)-x_1x_2|
\le\|x\|\|h\|+\tfrac12\|h\|^2
<0.49525(0.20)+0.02=0.11905.$$

Hence `|(x_1+h_1)(x_2+h_2)-theta|>0.07205`; no point within distance
0.20 of `x` lies on `H_theta`. Thus `T_theta(x)>0.20^2` throughout `Q`,
and the candidate rejects on all of `Q`.

Under this mean, one coordinate falls in `[-0.35,0.35]` with probability
`q=Phi(0.91)-Phi(0.21)`. Using `(2*pi)^(-1/2)>0.398` and
`exp(-t^2/2)>=1-t^2/2` on `[0.21,0.91]` gives the rational lower bound

$$q>0.398\left[(0.91-0.21)-\frac{0.91^3-0.21^3}{6}\right]
=0.2292274366\ldots,$$

so `Pr_mu(X in Q)=q^2>0.0525452177`. This subset alone makes the test size
exceed 5%. Deterministic quadrature also reports coverage `0.899851779` at
this null mean; the rectangle bound, rather than quadrature, establishes the
failure.

Reproduce the rational geometric and probability lower bounds with
`python3.13 local_radius_cutoff_counterexample.py`; reproduce the origin and
pointwise integrations with `Rscript --vanilla check_local_radius_cutoff.R`.
No simulations or model fits ran.

This refutes this local-radius rule only. Phase 8 remains NO-GO; I7, package
release, and pmed submission remain on hold.
