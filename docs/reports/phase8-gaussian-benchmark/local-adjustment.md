# A counterexample to local disk shrinkage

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

This counterexample resolves the half-standard-error window. Narrower
windows and other shapes remain open. Phase 8 remains NO-GO. Retain the
$\chi^2_1$ interval and `near_double_null`. I7, the package release, and
pmed submission remain on hold. No new simulations ran.
