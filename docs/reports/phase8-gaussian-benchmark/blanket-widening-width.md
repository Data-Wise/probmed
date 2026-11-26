# Width bound for blanket Phase 8 widening

The [saved coverage replay](frozen-widening-screen.md#minimum-cutoff-on-the-saved-lattice)
requires a cap of at least 4.2216551163 at $N=100$. Applying that cutoff
to every inactive row exceeds the 1% mean-width budget. In the limiting
cell ($h_a=h_b=4$, $N=100$, `cov=TRUE`), the mean candidate width is at
least 1.1926% larger than the mean baseline width. This lower bound
uses all 50 paired rows and the declared $10^{-7}$ absolute allowance
on each archived probability endpoint. All 50 rows are inactive.

## Derivation

Use the [normalized profile and target](saved-widening-feasibility.md#paired-width-reconstruction)
with variance ratios $r_m,r_y$, slopes $u,v$, and fitted magnitudes
$x,y$. Let $c_0=\chi^2_{1,.95}$ and $c>c_0$. The compact baseline
sublevel set attains both extrema of the canonical probit target $t$.
At either extremum keep $v,r_m,r_y$ fixed and shift $u$ by
$\sqrt{r_m}(\sqrt c-\sqrt{c_0})$ in the direction that moves $t$ outward.
The square root of the profile loss increases by at most
$\sqrt c-\sqrt{c_0}$ by the triangle inequality applied to the single
changed residual term and the square root of the unchanged loss.
The shifted point is therefore feasible at $c$.

Write $f(r)=\log r+1/r-1$. On the baseline sublevel set, $N f(r)\le c_0$
implies $a\le r\le b$ for $a=0.75$ and $b=1.35$ at $N=100$. Each squared
slope displacement is at most the maximum of $r(c_0-N f(r))$ over
$r>0$. Differentiating gives the maximum $N\operatorname{expm1}(c_0/N)$
at $r=\exp(c_0/N)$. With $d=\sqrt{N\operatorname{expm1}(c_0/N)}$,
write $v_-=\max(0,y-d)$ and $v_+=y+d$. Then $v_-\le |v|\le v_+$.
The outward change in each endpoint of $t$ is at least

$$
H=\frac{\sqrt a(\sqrt c-\sqrt{c_0})v_-}{\sqrt{2b(N+v_-^2)}},
\qquad
|t|\le T=\frac{(x+d)v_+}{\sqrt{2a(N+v_+^2)}}
\quad\text{on the baseline sublevel set.}
$$

Both bounds use monotonicity of $v/\sqrt{N+v^2}$ for $v\ge0$.
If the archived endpoints are $L,U$ with error $\epsilon$ per endpoint,
set $q_L=\Phi^{-1}(L+\epsilon)$ and $q_U=\Phi^{-1}(U-\epsilon)$.
The positive scale from $t$ to the probability probit is at least
$S=\max(0,-q_L,q_U)/T$, in either reflected orientation. Thus a lower
bound on the widened probability width is
$\Phi(q_U+SH)-\Phi(q_L-SH)$. The baseline width is at most
$U-L+2\epsilon$. Sum the bounds over the paired rows before dividing.

## Saved check

The calculation deliberately uses $c=4.22165$, rounded down from the
required cutoff, and $3.84146$ as an upper bound on $c_0$. It uses no
candidate endpoint solver. The lower width ratio also exceeds 1.01
with an endpoint allowance of $10^{-5}$ instead of $10^{-7}$.

```r
saved <- utils::read.csv("inst/sim/results/calibration/mbco_null/replications.csv.gz")
cell <- subset(saved, h_a == 4 & h_b == 4 & N == 100 & cov)
rows <- cell[cell$rep <= 50, ]
stopifnot(nrow(cell) == 2000L, identical(sort(rows$rep), 1:50),
          sort(cell$lr_true, partial = 1901)[1901] > 4.22165)
c0_upper <- 3.84146
a <- .75
b <- 1.35
f <- function(r) log(r) + 1 / r - 1
stopifnot(stats::qchisq(.95, 1) < c0_upper, all(100 * f(c(a, b)) > c0_upper))
x <- sqrt(rows$N * expm1(rows$lr_a0 / rows$N))
y <- sqrt(rows$N * expm1(rows$lr_b0 / rows$N))
stopifnot(all(y > .27))
d <- sqrt(rows$N * expm1(c0_upper / rows$N))
v_lower <- pmax(0, y - d)
v_upper <- y + d
shift <- sqrt(a) * (sqrt(4.22165) - sqrt(c0_upper)) * v_lower /
  sqrt(2 * b * (rows$N + v_lower^2))
target_bound <- (x + d) * v_upper / sqrt(2 * a * (rows$N + v_upper^2))
ratio <- function(epsilon) {
  lo <- stats::qnorm(rows$ci_lower + epsilon)
  hi <- stats::qnorm(rows$ci_upper - epsilon)
  scale_lower <- pmax(0, -lo, hi) / target_bound
  widened <- stats::pnorm(hi + scale_lower * shift) -
    stats::pnorm(lo - scale_lower * shift)
  sum(widened) / sum(rows$ci_upper - rows$ci_lower + 2 * epsilon)
}
lower_ratios <- vapply(c(1e-7, 1e-5), ratio, numeric(1))
stopifnot(all(lower_ratios > 1.01))
print(lower_ratios, digits = 10)
```

The result rules out a blanket cutoff increase in this profile LR
family under the paired-width budget. A selective rule has to recover
enough saved inclusions while widening fewer observations. The width
bound here does not decide whether such a rule exists. Phase 8 remains
NO-GO and no new simulations ran.
