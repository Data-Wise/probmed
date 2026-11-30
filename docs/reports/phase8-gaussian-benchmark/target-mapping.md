# P8-R1: Targetwise Gaussian mapping

**Disposition:** The target coordinate and its null contours are verified
under the fitted-model assumptions below. The ideal Gaussian profile-LR
cutoff is sharp target by target. This does not establish finite-sample
coverage or a cutoff lower bound for every restricted fitted-model parameter
set.

## Claim and assumptions

Assume independent homoskedastic Gaussian errors in the two single-mediator
regressions, common full-rank design, fixed column count, treatment contrast
`Delta != 0`, positive true residual variances `Vm0,Vy0`, and
`A_n/n -> d > 0`. The model target is

$$
p=\Phi\!\left(\frac{\Delta ab}{\sqrt{2(b^2V_m+V_y)}}\right),
\qquad 0<p<1.
$$

The target value fixes a composite null over paths and variance nuisance
parameters; it does not fix `a` or `b` separately. In the fitted model the
null is

$$
\mathcal N_p=\left\{(a,b,V_m,V_y):V_m,V_y>0,\quad
\Delta ab=\sqrt2\,\Phi^{-1}(p)\sqrt{b^2V_m+V_y}\right\}.
$$

For any proposed test of target `p`, the required coverage condition is
equivalently the uniform size bound
`sup_{eta in N_p} Pr_eta(reject p) <= 0.05`. In the canonical Gaussian
experiment, invert acceptance regions `A_theta` satisfying
`sup_{mu in H_theta} Pr_mu(X notin A_theta) <= 0.05`; the confidence set is
the set of `p` values whose tests do not reject. For profile LR ordering,
`A_theta={x: T_theta(x) <= c(theta)}`.

## Canonical coordinate derivation

Set

$$
s_a=\sqrt{V_{m0}/d},\qquad s_b=\sqrt{V_{y0}/V_{m0}},\qquad
u=\frac{\sqrt n\,a}{s_a},\quad
v=\frac{\sqrt n\,b}{s_b},\quad
w=v\sqrt{\frac{V_{y0}}{b^2V_m+V_y}}.
$$

Then, directly from the target definition,

$$
uw=\frac{nab}{s_as_b}\sqrt{\frac{V_{y0}}{b^2V_m+V_y}}
=\frac{n\sqrt{2V_{y0}}}{\Delta s_as_b}\,\Phi^{-1}(p)
=\frac{n\sqrt{2d}}{\Delta}\,\Phi^{-1}(p)
=:\theta_n(p),
$$

because `s_a s_b = sqrt(Vy0/d)`. The sign of `Delta` is retained in
`theta_n`; a negative contrast reverses which path-sign branches correspond
to `p > 0.5`. For each finite `p` strictly between zero and one, the canonical
null contour is

$$H_{\theta_n(p)}=\{(u,w):uw=\theta_n(p)\}.$$

When `p = 0.5`, `theta_n=0` and the contour is the union of both axes,
including their intersection. When `p != 0.5`, it consists of both signed
hyperbola branches. The null therefore includes both path-sign cases and all
admissible nuisance values; testing only one branch would not establish the
composite-null size bound.

The contour is exact in these transformed coordinates for fixed positive
variances. In profile likelihood, `Vm` and `Vy` vary over nuisance values,
and `w` depends on them. Consequently it is not an exact two-dimensional
Gaussian experiment at finite sample. On bounded local paths, `b=O(n^-1/2)`
and fitted variances are consistent, so `w-v=o_p(1)`. The fitted-model note
then derives the local Gaussian profile-LR limit. Its guarantee is
asymptotic under its stated common-design assumptions.

## Cutoff sharpness and its scope

In the ideal experiment `X ~ N_2(mu,I_2)`, the profile-LR statistic for a
fixed product target is

$$T_\theta(X)=\operatorname{dist}^2(X,H_\theta),\qquad
H_\theta=\{(x,y):xy=\theta\}.$$

The archived proof establishes

$$
\sup_{\mu\in H_\theta}\Pr_\mu\{T_\theta(X)>\chi^2_{1,.95}\}=0.05
\quad\text{for every }\theta\in\mathbb R.
$$

Sharpness follows from the strong-path sequence
`mu_m=(m,theta/m)`: under a common Gaussian-error coupling,
`T_theta(mu_m+Z) -> Z_2^2`. For any cutoff below `chi^2_{1,.95}`, this
limit has rejection probability greater than 0.05, so sufficiently large
`m` violates the uniform-size requirement. At `theta=0`, use `(m,0)`.
Thus a target-specific cutoff cannot lower the profile-LR cutoff anywhere
while retaining coverage uniformly over the full ideal null contour.

This is not an impossibility result for other test statistics or acceptance
regions. It also does not rule out a lower cutoff on a separately specified
restricted nuisance set; such a restriction would need its own coverage
proof and would narrow the claim. Nor does the ideal strong-path argument by
itself establish a finite-sample cutoff bound for the fitted model.

## Audit record

| Obligation | Result | Evidence |
|---|---|---|
| Algebraic target mapping | Passed | Substitution above; variance scale cancels to `n sqrt(2d)/Delta` |
| Signs and branches | Passed | `Delta` sign retained; both hyperbola branches and both null axes listed |
| Variance nuisance | Conditional | `w` varies with candidate variances; reduction to two-dimensional Gaussian is local/asymptotic |
| Uniform LR cutoff sharpness | Passed in ideal model | `proof.md`, including compact exact certificate and strong-path limit |
| Finite-sample fitted-model cutoff bound | Not established | Outside this claim's scope |

This was a self-review of `proof.md` and `fitted-model.md` in the current
checkout; no independent review, simulation, or numerical fit was run.

## Next

P8-R2 should inspect whether the frozen archive contains the statistic needed
for any changed acceptance ordering, then formalize the existing width and
coverage gates before a candidate is scored.
