# Saved-data feasibility for selective widening

The frozen archive contains the true `P_med` value and its profile LR,
the two zero-branch LRs, the cell and replication keys, and χ²₁
endpoints for replications 1–50 in each cell. It contains neither signed
path estimates nor the residualized treatment sum of squares. This
audit checks what those omissions mean for a future screen that keeps
the 0.27 activation and enlarges the interval only on inactive rows.

## Coverage gates

Recover the two absolute ML-standardized paths from the saved branch
LRs as $x_j=\sqrt{N\operatorname{expm1}(\mathrm{LR}_j/N)}$. These
determine activation. A target-independent cutoff computed from saved
inputs can determine inclusion on every inactive row by comparison
with `lr_true`. If that cutoff only increases, every baseline inclusion
on an inactive row is guaranteed to remain included.

On active rows the fixed clipping excludes a true `P_med` of 0.5. It
also excludes every target the baseline already excluded. A nonzero
target that the baseline included may depend on the unknown product
sign and the fitted cut's magnitude. Count every such row as excluded
for the lower bound and included for the upper bound.

At 2,000 rows, the minimum gate needs 1,901 inclusions. The 85 cells
already at that threshold on inactive rows include all 44 cells with
the 1,417 potentially ambiguous active inclusions. The other 15 cells
have no ambiguous active inclusions, so their minimum gate can be
scored directly. The largest deficit is 18. Every cell has at least
1,910 inactive rows, so activation alone does not rule out clearing
the minimum gate. In the four origin cells, even including every
inactive row gives an upper bound at or below 96.9053%, provided the
reported active interval excludes 0.5. This determines whether the
gates pass for a future rule based on saved inputs. Some exact
inclusion counts will still need to be reported as ranges.

## Paired width reconstruction

Under the common-design Gaussian model, use $A$ for the residualized
treatment sum of squares and $B=N\widehat V_m$ for the residualized
mediator sum of squares. Write $u=a\sqrt{A/\widehat V_m}$,
$v=b\sqrt{B/\widehat V_y}$, and $r_j=V_j/\widehat V_j$. Reflect each
slope coordinate if needed to make its fitted value $x_a$ or $x_b$
nonnegative. The [fitted profile loss](fitted-model.md#profile-likelihood-and-gaussian-coordinates)
in these coordinates is

$$
D=\sum_{j=m,y}N\{\log r_j+1/r_j-1\}
   +\frac{(u-x_a)^2}{r_m}+\frac{(v-x_b)^2}{r_y}.
$$

For a nonzero treatment contrast $\Delta$, write $s$ for the sign of
the fitted probit. In the reflected coordinates, the target
$t=s\sqrt A\,\Phi^{-1}(p)/|\Delta|$ obeys

$$
t=\frac{uv}{\sqrt{2(Nr_y+v^2r_m)}}.
$$

Thus $N,x_a,x_b$ determine the exact profile as a function of $t$ at
every cutoff. The fitted sign reflects the interval and $|\Delta|/\sqrt A$
rescales its probit endpoints. Active clipping uses the canonical
cut $(x_a-\ell)(x_b-\ell)/\sqrt{2(N+x_b^2)}$. Reflection leaves probability
width unchanged because $\Phi(-q)=1-\Phi(q)$.

For an exact, untruncated baseline endpoint pair, its probits and the
canonical χ²₁ endpoints determine the scale. In particular, take the
ratio of the largest absolute probit endpoint to the largest absolute
canonical endpoint. In the saved-data check, fit one positive scale to
both endpoints and verify their agreement under one of the two
orientations. The same scale and the canonical profile give a way to
compute paired candidate widths without refitting raw datasets. All
5,000 saved endpoint pairs reconciled, with a largest discrepancy of
$7.20\times10^{-10}$ on the probit scale and no profile failures. The
replay establishes numerical agreement at the baseline cutoff.
When freezing a rule, specify root checks and conservative endpoint and
scale error bounds for the width budget. The baseline discrepancies
alone do not give a bound on candidate endpoint error. An unresolved
comparison at the budget requires an evidence proposal for author
review, starting with the original $A$ for affected rows if retained.

## Disposition

The archive supports the coverage gate decisions without extra signed
estimates. The 50 saved endpoint pairs per cell provide a numerical
route to paired widths. Advance to defining one rule and its numerical
checks before scoring. Keep the coverage and width thresholds fixed.

Run from the repository root. The check reads the frozen archive and
reconstructs the baseline endpoints only.

```sh
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_saved_widening_feasibility.R
```

Phase 8 remains NO-GO. I7, the package release, and pmed submission
remain on hold. No new simulations ran.
