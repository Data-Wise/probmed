# Endpoint bounds close the Phase 8 single-band screen

All 7,933 minimal bands left unresolved by the
[26-cell check](radial-band-width.md#check-across-26-cells) exceed the
1% paired mean-width budget in at least one cell at $N=100$. Across
those bands, the smallest lower bound on the worst-cell width ratio
is 1.07582927. Together with the earlier exclusions, this rules out
the constant-cutoff single radial band with fixed 0.27 clipping on
the saved lattice. Results use the declared $10^{-7}$ absolute error
allowance per archived probability endpoint.

## Construct the bounds

For fixed variance ratios $r_m,r_y$, let
$H=c_0-N\{f(r_m)+f(r_y)\}$ with $f(r)=\log r+1/r-1$ and
$c_0=\chi^2_{1,.95}$. The slope displacement cost at the baseline
cutoff is at most $H$. The positive maximum of the canonical probit
target $t$ is also the maximum of $|t|$. Reflecting negative slopes
toward the nonnegative fitted magnitudes preserves $|t|$ and can
only decrease the loss. To maximize positive $t$, the slopes can be
at least their fitted values and can use all the remaining loss
budget. Write them as

$$
u=x+\sqrt{r_mH}\sqrt{1-s^2},\qquad
v=y+\sqrt{r_yH}\,s,\qquad 0\le s\le1.
$$

The checker encloses the positive maximum over
$[0.75,1.375]^2\times[0,1]$. The variance bounds follow from
$Nf(r)\le c_0$ and the monotonicity of $f$ on each side of 1.
On any box, use the minimum penalties to bound $H$ from above, bound
$u,v$ from above, and evaluate $t$ at those slope bounds and the lower
variance ratios. For positive slopes the target increases in each
slope and decreases in each variance ratio. Box subdivision terminates
only once every box is infeasible or its outward-rounded target bound
is at most 1.01 times the verified baseline witness. This 1.01 factor
sets the precision of the baseline enclosure. The paired-width budget
is applied separately after conversion to the probability scale.

The largest absolute archived baseline probit, with its allowance,
and the baseline maximum bracket bound the positive probability-scale
conversion factor. Two feasible points at cutoff 4.5497 bound the
widened endpoints from the inside. That cutoff is below the smallest
remaining breakpoint, 4.54971536744. By nesting, both points remain
feasible at every cutoff still in scope. A deterministic grid proposes
the points. MPFR reads the saved endpoint and branch LR decimals
directly. Directed rounding checks the witnesses' losses and target
values, certifies the baseline box bounds, and encloses the normal
CDF values used in each width. No solver status is used as evidence
of feasibility or of a global endpoint.

## Verify the budget

The replay bounds all 1,300 saved endpoint pairs in the same 26
nonorigin cells. On paired rows inside a band, use the larger lower
width bound from the feasible widened points and the archived baseline.
On paired rows outside the band, use the archived baseline lower bound.
Divide each cell's sum by the upper bound on its baseline width sum.
All 7,933 remaining minimal bands at 176 breakpoints give a lower
ratio greater than 1.01 in at least one cell. This is sufficient to
exclude every larger band that contains one of these minimal bands.
Right-endpoint enumeration with direct row masks also excludes all 176
breakpoints, even when it starts with all bands at those breakpoints.
Its smallest lower bound on the worst-cell ratio is 1.02435552.

From the repository root, compile with a C++17 compiler and the MPFR and
GMP development headers. The replay was verified with R 4.6.2 and MPFR
4.2.2.

```sh
build_dir=$(mktemp -d)
c++ -std=c++17 -O2 docs/reports/phase8-gaussian-benchmark/bound_radial_endpoints.cpp \
  $(pkg-config --cflags --libs mpfr gmp) -o "$build_dir/bound_radial_endpoints"
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_remaining_radial_bands.R \
  "$build_dir/bound_radial_endpoints"
```

Several bands and cutoffs that vary within a band remain open. The
replay used saved data only. Phase 8 remains NO-GO. I7, the package
release, and pmed submission remain on hold.
