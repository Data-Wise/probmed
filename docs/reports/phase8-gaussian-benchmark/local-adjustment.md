# Local disk shrinkage for the Gaussian product interval

## Counterexample for a half-standard-error square

**2026-11-25.** In the independent Gaussian product experiment, shrinking
the disk when both observed paths lie within half a standard error of zero
fails the 95% coverage requirement. Every inner radius that brings origin
coverage down to 97% or less gives coverage below 93.123% at the mean
pair $(1/2,1/2)$. At the 97% tuning, the rule still covers at least 95%
along both axes.

## Rule and origin tuning

Let $X\sim N_2(\mu,I_2)$ and $\theta=\mu_1\mu_2$. The interval is the
product image of the disk centered at $X$. Use the original radius
$k=\Phi^{-1}(0.975)$ outside $B=[-1/2,1/2]^2$ and a radius $\ell\in[0,k]$
inside $B$. The image is a nonempty closed interval containing $X_1X_2$.
Outside $B$ it equals the benchmark interval. The probability of landing
inside $B$ tends to zero along strong-path sequences, so the adjustment
preserves the benchmark's limiting widths there. [Benchmark proof](proof.md)

At $\mu=0$, the original interval excludes zero when both $|X_i|>k$,
with probability $0.05^2$. For $\ell\le 1/2$ there is an additional
disjoint rejection event where both $\ell<|X_i|\le 1/2$. The tuning
$\ell_*$ for 97% origin coverage therefore satisfies

$$
q=2\{\Phi(1/2)-\Phi(\ell_*)\}=\sqrt{0.03-0.05^2}=\sqrt{11/400}.
$$

It gives $\ell_*\approx 0.275533598$. Every radius with at most 97% origin
coverage is at most $\ell_*<0.277$. The exact check below certifies the
last inequality.

## Nonzero-target counterexample

Take $\mu=(1/2,1/2)$, so $\theta=1/4$. Every point $(s,t)$ with $st=1/4$
has squared norm $s^2+t^2\ge 2|st|=1/2$. If $\|X\|\le 0.43$, then
$X\in B$ and every point in its adjusted disk has norm at most
$0.43+\ell_*<0.707<1/\sqrt 2$. The interval excludes $1/4$ on this event.

The density of $X$ relative to the centered Gaussian density is
$\exp(\mu\cdot X-\|\mu\|^2/2)$. Integrating over the disk $\|X\|\le 0.43$
pairs $x$ with $-x$, so the factor $\exp(\mu\cdot x)$ averages to
$\cosh(\mu\cdot x)\ge 1$. Under the centered law the squared norm is
$\chi^2_2$, giving the rejection lower bound

$$
\Pr_\mu(\|X\|\le 0.43)
\ge e^{-1/4}\{1-e^{-0.43^2/2}\}>0.06877.
$$

Thus coverage is below $1-0.06877=0.93123$. Every smaller inner radius
also excludes the true product on this event.

## The zero-product test passes at the 97% tuning

By symmetry take $\mu=(m,0)$ and set $\ell=\ell_*$. Write $P_m$ for the
law of a univariate $N(m,1)$ variable $Z$. The original rejection rate
is $0.05 P_m(|Z|>k)$ and the added rejection is
$q P_m(\ell_*<|Z|\le 1/2)$. On the absolute-value scale the density ratio
relative to the centered law is $e^{-m^2/2}\cosh(m|Z|)$, increasing in
$|Z|$. Comparing the band inside $1/2$ with the band between $1/2$ and
$k$ gives

$$
qP_m(\ell_*<|Z|\le 1/2)
\le \frac{q^2}{0.95-P_0(|Z|\le 1/2)}\,P_m(|Z|\le k)
<0.05 P_m(|Z|\le k).
$$

The strict inequality uses $P_0(|Z|\le 1/2)<0.399$ and
$(11/400)/(0.95-0.399)<0.05$. Adding the original rejection rate gives
at most 5%. The off-axis example is needed to expose the coverage failure
at this tuning.

## Replay the exact inequalities

The bound $\pi>223/71$ gives $(2\pi)^{-1/2}<0.399$. Keeping the first
three positive terms of $e^{t^2/2}$ bounds the normal density on
$[0.277,1/2]$ by $0.399/(1+t^2/2+t^4/8)$. The code uses a left sum of this decreasing
bound and alternating exponential sums to verify the inequalities with
rational arithmetic.

```python
from fractions import Fraction as F
from math import factorial

density_cap = F(399, 1000)
assert 1 / (2 * F(223, 71)) < density_cap**2

lo, hi = F(277, 1000), F(1, 2)
step = (hi - lo) / 16
left = (lo + i * step for i in range(16))
band_upper = 2 * step * density_cap * sum(
    1 / (1 + t*t/2 + t**4/8) for t in left
)
assert band_upper**2 < F(11, 400)
assert F(11, 400) / (F(95, 100) - density_cap) < F(1, 20)

radius = F(43, 100)
assert (radius + lo)**2 < F(1, 2)

def exp_minus_partial(x, degree):
    return sum((-x)**i / factorial(i) for i in range(degree + 1))

lower = exp_minus_partial(F(1, 4), 5) * (
    1 - exp_minus_partial(radius**2 / 2, 4)
)
assert lower > F(6877, 100000) > F(1, 20)
```

## Uniform coverage in a 0.21-standard-error square

In the same ideal Gaussian experiment, set $b=0.21$ and $B=[-b,b]^2$.
The original $k$-disk interval, **using only its coverage outside $B$**,
still covers each true product with probability at least 95% for every
mean pair. The proof combines analytic bounds with exact certificates
for the bounded regions. It follows that any smaller disk inside $B$
preserves the coverage bound. For the candidate with 97% origin coverage
use the radius

$$
\ell=\Phi^{-1}\left(\Phi(b)-\tfrac12\sqrt{11/400}\right)
\approx 0.000628020023.
$$

The extra origin rejection is $[2\{\Phi(b)-\Phi(\ell)\}]^2=11/400$,
disjoint from the original rejection of $0.05^2$. All results here are
for independent Gaussian observations with known unit variances.

### Weak means, axes, and large products

For means of norm at most $\sqrt{2}$, add an upper bound on $\Pr_\mu(B)$
to each original [weak-mean certificate](proof.md)
box. The probability of a symmetric normal window decreases with the
absolute mean. On each mean box, use its lower corner in the nonnegative
quadrant and bound the two window masses by rational rectangle sums. The
largest combined rejection bound across the 92 boxes is exactly
$372339051399263/10^{16}<0.05$.

On the axes let $q_0=\Pr_0(|Z|\le b)$ for a standard normal $Z$. The
extra loss from removing all of $B$ is $q_0\Pr_m(|Z|\le b)$ at $(m,0)$.
The same monotone density ratio on the absolute-value scale used for the
half-standard-error square bounds this by
$q_0^2\Pr_m(|Z|\le k)/(0.95-q_0)$. The factor is below $0.05$. Adding the
original rejection $0.05\Pr_m(|Z|>k)$ gives at most 5%.

If $|\theta|\ge2.65$, every point on $H_\theta$ has norm at least
$\sqrt{2|\theta|}$. Every point in the original disk around an observation
in $B$ has norm at most $\sqrt{2}b+k<\sqrt{2\cdot2.65}$. Removing $B$ costs
no coverage for these targets.

### Reference acceptance for the remaining means

Sign changes and swapping reduce the remaining region to $u\ge v>0$,
$u^2+v^2>2$, and $0<uv<2.65$. Conditional on the error radius $r$, use the
reference set $E$ from the [benchmark geometry](proof.md).
For $r\le k$ it is the whole observation circle. For $r>k$, use the arcs
in the $k$-disks around the left and right points on the positive
hyperbola branch at chord length $L=\sqrt{r^2-k^2}$ from $(u,v)$.
The arcs have disjoint interiors and the same total angular measure as
the straight-line tube. Thus $\Pr_\mu(E)=0.95$ and $E$ is contained in
the original acceptance set. It suffices to exhibit additional original
acceptance outside $E\cup B$ whose probability bounds the loss in $B$.

### Strong-path tail

For $u\ge20$ let $Q=[1.7,1.8]\times[4.1,4.2]$. Each observation $(x,y)$
in $Q$ is within $k$ of the hyperbola point $(uv/y,y)$, since
$0<uv/y<1.7$ and $x\le1.8$. Its error radius exceeds $k$.

The right chord has first coordinate at least $u$, so its disk misses
$Q$. If the left chord had first coordinate $a\le1.3$, then its squared
length would be at least $(u-1.3)^2$. But at any observation in $Q$,

$$
L^2\le (u-1.7)^2+4.2^2-1.95^2 < (u-1.3)^2.
$$

The left chord therefore has $a>1.3$ and second coordinate less than
$2.65/1.3$. Its disk misses $Q$ because $4.1-2.65/1.3>k$. Consequently
$Q$ provides additional acceptance outside $E\cup B$. Bounding the
density below on $Q$ and above on $B$ gives

$$
\frac{\Pr_\mu(Q)}{\Pr_\mu(B)}\ge
\frac{0.01}{(2b)^2}\exp\left\{
\frac{(u-b)^2-(u-1.7)^2-4.2^2}{2}\right\}>1.
$$

The exponent increases with $u$. At $u=20$ even its linear exponential
lower bound $1+x$ suffices. This covers every mean in the tail region.

### Bounded remainder

The exact certificate covers $u<20$ with closed mean boxes of side $0.1$.
It includes every box with $u_0\ge v_0\ge0$, $u_0v_0\le 2.65$, and upper
corner of squared norm greater than 2. This gives 827 boxes. For each
box the certificate compares two mass bounds.

- **Loss upper bound.** Sum upper masses of $0.01$ squares in $B$.
  Skip a square if the largest observation norm plus 1.96 is strictly
  below the minimum target norm $\sqrt{2u_0v_0}$. The original disk then
  misses the target throughout that square.
- **Gain lower bound.** Sum lower masses of $0.05$ squares in
  $[-5,5]\times[-6,6]$ wholly outside $B$. Count a square only if its
  error radius exceeds $k$, it is farther than 1.96 from both possible
  chord locations, and every observation is within 1.95 of a witnessed
  point on the target hyperbola. For the last test, fix one coordinate
  $a\ne0$ and bound the other coordinate $uv/a$ over the mean box.

For the chord exclusion tests, bound $r^2$ by distances between the
observation and mean rectangles. Enclose $L$ using $1.95<k<1.96$. The
left chord's squared length can be expressed as
$(u-a)^2(1+(v/a)^2)$ in its first coordinate $a$, or
$(c-v)^2(1+(u/c)^2)$ in its second coordinate $c$. Along the branch the
first coordinate decreases with $L$ and the second increases. At fixed
$L$, $a$ increases in both means, while $c$ decreases in $u$ and
increases in $v$. These follow by comparing the squared length formulas
at fixed $a$ or $c$. Enclose each coordinate by integer bisection at the
appropriate mean and length endpoints, using the one-sided limits at
zero. The right chord is the swapped left chord. A square farther than
1.96 from both chord rectangles misses both reference disks.

The mass comparisons use a common positive density factor for each
mean box. In each coordinate use the minimum distance $d_0$ from the
mean box to $[-b,b]$ as reference. The remaining density factors are
$\exp((d_0^2-d^2)/2)$, using the farthest mean-to-square distance $d$ for
lower bounds and the nearest distance for upper bounds. Coordinates are
integers in hundredths. Round the exponent outwards to hundredths and
bound the resulting power of $e^{0.01}$ by rounded integer products or
reciprocals. The enclosed constant $e^{0.01}$ and the radius inequalities
are checked with fractions. Each square contributes its area times its
bounded two-coordinate density. Shared boundaries have probability
zero. In all 827 boxes the gain lower bound reaches the loss upper
bound. There are zero unresolved boxes.

### Inversion and width

The disk image is compact, connected, and contains $X_1X_2$. The two
intervals coincide outside $B$, and $\Pr_\mu(B)\to0$ as a path gets
stronger. Under a common Gaussian error coupling they eventually
coincide along every such sequence. Their difference in widths is
bounded on $B$, so its expectation also tends to zero. Combined with
the baseline's sharpness, the adjusted interval has infimum coverage
95% in this experiment.

Inside $B$ the adjusted width is at most
$2\ell\sqrt{2}b+\ell^2$, by expanding the product about $X$ and using
$|d_1d_2|\le\|d\|^2/2$. The original width is at least $k^2$: the two
opposite diagonal displacements with equal signs average to
$X_1X_2+k^2/2$, and the opposite-sign pair averages to $X_1X_2-k^2/2$.
The adjusted width is therefore below **0.01% of the original width**
every time the adjustment activates. Deterministic quadrature gives the
following approximate mean widths in standardized product units. The
activation probabilities use univariate Gaussian window masses.

| True mean pair | Activation | Mean original width | Mean adjusted width | Reduction |
|---|---:|---:|---:|---:|
| (0, 0) | 2.767% | 7.376 | 7.259 | 1.589% |
| (0.25, 0.25) | 2.601% | 7.506 | 7.396 | 1.468% |
| (0.5, 0.5) | 2.163% | 7.853 | 7.761 | 1.166% |
| (1, 0.5) | 1.494% | 8.534 | 8.471 | 0.742% |
| (2, 0) | 0.385% | 10.766 | 10.750 | 0.152% |

At the origin, when the adjustment activates, the conditional mean
width falls from about 4.236 to 0.000201. This implements the reduction
in origin coverage by producing a nearly point-sized interval in a
small fraction of cases. The fitted-model and frozen T5 checks remain
open for any candidate selected for further work.

## Gentler adjustment by one-sided truncation

The screen requires at least half of the original width for every
observation and retains the 97% double-null target. Use the same
$b=0.21$, $\ell$, and original interval $[L_k(X),U_k(X)]$ as above.
Activate only when $\ell<|X_i|\le b$ for both coordinates. Set
$d=(|X_1|-\ell)(|X_2|-\ell)$ on this event, and use

$$
C(X)=\begin{cases}
  [d,U_k(X)] & \text{if the adjustment activates and } X_1X_2>0,\\
  [L_k(X),-d] & \text{if the adjustment activates and } X_1X_2<0,\\
  [L_k(X),U_k(X)] & \text{otherwise.}
\end{cases}
$$

**Coverage.** On activation, the entire $\ell$-disk stays in the
observation's quadrant. Each coordinate in the disk has absolute value
at least $|X_i|-\ell$, so its product has the observed sign and magnitude
at least $d$. Thus $C(X)$ contains the earlier small-disk interval and
is contained in the original interval for every observation. The earlier
certificate gives at least 95% coverage for every true path pair in the
independent unit-variance Gaussian model. The rule also agrees with the
original interval outside $B$, preserving its strong-path limit. On
activation $d>0$ and $d<|X_1X_2|$. The interval excludes zero and still
contains the observed product in its interior. At the double null, the
activation probability is $[2\{\Phi(b)-\Phi(\ell)\}]^2=11/400$. This is
disjoint from the original 0.0025 rejection event, giving exactly 97%
coverage. The 95% guarantee is unconditional. When the rule activates,
the whole interval has the observed product's sign.

**Width.** Let $t=X_1X_2$ and rotate to coordinates $(s,w)$, so the
product equals $(s^2-w^2)/2$. Set $A=|s|$, $D=|w|$, and define

$$
M(A,D)=\max_{a,c\ge0,\ a^2+c^2\le k^2}
\left\{Aa+Dc+(a^2-c^2)/2\right\}.
$$

Choosing the displacement signs to maximize the linear terms gives
$U_k-t=M(A,D)$ and $t-L_k=M(D,A)$. If $t>0$, then $A\ge D$.
Take a maximizer $(a,c)$ for $M(D,A)$. If $a\ge c$, evaluating it in
$M(A,D)$ gains $(A-D)(a-c)\ge0$. If $a<c$, swapping the coordinates
keeps the linear term and increases the quadratic term. Thus $U_k-t$
is at least half the original width. Since $d<t$, the retained width
is at least as large. Reflecting one observation coordinate proves the
same bound for $t<0$. The rule therefore keeps at least half of the
original width in every case, and its absolute width is at least
$k^2/2$ in standardized product units.

The deterministic check compares both signs, coordinate swaps, axes,
and the activation boundaries in 81 fixtures. Two quadrature orders
give the following approximate width comparisons.

| True mean pair | Activation | Original mean width when active | Adjusted mean width when active | Overall mean width reduction |
|---|---:|---:|---:|---:|
| (0, 0) | 2.750% | 4.236 | 2.213 | 0.754% |
| (0.25, 0.25) | 2.586% | 4.236 | 2.213 | 0.697% |
| (0.5, 0.5) | 2.150% | 4.236 | 2.213 | 0.554% |
| (1, 0.5) | 1.485% | 4.237 | 2.213 | 0.352% |
| (2, 0) | 0.383% | 4.238 | 2.215 | 0.072% |

The candidate passes the Gaussian screen. Its overall mean width gain
is modest. Fitted-model transfer must address signed standardized path
estimates, estimated variances, and numerical endpoint accuracy.

### Replay the narrower-square results

Run from this report directory. The compact certificate uses 128-bit
integers available in Clang and GCC. Its square-root seed is corrected
by integer comparisons before use in the certificate.

```sh
python3 -B certify_local_weak.py
work=$(mktemp -d)
c++ -std=c++17 -O2 -Wall -Wextra -Werror certify_local_compact.cpp -o "$work/compact"
"$work/compact"
Rscript --vanilla check_local_widths.R
```

Phase 8 remains NO-GO. Retain the $\chi^2_1$ interval and
`near_double_null`. I7, the package release, and pmed submission remain
on hold. No new simulations ran.
