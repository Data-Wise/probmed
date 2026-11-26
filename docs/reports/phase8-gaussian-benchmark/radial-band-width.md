# Width bound for a single Phase 8 widening band

A constant cutoff on one radial band cannot meet both saved gates at
$N=100$ with a cutoff of 4.4963 or less. The cutoff needed to reach the
coverage count is at least 4.2216551163. At that minimum, even the least
costly band increases mean width by at least 1.0202% in the limiting
cell, above the 1% budget. The width bound is conditional on the declared
$10^{-7}$ absolute error allowance per archived endpoint.

## Rule family

Keep the 0.27 clipping rule and use the original χ²₁ cutoff outside
one connected interval of fitted radii $r=\sqrt{x^2+y^2}$. On inactive
rows inside the band, apply one constant cutoff $c$ greater than the
original cutoff. The bound allows the band to start and end anywhere.
The test uses $N=100$, so an additional band at $N=1{,}000$ cannot
remove the obstruction. It also allows every ambiguous active inclusion
to count toward coverage.

## Why the search covers every band

At $N=100$, nine cells need extra inclusions even under the optimistic
active counts. Only inactive baseline misses with truth LR at most $c$
can supply them. At the minimum cutoff, the limiting cell
($h_a=h_b=4$, `cov=TRUE`) must recover all 18 eligible misses. Their
radii run from 1.9306 to 6.1871. Any band spanning those radii widens at
least 46 of the limiting cell's 50 saved endpoint pairs.

For any greater cutoff, fix the eligible rows and sort their squared
radii within each of the nine cells. A band that supplies enough
recoveries can be shrunk to begin at its first eligible radius and end
at the largest of the nine radii required to meet the respective deficits.
Enumerate those minimal closed bands. Their width lower bounds are no
larger than the bounds for the original bands, because shrinking a band
removes some nonnegative width increases.

Eligibility changes only at saved truth LR values. Between successive
values it stays fixed and the width lower bound for each band is
nondecreasing in the cutoff. Checking the left breakpoint therefore
bounds all cutoffs up to the next one, including the tail above the last
breakpoint. For width, apply the
[outward endpoint shift](blanket-widening-width.md#derivation) on the
covered pairs in the limiting cell and use their baseline widths on
all other pairs.

## Saved result

The replay checked 310,486 minimal bands at 782 cutoff breakpoints
where the nine cells had enough eligible misses. The bound rules out
189 of those breakpoints and their following intervals. Its first
unresolved breakpoint is 4.4963788516, where the smallest lower width
ratio is 1.0066873. That lower bound leaves the actual width budget
undecided. The check also leaves open several bands or a cutoff that
varies within a band. It gives no candidate a pass and used no new
simulations. Phase 8 remains NO-GO.

```sh
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_radial_band_width.R
```
