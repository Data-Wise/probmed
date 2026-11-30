# Frozen design for the Phase 8 widening screen

Frozen before scoring a widening candidate on any saved row. Keep the
existing T5 thresholds and the width budget in the
[Phase 8 plan](../../../tasks/plan-phase8-follow-up.md#42-freeze-one-design-and-its-width-budget).

## One rule

Let $k^2=\chi^2_{1,.95}$ and let $r$ be the Euclidean norm of the two
ML-standardized fitted path estimates. Keep the existing
[0.27 clipping rule](larger-adjustment.md#candidate-and-screening-rule)
on active rows. On inactive rows, invert the exact profile LR with a
target-independent cutoff $c(r)$:

$$
L=\sqrt 2+k,\qquad
c(r)=\begin{cases}
1.01 k^2 & L\le r<2L,\\
k^2 & \text{otherwise.}
\end{cases}
$$

The lower radius is where the original $k$-disk ceases to intersect
the interior of the weak-mean region of radius $\sqrt 2$. Doubling
that lower radius gives a bounded region for widening. The cutoff
multiplier comes from the pointwise ideal width bound below. These
choices do not use row-level recovery results. The cutoff uses only
the saved branch LRs and $N$ in replay. No choice depends on the true
paths, cell label, or whether an individual row missed the truth.

The likelihood sublevel sets are nested compact sets with continuous
paths to the unrestricted fit, as shown in the
[fitted proof](fitted-model.md#fitted-one-sided-adjustment). Their
probability images are intervals, and raising the cutoff keeps every
previous inclusion. Set inclusion therefore preserves the certified
95% ideal Gaussian coverage, the ideal half-width guarantee, and the
fitted 95% uniform asymptotic lower bound on fixed raw-path compact
sets under common controls and positive fixed variances. If a
standardized true path diverges, the probability of any adjustment
tends to zero. Both adjustments have bounded support in observation
space, so the strong-path width limit is unchanged in the ideal model.
These results do not establish finite-sample fitted coverage away
from the double null. At the ideal double null, coverage is between
95.5% and 95.75%. The saved origin upper bound of 96.9053% still applies
when the exact active cut excludes 0.5.

## Ideal width budget and boundary checks

In the ideal model, at an inactive observation the wider interval is a
product image of a disk with radius at most $s k$, where $s=\sqrt{1.01}$.
For either endpoint relative to the observed product, maximize
$F(d)=\lambda(d)+Q(d)$ over displacements, with $\lambda$ linear and
$Q$ quadratic. The sign of a maximizing displacement can be chosen
so that $\lambda(d)\ge0$. For $\|d\|\le sk$ we then have
$F(d)\le s^2F(d/s)$. Applying this to both endpoints bounds the widened
width by 1.01 times the original width at each observation. The
active rule only reduces width.

At the ideal origin, the change in mean width also meets the 0.995
ratio. On activation, which has probability $17/400$, the disk
contains the centered disk of radius $k-\sqrt 2\cdot0.27$. Clipping
removes at least half the square of that radius in product width.
The original width is between $k^2$ and $k^2+2k r$. For the origin,
$E r=\sqrt{\pi/2}$ and
$E[r\mathbf1\{r\ge L\}]\le(L+1/L)\exp(-L^2/2)$. Divide the lower
bound on clipping savings by the upper bound on original mean width.
Divide the upper bound on the widening cost by $k^2$. The difference
is at least 0.5885% of original mean width, rounded down. This
calculation concerns ideal widths. The fitted paired-width gate
still requires the numerical replay.

On activation, store the clipped endpoint as the sign and log
magnitude of the fitted probit cut. For standardized magnitudes
$x_a,x_b$ and residualized treatment sum of squares $A$, its absolute
value is

$$
|q_{\rm cut}|=
\frac{|\Delta|(x_a-\ell)(x_b-\ell)}{\sqrt{2 A(N+x_b^2)}}.
$$

Use this signed cut to decide inclusion. The exact endpoint is closed
at its nonzero probit value. When its probability rounds to 0.5,
display the strict implication `P_med > 0.5` or `P_med < 0.5` with
the exact cut recorded in signed log-probit form. The strict
inequality conveys exclusion of the null and leaves the precise
endpoint in the stored cut. The checks cover both signs, the clipping
and widening boundaries, contrast reversal and five fitted fixtures
with estimated variances, with and without a common covariate.

## Numerical requirements for the saved screen

Use the [normalized profile](saved-widening-feasibility.md#paired-width-reconstruction)
at $k^2$ and, where the rule widens, $1.01k^2$. Verify nesting and the
accepted side of each endpoint. A numerical root may seed a bracket.
To bound endpoint error independently of the optimizer, enclose the
extrema of the canonical probability-target coordinate $t$ over
the associated likelihood sublevel set. Specifically, write
$f(r)=\log r+1/r-1$ and, at fixed $r_m,r_y,v$, let

$$
H=c-N\{f(r_m)+f(r_y)\}-(v-x_b)^2/r_y.
$$

For $H\ge0$, the two extremes in $u$ are
$x_a\pm\sqrt{r_mH}$. Evaluate both to allow either sign of $v$.
For the saved $N\ge100$ and the two cutoffs, $r_m,r_y\in[1/2,2]$
and $|v-x_b|\le\sqrt{2c}$ by the nonnegative loss terms. A
deterministic subdivision can enclose the endpoints over this
three-dimensional box. Use outward-rounded interval evaluation,
discard boxes whose upper bound on $H$ is negative, and use feasible
points as inner bounds. Refine unresolved comparisons or record
them as inconclusive. A solver convergence flag alone is insufficient.

For each paired row, allow an absolute probability error of $10^{-7}$
at each saved baseline endpoint as a declared numerical sensitivity
allowance. The saved archive does not supply certified endpoint errors.
Convert the allowance to a probit interval. Bound the positive scale
using the ratio of largest absolute archived and canonical probit
endpoints, with interval arithmetic in numerator and denominator.
Check both endpoints under either reflection. If neither orientation
is compatible or the scale cannot be bounded, the width criterion is
inconclusive. Propagate the scale and endpoint brackets through the
normal CDF to paired widths and use both numerator and denominator
bounds for each cell’s width ratio. Use all 50 paired rows per cell.
A width criterion passes when the upper ratio bound meets its limit.
It fails when the lower bound exceeds the limit. Otherwise it is
inconclusive.
A result that depends on the allowance must report that dependence.
For an unresolved scale comparison, seek the original $A$ for the
affected paired rows, if retained, before requesting additional evidence.

Compare saved LRs with the declared cutoff using the existing
unambiguous counts and conservative ambiguity bounds. Report both
frozen coverage gates and every cell's paired-width criterion.
The screen stops on a failure or inconclusive criterion. No rule
parameters or width thresholds may change in response to that replay.

```sh
Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_frozen_widening_design.R
```

The design check reads no saved rows. The global numerical enclosure
and frozen replay are the next step. Phase 8 remains NO-GO. I7, the
package release, and pmed submission remain on hold.
