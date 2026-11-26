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
