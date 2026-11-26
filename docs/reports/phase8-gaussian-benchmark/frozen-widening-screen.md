# Saved coverage screen for the frozen Phase 8 widening rule

**Decision (2026-11-25). Stop the screen.** The minimum gate was
inconclusive in 11 of 100 cells. All four origin ceilings passed. The
[frozen stopping rule](frozen-widening-design.md#numerical-requirements-for-the-saved-screen)
ended the screen before endpoint enclosure or paired-width replay.

## Coverage

The replay used all 200,000 rows in the frozen T5 archive. It first
reproduced the archived baseline scores, then reconstructed the
standardized path magnitudes from the two branch LRs and $N$. On
inactive rows it compared the saved truth LR with the frozen cutoff.
On active rows the signed cut excludes `P_med = 0.5` and cannot restore
a baseline miss. For nonnull active rows included by the baseline,
the archive leaves inclusion uncertain. In each cell the replay uses
the lower count for the exact Clopper–Pearson lower bound and the upper
count for the upper bound, following the
[T5 criteria](../../specs/SPEC-2026-10-15-t5-prototype-audit.md).

The wider cutoff recovered 78 inclusions. Clipping removed between
1,773 and 3,190 baseline inclusions. The minimum gate passed in 89
cells. In each of the 11 inconclusive cells the inclusion count was
exact, so resolving active-row uncertainty cannot change the decision.
The limiting cell ($h_a=h_b=4$, $N=100$, `cov=TRUE`) gained three
inclusions, from 1,883 to 1,886 of 2,000. Its exact 95% interval was
[93.192%, 95.276%]. Reaching the 94% lower-bound threshold requires
1,901 inclusions, 15 more than observed.

All four origin counts were exact. Each cell had 2,000 rows.

| $N$ | `cov` | Baseline | Frozen rule | Exact 95% interval |
| ---: | :--- | ---: | ---: | :--- |
| 100 | FALSE | 1,994 | 1,907 | [94.333%, 96.231%] |
| 1,000 | FALSE | 1,997 | 1,915 | [94.771%, 96.591%] |
| 100 | TRUE | 1,992 | 1,903 | [94.115%, 96.050%] |
| 1,000 | TRUE | 1,994 | 1,916 | [94.826%, 96.636%] |

These results concern the fitted procedure on the saved T5 lattice.
The [Gaussian coverage guarantee](frozen-widening-design.md#one-rule)
applies to the ideal experiment. The replay used no new simulations.
Phase 8 remains NO-GO. I7, the package release, and pmed submission
remain on hold.

Run from the repository root to reproduce the counts and list all 11
inconclusive cells.

```sh
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_frozen_widening_coverage.R
```

## Can moving the band close the gap?

Any interval formed by inverting the same profile LR with cutoff at most
$1.01\chi^2_{1,.95}$ and then clipping is a subset of the unclipped
interval at that cap. Thus the number of saved rows with truth LR at or
below the cap is an upper bound on inclusions, regardless of where the
band starts and ends. This gives the rule the full cutoff increase on
every row and gives back every inclusion that clipping could remove.

Even this upper bound falls short in the same 11 cells. Its largest
count in the limiting cell is 1,886 of 2,000, still 15 short. Any band
under the same cap therefore leaves the minimum-coverage gate unmet.
This is a bound for the saved lattice and the same profile LR. No new
candidate was scored and no width criterion was evaluated.

Run from the repository root to reproduce the upper counts.

```r
saved <- utils::read.csv("inst/sim/results/calibration/mbco_null/replications.csv.gz")
cap <- 1.01 * stats::qchisq(0.95, df = 1)
upper <- stats::aggregate(
  list(inclusions = as.integer(saved$lr_true <= cap), reps = 1L),
  saved[c("h_a", "h_b", "N", "cov")],
  sum
)
upper$lower_bound <- stats::qbeta(0.025, upper$inclusions,
                                  upper$reps - upper$inclusions + 1L)
upper[upper$lower_bound < 0.94, ]
```

## Minimum cutoff on the saved lattice

The minimum gate requires 1,901 inclusions in each 2,000-row cell.
With closed LR sublevel sets, a cap below a cell's 1,901st smallest
truth LR cannot meet that count, even if every row gets the cap and
clipping is removed. Take the largest such LR over cells for a
necessary cap. Repeat using only inactive rows for a sufficient cap
for the minimum gate, even if every active row misses.

The bounds coincide at each sample size. Values below are rounded
for display. The replay uses the full saved values.

| $N$ | Necessary and sufficient cap for the minimum gate | Increase over χ²₁ cutoff | Limiting cell $(h_a,h_b)$, `cov` |
| ---: | ---: | ---: | :--- |
| 100 | 4.2216551163 | 9.897% | (4, 4), TRUE |
| 1,000 | 4.0482126293 | 5.382% | (4, 2), TRUE |

At the larger cap, all 100 minimum gates pass on inactive inclusions
alone. All four origin ceilings also pass. The largest exact upper
confidence bound at the origin is 96.6812%, and clipping excludes the
origin truth on active rows. This calculation applies the cap to every
inactive row as a diagnostic. It establishes the minimum cutoff room
needed to clear the saved coverage gates in this LR family. It leaves
the paired-width budget, strong-path behavior, and coverage on fresh
data open. The frozen candidate and its settings are unchanged.

Run from the repository root. The check verifies the rank construction
with direct inclusive and strict LR counts and uses exact binomial
intervals for the origin ceilings. It uses the same frozen archive and
activation check as the original replay.

```r
invisible(capture.output(source("docs/reports/phase8-gaussian-benchmark/check_frozen_widening_coverage.R")))
groups <- split(seq_len(nrow(saved)), saved[c("h_a", "h_b", "N", "cov")], drop = TRUE)
k <- 1901L
lower_bound <- function(count) stats::binom.test(count, 2000)$conf.int[1L]
stopifnot(lower_bound(k - 1L) < .94, lower_bound(k) >= .94)

bounds <- do.call(rbind, lapply(groups, function(rows) {
  all_lr <- saved$lr_true[rows]
  inactive_lr <- all_lr[!active[rows]]
  data.frame(saved[rows[1L], c("h_a", "h_b", "N", "cov")],
             necessary = sort(all_lr, partial = k)[k],
             sufficient = sort(inactive_lr, partial = k)[k])
}))
by_n <- stats::aggregate(cbind(necessary, sufficient) ~ N, bounds, max)
stopifnot(all(by_n$necessary == by_n$sufficient))
cap <- max(by_n$sufficient)
stopifnot(any(vapply(groups, function(rows) sum(saved$lr_true[rows] < cap) < k, logical(1))))
included <- vapply(groups, function(rows) {
  sum(!active[rows] & saved$lr_true[rows] <= cap)
}, integer(1))
origin <- bounds$h_a == 0 & bounds$h_b == 0
origin_upper <- vapply(included[origin], function(count) {
  stats::binom.test(count, 2000)$conf.int[2L]
}, numeric(1))
stopifnot(all(included >= k), length(origin_upper) == 4L, all(origin_upper <= .97),
          all(saved$truth[saved$h_a == 0 & saved$h_b == 0] == .5))
by_n$increase_pct <- 100 * (by_n$necessary / critical - 1)
print(by_n, digits = 12, row.names = FALSE)
print(bounds[bounds$necessary == by_n$necessary[match(bounds$N, by_n$N)], ],
      digits = 12, row.names = FALSE)
print(max(origin_upper), digits = 12)
```
