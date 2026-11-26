# Width bound for a single Phase 8 widening band

With the saved $N=100$ rows, any constant cutoff on one radial band
that can still meet both gates lies in the narrow range
$[4.5497,\,5.0431)$, rounded outward. The width bounds use the
declared $10^{-7}$ absolute error allowance per archived endpoint.
The [endpoint replay](radial-band-endpoint-bounds.md) subsequently
excluded the bands in that range.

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

## Limiting-cell result

The replay checked 310,486 minimal bands at 782 cutoff breakpoints
where the nine cells had enough eligible misses. The bound rules out
189 of those breakpoints and their following intervals. At the minimum
coverage cutoff, the least costly band increases mean width by at least
1.0202% in the limiting cell, above the 1% budget. This cell alone
first leaves a breakpoint unresolved at 4.4963788516.

## Check across 26 cells

Apply the same lower bound to every nonorigin $N=100$ cell whose 50
paired rows are all inactive. For each of these 26 cells, the candidate
compares with the full 50-row mean-width budget, with baseline widths
outside the band. Exclude a band if its lower bound exceeds 1.01 in
any one cell. Requiring another cell to meet its budget can only
reduce the bands that survive.

This check excludes all bands at 606 of the 782 breakpoints. It leaves
7,933 of the 310,486 minimal bands unresolved at 176 breakpoints.
Enumerating from right endpoints and using direct row masks reproduced
the exclusion decision at all 782 breakpoints.
The first unresolved breakpoint is 4.54971536744. The next breakpoint
after the last unresolved one is 5.04301533671. The reported range
contains the unresolved intervals and may also contain excluded ones.
Every cutoff above the range fails the same necessary screen, because
the last breakpoint also fails. Exact endpoint enclosures would be
needed to tighten the width comparisons for the remaining bands.

The check leaves several bands or cutoffs that vary within a band open.
It gives no candidate a pass and used no new simulations. Phase 8
remains NO-GO.

```sh
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_radial_band_width.R
```
