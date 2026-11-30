# Local calibration of the fitted Gaussian profile LR

## Result and scope

Consider independent homoskedastic Gaussian errors in the single-mediator
models

$$
M=W_n\alpha+\varepsilon_m,\qquad
Y=W_n\gamma+bM+\varepsilon_y.
$$

Condition on a full-rank design \(W_n\) of fixed column count \(q\) with
treatment \(x\) and the same controls in both equations. Write \(a\) for
the treatment coefficient in \(\alpha\). Fix positive true residual
variances \(V_{m0},V_{y0}\) and a treatment contrast \(\Delta\ne0\).
Let \(A_n\) be the squared norm of treatment residualized on the other
columns of \(W_n\), and assume \(A_n/n\to d>0\).

The modeled probability is

$$
p=\Phi\!\left(\frac{\Delta ab}{\sqrt{2(b^2V_m+V_y)}}\right).
$$

Write \(L_n(p)\) for twice the difference between the unrestricted and
globally constrained maximized log likelihoods. For any fixed compact
path region \(K\subset\mathbb R^2\),

$$
\limsup_{n\to\infty}\sup_{(\sqrt n\,a,\sqrt n\,b)\in K}
\Pr\!\left[L_n(p_{\rm true})>\chi^2_{1,.95}\mid W_n\right]\le .05.
$$

Consequently the exact inversion has asymptotic coverage of at least
95% over such regions, with coverage tending to 99.75% at \(a=b=0\).
The model permits common covariate adjustment and fits both residual
variances. This argument concerns exact likelihood maximization and
inversion. The package uses numerical profiling and an endpoint scan.
[Gaussian benchmark](proof.md) · [Profile code](../../../R/compute-mbco-verified.R)

## Profile likelihood and Gaussian coordinates

Let \(B_n=\|(I-P_{W_n})M\|^2\), and write \(\widehat V_m,\widehat V_y\)
for the unrestricted residual sums of squares divided by \(n\). After
profiling the linear nuisance coefficients, twice the log-likelihood
loss at \((a,b,V_m,V_y)\) is exactly

$$
D_n=\sum_{j=m,y} n\left\{\log(V_j/\widehat V_j)
       +\widehat V_j/V_j-1\right\}
   +\frac{A_n(a-\widehat a)^2}{V_m}
   +\frac{B_n(b-\widehat b)^2}{V_y}.
$$

This follows by completing the square in each residual sum of squares.
In the mediator regression, \(B_n=n\widehat V_m\) and
\(B_n/V_{m0}\sim\chi^2_{n-q}\). In the outcome regression, the standardized
\(b\) error
\(Z_b=\sqrt{B_n}(\widehat b-b)/\sqrt{V_{y0}}\) is standard normal
conditional on \(M,W_n\). Its conditional law is constant, so \(Z_b\)
is independent of the mediator sample conditional on \(W_n\). The
standardized \(a\) error is standard normal by fixed-design Gaussian
regression. Both ML variance estimates are root-\(n\) consistent, by
the residual chi-square laws with \(n-q\) and \(n-q-1\) degrees of freedom.
[Profile setup](../../../R/compute-mbco.R)

Set \(s_a=\sqrt{V_{m0}/d}\), \(s_b=\sqrt{V_{y0}/V_{m0}}\), and define

$$
u=\sqrt n\,a/s_a,\quad v=\sqrt n\,b/s_b,\quad
w=v\sqrt{\frac{V_{y0}}{b^2V_m+V_y}}.
$$

In \((u,w)\) the constraint at a target \(p_n\) is exactly

$$
uw=\theta_n=\frac{n\sqrt{2V_{y0}}\,\Phi^{-1}(p_n)}
                   {\Delta s_a s_b}.
$$

For bounded \(w\) and variances near their positive true values, the
inverse is \(b=t\sqrt{V_y}/\sqrt{V_{y0}-t^2 V_m}\), where
\(t=s_b w/\sqrt n\). This inverse also works for \(w=0\). Thus both
branches at every nonzero target and both axes at the zero target are
represented by the exact constraint.

## Transfer of the size bound

Let \(\lambda_j=\sqrt n(V_j/\widehat V_j-1)\) and
\((\widehat u,\widehat v)=(\sqrt n\,\widehat a/s_a,
\sqrt n\,\widehat b/s_b)\). On bounded sets in \((u,w,\lambda)\),
\(w-v=o_p(1)\) uniformly because the fitted variances are consistent
and \(b^2=O(n^{-1})\). Expansion of the variance losses and
\(A_n/n\to d,\ B_n/n\to V_{m0}\) give

$$
D_n=(u-\widehat u)^2+(w-\widehat v)^2
       +\tfrac12(\lambda_m^2+\lambda_y^2)+o_p(1)
$$

uniformly on these sets. The expansion uses
\(\log r+r^{-1}-1=(r-1)^2/2+O(|r-1|^3)\) near \(r=1\).

At \(p_n=p_{\rm true}\), the true parameter satisfies the constraint
and has \(D_n=O_p(1)\) uniformly on the stated local regions. Each
term of \(D_n\) is nonnegative. The variance loss is zero only at
\(r=1\) and diverges at both ends of \(r>0\). Thus points with
bounded loss have \(V_j/\widehat V_j=1+O_p(n^{-1/2})\).
The path losses then bound both standardized path coordinates in
probability. It follows that constrained near minimizers may be
localized to bounded \((u,w,\lambda)\) sets with arbitrarily high
probability. The quadratic expansion and the exact constraint give
a lower bound by the squared distance to \(H_{\theta_n}=\{uw=\theta_n\}\)
up to \(o_p(1)\).

For the upper bound, choose the closest point of \(H_{\theta_n}\) to
\((\widehat u,\widehat v)\). It is bounded in probability since
the true standardized point is feasible and bounded. At the closest
point set \(V_j=\widehat V_j\), and use the inverse map to produce
a feasible \((a,b)\). With \(\lambda_j=0\) the loss achieves the
squared distance up to \(o_p(1)\). Thus

$$
L_n(p_{\rm true})=
\operatorname{dist}^2((\widehat u,\widehat v),H_{\theta_n})+o_p(1).
$$

The estimates equal \((u_{\rm true},w_{\rm true})+Z+o_p(1)\)
with \(Z\sim N_2(0,I)\) by the regression representation above.
These probability bounds are uniform over bounded true local
paths. For example, \(B_n/n\), the two standardized errors, and
the two ML variance ratios have laws independent of \(a,b\) under
the common design. Also \(v_{\rm true}-w_{\rm true}=O(n^{-1})\)
uniformly in that region. Distance to a fixed closed set is
1-Lipschitz in the observation. So the same LR approximation holds
with \((\widehat u,\widehat v)\) replaced by the Gaussian observation.

For the rejection probability, along any subsequence the bounded
true Gaussian means have a convergent subsequence, and so do their
product targets. The distances are continuous in the observation
and target. For the target coordinate, a limit of bounded closest
points is feasible at the limit target. Conversely, a point
\((s,t)\) of the limit curve with \(s\ne0\) is approximated by
\((s,\theta_n/s)\), and there is a symmetric construction when
\(t\ne0\). At the origin use
\((\sqrt{|\theta_n|},\operatorname{sgn}(\theta_n)\sqrt{|\theta_n|})\).
This supplies both distance bounds, including when the target
approaches zero.

There is no mass at the positive critical distance. For a nonzero
target, points at that distance lie on the fixed-radius normal
offsets of the smooth hyperbola branches. These curves have
Lebesgue measure zero. At target zero the level set lies on lines
parallel to the axes. The Gaussian benchmark therefore bounds
the limiting rejection by 0.05 along every such subsequence,
which proves the uniform bound. At the double null the limiting
statistic is the smaller of two independent squared standard
normals. This gives limiting rejection \(0.05^2\).

## Fitted one-sided adjustment

Use the original 95% profile interval and the same $b_0=0.21$ and $\ell$
as in the [Gaussian screen](local-adjustment.md#gentler-adjustment-by-one-sided-truncation).
Compute the signed estimates with ML standard errors,

$$
X_{a,n}=\widehat a\sqrt{A_n/\widehat V_m},\qquad
X_{b,n}=\widehat b\sqrt{B_n/\widehat V_y}.
$$

Activate when both magnitudes lie in $(\ell,b_0]$. Compute $\widehat q$,
the probit of $\widehat p$, directly from the fitted parameters. On
activation use the signed probit cut

$$
q_{\rm cut}=\widehat q(1-\ell/|X_{a,n}|)(1-\ell/|X_{b,n}|).
$$

For $q_{\rm cut}>0$ replace the lower endpoint with $\Phi(q_{\rm cut})$.
For $q_{\rm cut}<0$ replace the upper endpoint. The sign of $\widehat q$
accounts for the treatment contrast. Outside activation retain the
original interval.

The exact LR confidence set is an interval. At fixed $(a,b)$, moving each
variance to its loss-minimizing value decreases the loss. These values
are $\widehat V_m+A_n(a-\widehat a)^2/n$ and
$\widehat V_y+B_n(b-\widehat b)^2/n$. At those values, the loss is the sum
of $n\log(1+A_n(a-\widehat a)^2/(n\widehat V_m))$ and
$n\log(1+B_n(b-\widehat b)^2/(n\widehat V_y))$. Moving the paths toward
their estimates while using those variances keeps the loss
nonincreasing. Thus every point in the compact LR sublevel set can
be connected to the free fit within that set. Its continuous $P_{\rm med}$
image is a compact interval. On activation the LR at $p=0.5$ is
$\min_j n\log(1+X_{j,n}^2/n)\le b_0^2$, below the cutoff. The cut is
strictly between $0.5$ and $\widehat p$, so clipping preserves a nonempty
interval containing the estimate.

### Asymptotic coverage with estimated variances

On bounded local path regions, the signed ML-standardized estimates
and the fitted probit cut converge to their ideal Gaussian counterparts.
Specifically, scaling the cut by $n\sqrt{2V_{y0}}/(\Delta s_as_b)$ gives
the observed product's sign times $(|X_1|-\ell)(|X_2|-\ell)$ in the limit
on activation. A negative contrast reverses the endpoint ordering
under this conversion. Activation boundaries have Gaussian probability
zero. Inside activation, the signed cut has no mass at a fixed product
target because the nonzero cut has level sets that are curves. Together
with the LR convergence above, this transfers the ideal bound uniformly
over bounded local path regions. Double-null coverage tends to 97%.

For stronger paths, consider sequences in a fixed compact set of raw
path coefficients with $\sqrt{n}\|(a_n,b_n)\|\to\infty$. Put
$\eta_n=(a_n,b_n,V_{m0},V_{y0})$ and use the chart
$\eta=\eta_n+\Sigma^{1/2}t/\sqrt n$, where

$$
\Sigma=\operatorname{diag}(V_{m0}/d,V_{y0}/V_{m0},2V_{m0}^2,2V_{y0}^2).
$$

The standardized free fit $\widehat t$ tends to $N_4(0,I_4)$.
Within each regression, the slope error and residual sum of squares
are independent. For the outcome regression their standardized joint
law is constant conditional on the mediator sample. The variance
chi-square laws and $A_n/n\to d$ then give the stated covariance.
The loss is $\|t-\widehat t\|^2+o_p(1)$ uniformly on bounded charts.
Bounded-loss points localize to such charts in probability by the
nonnegative loss terms and the $O_p(1)$ loss at the true fit.

For $g(\eta)=ab/\sqrt{b^2V_m+V_y}$, let
$s_n=\|\Sigma^{1/2}\nabla g(\eta_n)\|$ and $e_n$ be that normalized
gradient. On the fixed raw path compact set, the derivatives in $a$
and $b$ bound $s_n$ below by a positive constant times
$\|(a_n,b_n)\|$, and the Hessian is bounded near the positive true
variances. Hence $\sqrt n\{g(\eta)-g(\eta_n)\}/s_n=e_n^\top t+o(1)$
uniformly on bounded charts. This gives the squared distance to
$e_n^\top t=0$ as a lower bound on the loss up to $o_p(1)$. For the
upper bound, project $\widehat t$ onto that hyperplane and move a
vanishing distance to either side along $e_n$, by more than the uniform
Taylor remainder. Continuity gives an exactly feasible point between
them. The global LR is therefore $(e_n^\top\widehat t)^2+o_p(1)$ and
tends to $\chi^2_1$. Activation goes to zero because the maximum
magnitude of the two true standardized paths diverges and their
estimation errors are tight.

Every sequence in a fixed raw path compact set has a subsequence with
bounded local paths or a subsequence with diverging local norm. The two
arguments give uniform asymptotic coverage of at least 95% over each
such raw compact set, for fixed positive true variances and a fixed
nonzero contrast in the common-design model. The result concerns exact
likelihood inversion and asymptotic coverage.

### Exact finite-sample origin and saved-data gate

At the double null, $|X_{j,n}|$ has the law of $\sqrt{n/\nu_j}|T_{\nu_j}|$
with independent Student statistics and degrees of freedom $\nu_m=n-q$
and $\nu_y=n-q-1$. Exact origin coverage subtracts two disjoint rejection
probabilities from one. The first is the product of the two Student
tail probabilities beyond
$\sqrt{\nu_j\operatorname{expm1}(\chi^2_{1,.95}/n)}$. The second is
the product of the two absolute Student band probabilities with endpoints
$\ell\sqrt{\nu_j/n}$ and $b_0\sqrt{\nu_j/n}$. At both frozen sample sizes,
with and without one common covariate, the exact model coverage exceeds
97% slightly.

For the four saved origin cells, reconstruct the ML-standardized
magnitudes as $\sqrt{n\operatorname{expm1}(\mathrm{LR}_j/n)}$. Signs are
unnecessary for truth inclusion at $p=0.5$. The saved $\mathrm{LR}_{\rm true}$
agrees with the smaller branch LR in all 8,000 origin rows. Each 95%
Clopper–Pearson interval straddles 97%, giving **INCONCLUSIVE** under
the frozen rule.

| Sample size | Covariate | Covered of 2,000 | Coverage | Exact model coverage | 95% upper bound |
|---:|:---:|---:|---:|---:|---:|
| 100 | No | 1,942 | 97.10% | 97.0450% | 97.79% |
| 100 | Yes | 1,935 | 96.75% | 97.0586% | 97.48% |
| 1,000 | No | 1,944 | 97.20% | 97.0047% | 97.88% |
| 1,000 | Yes | 1,942 | 97.10% | 97.0063% | 97.79% |

Excluding the null for every observation in the full square gives the
same four acceptance counts. Those outside-square
acceptance counts are lower bounds for any rule that agrees with the
baseline outside the square. The upper Clopper–Pearson limit increases
with the acceptance count. Thus changes confined to this square cannot
clear the frozen origin gate. A future candidate needs a different
activation region and its own coverage proof. Nonzero-target scoring
would also require signed information that these branch LRs lack.

### Deterministic endpoint checks

The [replay](check_fitted_truncation.R) uses six orthogonal-design
fixtures with both signs, reversed contrast, common controls, and
either path stronger. It checks both sign profiles against an
independent parameterization of the constrained loss, using
deterministic multistart optimization. The largest branch LR discrepancy
is $5.27\times10^{-9}$. All six shipped probability-scale scans return
verified endpoints. Their largest discrepancy from the reference
roots is $2.70\times10^{-7}$ in local product units. On the local probit
scale, with a reference bracket, it is $1.94\times10^{-9}$. A deliberately
failed profile verifies that the scanner withholds endpoints.

A seventh fixture just inside the activation boundary returns a
positive cut of about $5.45\times10^{-22}$ in probit units. It rounds to
$0.5$ on the closed probability interval scale. A future implementation
must handle this rounding before reporting directional exclusion.
Phase 8 remains NO-GO.

Replay from the repository root with
`Rscript --vanilla docs/reports/phase8-gaussian-benchmark/check_fitted_truncation.R`.
The frozen input is `inst/sim/results/calibration/mbco_null/replications.csv.gz`
with SHA-256 `68afde94d6767b941dfc5397bb8c578d7ab47566352fe68061ba7792aa3a048c`.
No new simulations ran.
