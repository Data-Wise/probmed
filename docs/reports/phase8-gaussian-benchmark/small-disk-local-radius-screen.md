# Smaller-disk local-radius adjustment: preliminary screen

**Disposition:** keep as an unproved candidate for deterministic certification.
The inversion is a nonempty connected interval for every observation. Its
ideal origin coverage is tuned to 97%; selected axis and contour integrations
found no undercoverage, but one contour integration failed numerically and
finite grids do not prove uniform size.

## Rule

In `X ~ N_2(mu,I)`, let `T_theta(X)=dist(X,H_theta)^2`, where
`H_theta={(a,b):ab=theta}`. Use the profile-LR cutoff
`c=sqrt(chi^2_{1,.95})` outside `||X||<=R`, with `R=0.30`. Inside that disk,
use cutoff `r=0.047957589892`, chosen so the origin rejection probability is
3% including the baseline LR rejection; the resulting ideal origin coverage
is 97%.

The accepted target set is the product image of a disk centered at `X` of
radius `r` inside the local region and radius `c` outside it. It is a compact
interval and contains `X_1 X_2`, so it is never empty.

## Deterministic screen

Axis coverage was evaluated over `u=0,0.02,...,12`; the minimum was
approximately 95% on the strong-path tail. A contour grid covered 13 positive
targets from `1e-4` to `100` and nine path imbalance factors. Of 117 requested
integrations, 116 completed; none reported coverage below 95%. One integral
at `theta=1`, `u=3`, `v=1/3` stopped with a roundoff error. At
`theta=0.25`, `mu=(0.5,0.5)`, deterministic quadrature gave 96.04% coverage.
These pointwise integrations are diagnostics, not outward-rounded bounds.

Reproduce with `Rscript --vanilla check_small_disk_local_radius.R` from this
directory. The script records the failed integration rather than treating it
as a pass.

## Remaining work

- Obtain a uniform ideal-model size certificate over all signs, axes, weak
  paths, and strong paths; the grid is insufficient.
- If coverage is certified, check origin and nonorigin probability-scale
  width budgets and determine whether the saved archive contains the signed
  inputs needed for replay.
- Do not transfer to the fitted model unless those checks pass.

No simulations or model fits ran. Phase 8 remains NO-GO; I7, package release,
and pmed submission remain on hold.
