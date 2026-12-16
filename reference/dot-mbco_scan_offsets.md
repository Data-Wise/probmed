# Outward scan offsets: `linear` steps of `step`, then steps that double.

The doubling bounds the number of constrained fits to about
`linear + log2(range / step)` however small `step` is, so a profile that
never crosses (a weakly identified fit) cannot run for `range / step`
iterations. A crossing found in the doubling zone is bracketed by a
wider interval, which
[`uniroot()`](https://rdrr.io/r/stats/uniroot.html) then refines.

## Usage

``` r
.mbco_scan_offsets(step, range, linear = 8L)
```
