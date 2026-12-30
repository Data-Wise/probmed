# Derivation: limits of the parallel MBCO intervals (#248)

Code: `R/mbco-parallel-limits.R`. Script names below refer to the author's workspace, `_agents_workspace/mbco-parallel-248/m0/` (not in git).

## 1. The model in the code (read from the code)

- **The mediator residuals are independent in the likelihood.** `.mbco_parallel_ll()` adds one Gaussian log-likelihood per mediator equation and one for the outcome, and P_med uses `sum(b^2 * Vm)`.  So different covariates per equation are not a seemingly unrelated regression: every equation has its own projection, and the closed forms stay.
- Mediator equation j: intercept, treatment, its own covariates. Outcome: intercept, treatment, all mediators, its covariates. Parallel models have no X:M term, so there is no held level.
- (1) `sum(a_j b_j)`. The package reports it **without** the contrast (`ie_est <- s_hat`). The natural indirect effect is this times the contrast.
- (2) P_med = Phi( delta * sum(a_j b_j) / sqrt(2 * (sum(b_j^2 Vm_j) + Vy)) ), delta = x_value - x_ref.
- The variances in the likelihood ratio (LR) are maximum likelihood. The package's point estimate uses the `lm` variances, so it is not the center of the P_med interval. This is unchanged.

## 2. Reduced form

Divide each residual by the root of its residual sum of squares. Let S_j be the sum of squares of the treatment after the covariates of equation j, d_j = sqrt(S_j)(a_j - ahat_j), b = bhat + W v with |v|^2 the increase of the outcome sum of squares, l_j and l_y the log variance ratios, L = crit / n. Then

    LR/n = sum_j [ l_j + e^(-l_j)(1 + d_j^2) - 1 ] + l_y + e^(-l_y)(1 + |v|^2) - 1        every term >= 0
    N = sum_j a_j b_j ,   u = sum_j b_j^2 e^(l_j) + e^(l_y) ,   value = N (IE)  or  N / sqrt(u) (P_med)

A limit is the maximum of `value` over {LR/n <= L}; the lower limit is minus the maximum for -a. The set is closed and bounded, and it is connected (LR rises along rays from the estimate after the variances are profiled), so both quantities have an interval as their accepted set. The two maxima describe it completely.

## 3. The certificate

To prove "no accepted point has value >= t", show LR/n > L for every point with N - t D >= 0, where D = 1 (IE) or sqrt(u) (P_med). The space is cut into cells: ranges for each b_j, for q = |v|^2 and for u. The first cell contains the whole accepted set: q <= e^L - 1, |b_j - bhat_j| <= |W_j| sqrt(e^L - 1), and every variance ratio lies between the two roots of l + e^(-l) - 1 = L.

**3.1 Weak duality.** For any nu >= 0, and any nonnegative multipliers of the inequalities that define the cell, every point of the cell with value >= t satisfies

    LR/n >= LR/n - nu (N - t D) + sum rho_j (b_j - lo_j)(b_j - hi_j) + s1 (q - q1) + s0 (q0 - q) + w1 (u - u1) + w0 (u0 - u)

because each added term is <= 0 there. The minimum of the right side is a valid lower bound **whatever the multipliers are**.

**3.2 sqrt(u).** For t >= 0, sqrt(u) is at least its secant on [u0, u1]. For t < 0, sqrt(u) is at most any tangent, so t sqrt(u) is at least t times the tangent. Either way t D >= t (e0 + kappa u).

**3.3 Closed forms.** With c = nu t kappa + w1 - w0, the minimum over d_j is explicit and leaves, for each mediator, min over l of [ l + e^(-l) - 1 + g_j b_j^2 e^l ] with g_j = c - nu^2 / (4 S_j), and for the outcome min over l of [ l + (1 + q) e^(-l) - 1 + c e^l ]. For fixed l both are linear in p_j = b_j^2 and in q. A minimum of linear functions is **concave**, so each is at least its secant on the cell. What is left is one quadratic function of v; if its matrix is positive definite, its minimum is explicit. That is the bound. If the matrix is not positive definite the bound is minus infinity and other multipliers are used. (nu = 0 always works.)

**3.4 Small samples.** For fixed l the minimum over d_j ignores d_j^2 <= e^l (1 + L - l) - 1, which every accepted point satisfies. With small n and high levels the minimum over l can then run to the largest variance, and no cutting helps: such limits are withheld. A refinement with a second line for large l was derived in an earlier version; the code does not have it.

**3.5 Convergence (a heuristic, not a proof).** The gaps (secants, tangent, cell multipliers) are of second order in the cell widths, so cells do not pile up at the optimum as with interval or Lipschitz bounds. For the IE with moderate n the problem is nearly a quadratic maximized over one ellipsoid, for which this dual is exact. That is why 1 to 50 cells are often enough.
A gap can stay for P_med with t < 0 (the constraint is then not convex in l) or with very small n. This costs a withheld limit, not a wrong one (up to rounding, section 5).

## 4. Algorithm

1. A local solver (SLSQP) proposes a point. It is pulled back on its ray until LR <= crit, so the value is attained by an accepted point.
2. Target t = value + 1e-5 (value - estimate). Cells with bound > L are dropped. The cell with the smallest bound is cut where its secants lose most. The multipliers are improved by Newton steps (the bound is concave in them); this affects speed only.
3. If the relaxed solution of a cell, pulled back to LR <= crit, has a larger value, it is polished and becomes the new proposal. Cells dropped earlier stay dropped, since t only rises.
4. No cells left: the limit is proved. Work limit reached (3,000 cells, a count, so the result does not depend on the speed of the computer; the cut under way is finished): the limit is withheld, and with it the pair.
5. The LR of the reported point is recomputed from the residual vectors of the data and must be within 1e-5 of the cutoff, relative to it.

There are no random or multiple starts. A bad proposal costs time or a withheld limit; it cannot give a wrong limit (up to rounding, section 5).

## 5. What is proved and what is not

- Proved, in exact arithmetic: with status `ok`, the reported limit is attained by an accepted point, and no accepted point lies more than 1e-5 of the distance between estimate and limit beyond it. For P_med the error is mapped through Phi and must be at most 1e-4 of the width of the interval.
- Rounding is allowed for, not proved: the code uses double precision, not interval arithmetic. Cells are kept in b - bhat, so that large cell multipliers do not cancel.
  100 machine epsilons times the size of all added terms is subtracted from every bound, and the minimum of the quadratic is corrected for the size of its computed gradient.
  This mattered: the first version, written in b itself, dropped 742 of 3,840 test cells that held an accepted point (`prunetest.R`). The present version drops none.
- Not proved: that the search always ends.

- The fit itself: limits are withheld when the estimated rounding error of a least-squares fit exceeds 1e-5 standard errors, and when a variable or the contrast is outside 1e-60 to 1e60. All variables are first scaled by powers of 2, which is exact.
- The accepted set is connected: with the variances profiled out the likelihood ratio is sum log(1 + d_j^2) + log(1 + |v|^2), which rises along rays from the estimate, and for fixed d and v it is convex in the log variances.

## 6. If the residual covariance were unrestricted

Not needed for the present code and not built. With the same covariates in every equation the reduced form would have one matrix-valued variance. With different covariates it is a seemingly unrelated regression, whose likelihood can have several local maxima even without a constraint, and P_med would need b' Sigma b in place of sum(b_j^2 Vm_j). That would be a change of the estimand and needs its own derivation.
