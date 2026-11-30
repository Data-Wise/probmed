# A wider activation region for one-sided truncation

## Candidate and screening rule

Set the ideal double-null coverage target to 95.5% before scoring the
saved rows, leaving room below the frozen 97% origin ceiling. Use the
[one-sided truncation](local-adjustment.md#gentler-adjustment-by-one-sided-truncation)
with $b=0.27$ and

$$
\ell=\Phi^{-1}\left(\Phi(b)-\tfrac12\sqrt{17/400}\right)
\approx 0.008377833.
$$

Activate when both absolute path estimates lie in $(\ell,b]$. Move the
endpoint opposite the observed product sign to the signed cut of
magnitude $(|X_1|-\ell)(|X_2|-\ell)$. Keep the original far endpoint.
The same width argument guarantees at least half the original width on
every observation, and the strong-path width limit is unchanged. The
disjoint original rejection and activation events have probabilities
$0.05^2$ and $17/400$ at the origin, giving exactly 95.5% coverage.

Replay the baseline on the 100 frozen cells. Score the four origin cells
with the original interval outside activation. Also count every inactive
row as accepted to obtain an upper bound on origin coverage for any
extension that preserves the clipping on active rows. The frozen
Clopper–Pearson gates remain in force. The saved branch likelihood ratios
identify activation via $|X_j|=\sqrt{N\operatorname{expm1}(\mathrm{LR}_j/N)}$.
Origin truth inclusion requires only these magnitudes.

## Uniform coverage in the Gaussian shift experiment

Use the same acceptance geometry as in the
[0.21-square proof](local-adjustment.md#uniform-coverage-in-a-021-standard-error-square).
The proof for $b=0.27$ uses the following bounds.

- **Weak paths.** For $\|\mu\|\le\sqrt 2$, add an upper bound on the
  mass in $[-b,b]^2$ to the original rejection bound. In seven of the
  92 boxes, use a sharper original rejection bound. Write $U,V$ for the
  box's upper mean coordinates in the nonnegative quadrant and set
  $h=1.95-UV$. If both observation magnitudes are below one, the distance
  to the true mean is at most $\sqrt{(1+U)^2+(1+V)^2}<1.95$. Otherwise
  fix the larger observed coordinate on the target hyperbola. The other
  hyperbola coordinate has magnitude at most $UV$, so the disk reaches
  the target if the smaller observed magnitude is at most $h$. Rejection
  therefore requires both magnitudes to exceed $h$. Upper-bound the
  product of those independent two-sided tails at means $U,V$ using
  rational normal integral bounds.
- **Axes.** Let $q_0=\Pr_0(|Z|\le b)$ for a standard normal $Z$. The
  density ratio on the absolute-value scale for mean $m$ against zero
  is $e^{-m^2/2}\cosh(m|Z|)$, increasing in $|Z|$. Its mean on $[0,b]$
  under the zero-mean distribution is at most its mean on $[0,k]$.
  Hence $\Pr_m(|Z|\le b)/\Pr_m(|Z|\le k)\le q_0/0.95$. The entire
  window has mass at most $(q_0^2/0.95)\Pr_m(|Z|\le k)$, where
  $q_0^2/0.95<0.05$. Together with the original axis rejection
  $0.05\Pr_m(|Z|>k)$ this gives at most 5% rejection.
- **Large products and the tail.** The disk cannot reach a product of
  magnitude at least 2.75 inside the window because
  $k+\sqrt 2 b<\sqrt{2\cdot2.75}$. For $u\ge20$ and $0<uv<2.75$,
  the same rectangle $[1.7,1.8]\times[4.1,4.2]$ lies in original
  acceptance outside both reference arcs and the clipping window.
  The original geometric inequalities still hold with the new product
  cap. The quadratic lower bound $1+x+x^2/2$ on the density ratio's
  exponential factor suffices at $u=20$, and its exponent increases
  thereafter. This rectangle offsets the entire window's mass.
- **Compact remainder.** For $u\ge v\ge0$, $u<20$, $u^2+v^2>2$, and
  $0<uv<2.75$, retain the reference-arc gain bound and refine the loss
  bound for one-sided truncation. On a same-sign observation rectangle,
  the positive cut is at most the largest observed product. If the
  smallest target in the mean box is at least that product, clipping
  leaves every originally accepted target in the interval. Omit these
  rectangles from the loss bound. Subdivide any unresolved parent box
  into four $0.05$-side boxes and compare gain and loss again.

The weak-region bound is $499368198250648/10^{16}<0.05$. The compact
certificate resolves all 850 parent boxes, including three by subdivision.
Together the bounds give at least 95% coverage for every mean pair in
the independent unit-Gaussian experiment. The
[fitted-model argument](fitted-model.md#asymptotic-coverage-with-estimated-variances)
applies with these fixed $b,\ell$ because the new activation boundary
also has probability zero in the Gaussian limit. The fitted guarantee
is asymptotic under the same common-design assumptions.

## Saved origin results

All four origin cells pass the minimum and ceiling gates. The last
column gives the largest possible upper confidence bound when zero
remains excluded on every active row, even if an extension includes
zero on every inactive row. All four upper bounds stay below 97%.

| $N$ | Common covariate | Included / 2,000 | Exact 95% binomial interval | Upper bound if every inactive row includes zero |
|---:|:---:|---:|---:|---:|
| 100 | No | 1,907 | 94.333–96.231% | 96.501% |
| 100 | Yes | 1,903 | 94.115–96.050% | 96.411% |
| 1,000 | No | 1,915 | 94.771–96.591% | 96.726% |
| 1,000 | Yes | 1,916 | 94.826–96.636% | 96.905% |

Under the exact fitted Gaussian origin distribution the four coverages
range from 95.509% to 95.617%. In the ideal Gaussian experiment,
deterministic quadrature estimates a 1.181% reduction in mean origin
width before any enlargement, with an activation rate of 4.25%.

## Why shrinking alone cannot clear T5

The replay of the original $\chi^2_1$ intervals reproduces all 100 cells
from the frozen inputs. Of these, 85 pass the minimum gate and 15 are
inconclusive. At $(h_a,h_b)=(4,4)$ with $N=100$ and a covariate, the
original interval includes the truth in 1,883 of 2,000 rows. Its exact
95% binomial interval is 93.030–95.138%. Passing the minimum gate at
this sample size requires at least 1,901 inclusions.

If an interval is a subset of the original in each row, every inclusion
under the new rule is also an inclusion under the original. The
Clopper–Pearson lower endpoint is increasing in the count at fixed
sample size. Thus no rule that only shrinks the original interval can
pass the frozen minimum gate. This conclusion is about the saved-data
decision rule. The 15 inconclusive cells do not establish population
undercoverage.

The larger square supplies an origin adjustment for a future interval
that extends the original interval on some inactive rows. Preserve
clipping on active rows and use an extension containing the original
interval elsewhere. Set a width budget and a rule for enlargement
before scoring such a candidate. The widths and inclusion rates away
from the origin still need verification. Exact fitted clipping also
has the [probability-scale rounding issue](fitted-model.md#deterministic-endpoint-checks).

## Replay

Run from the repository root. The scripts read the frozen inputs and
write no data.

```sh
report=docs/reports/phase8-gaussian-benchmark
python3 -B "$report/certify_local_weak.py" 27
work=$(mktemp -d)
c++ -std=c++17 -O2 -Wall -Wextra -Werror "$report/certify_local_compact.cpp" -o "$work/compact"
"$work/compact" 27
Rscript --vanilla "$report/check_local_widths.R" 27
Rscript --vanilla "$report/check_larger_origin.R"
```

Phase 8 remains NO-GO. I7, the package release, and pmed submission
remain on hold. No new simulations ran.
