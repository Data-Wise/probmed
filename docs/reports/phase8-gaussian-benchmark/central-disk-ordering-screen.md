# Central-disk augmentation: deterministic pilot

**Disposition:** reject this candidate under the frozen inversion-validity
gate. Whenever `||X||<=R`, it rejects every target, so the inverted set is
empty. This occurs with exact probability 2.75% at the origin. The compact
size certificate is inconclusive; no uniform coverage claim follows.

## Candidate

In `X ~ N_2(mu,I)`, keep the profile-LR test of
`H_theta={(a,b):ab=theta}` at cutoff `c=sqrt(chi^2_{1,.95})`. Also reject
whenever `||X||<=R`, with

$$R=\sqrt{-2\log(1-0.0275)}=0.2361575893.$$

At `theta=0, mu=(0,0)`, the disk lies inside the LR acceptance set because
`R<c`. Its rejection probability is `0.0275`; the LR rejection probability
is `0.0025`, and the events are disjoint. Thus origin coverage is exactly
`0.97`, at the frozen ceiling.

The inversion is empty whenever `||X||<=R`, because the augmented rule then
rejects every target. Its empty-set probability at the origin is therefore
2.75%. The frozen scoring contract says an empty inversion fails the
nonempty-interval requirement and counts as a coverage miss; it cannot be
counted as zero width. This alone disqualifies the candidate, so no
probability-scale width was computed.

## Axis check

For the null axis `mu=(u,0)`, the baseline LR rejection probability is

$$[\Phi(-c-u)+1-\Phi(c-u)]\,2\{1-\Phi(c)\}.$$

The added disk probability is the noncentral-chi-square probability
`Pr(chi-square_2(u^2)<=R^2)`. Their sum is the candidate's exact axis size.
It equals 0.03 at `u=0` and tends to 0.05 as `u` grows. A deterministic
evaluation over `u=0,0.005,...,15` found no axis exceedance; this finite grid
does not certify the continuum. A wider deterministic quadrature checked 117
selected nonzero product means over targets from `1e-4` to `100`; it found no
counterexample. The minimum reported coverage was `0.950000000018` at
`(theta,u,v)=(100,200,0.5)`. The integration truncates Gaussian tails at
nine standard deviations, so this is not an outward-rounded bound.

An exact-bin compact-region certificate attempt enlarged the rejection disk
to radius `0.24` and marked every intersecting observation bin as rejected.
This is an outward enlargement: `exp(-0.0288) <= 1-0.0288+0.0288^2/2
=0.97161472 < 0.9725`, which implies `R<0.24`.
Its worst upper bound over the 92 certified mean boxes was `0.055469479313`
at lower corner `(0.1,0.1)`. The bound is valid but too loose to establish
5% size. No global proof or counterexample has been obtained.

Reproduce from this directory with:

```sh
Rscript --vanilla check_central_disk_screen.R
python3.13 certify_central_disk.py
```

## Remaining obligations

- This candidate is closed under the frozen nonempty-inversion rule; do not
  transfer it to the fitted model or score it on saved rows.
- Continue P8-R3 with a different rejection modification whose inversion
  remains nonempty for every observation, then establish uniform size before
  checking width or fitted-model transfer.

No simulations or model fits ran. Phase 8 remains NO-GO; I7, package release,
and pmed submission remain on hold.
