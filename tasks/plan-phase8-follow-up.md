# Phase 8 research plan for the MBCO interval

**Research started 2026-11-25. Phase 8 remains NO-GO.** Retain the χ²₁ interval
and `near_double_null`. T5 is closed. I7, package publishing, and pmed
submission remain on hold.

The goal is a less conservative 95% confidence interval for `P_med`
in the Gaussian single-mediator model near the double null. On the saved
lattice, the current rule includes the truth in 99.60–99.85% of origin
replications. No earlier prototype cleared both gates.
`MC21_t_05` was inconclusive and `MC21_t_all` is excluded from interval
evidence. Each candidate interval needs a test at every target value.
[Saved audit](../docs/reports/MBCO-NULL-T5-FEASIBILITY-2026-10-14.md#offline-prototype-scores-2026-11-23)

## 1. Verify the Gaussian benchmark

- [x] Archive the sharp 95% proof and exact-arithmetic certificate.
  Checked the large-mean geometry, compact-region certificate, and
  strong-path limit. Both certificate implementations reproduced the
  bound from a clean directory.
  [Proof and replay](../docs/reports/phase8-gaussian-benchmark/README.md)
- [x] Record the benchmark's scope. In the independent, unit-variance
  Gaussian shift experiment, the proof gives a worst-case rejection
  probability of 0.05 for the χ²₁ cutoff at every product target. Its
  inversion is the product image of a disk. At the origin it covers
  99.75%.

The benchmark is ready for the test-family comparison. Check the exact
95% statement against the literature before any novelty claim.

## 2. Develop a test family and check its inversion

- [x] Extend the fixed-target rule to the axes and both product signs.
  Prove the uniform 0.05 size bound for every target. Its inversion is
  a single interval when nonempty, with exact origin empty-set
  probability equal to its radial rejection budget.
- [x] Compare the rule to χ²₁ and χ²₂ by deterministic integration and
  derive its strong-path limit. Reaching 97% coverage at the ideal
  origin costs at least 2.978% empty inversions there and 24.41% wider
  intervals in the strong-path limit. [Proof and checks](../docs/reports/phase8-gaussian-benchmark/test-family.md)
- [x] Test disk shrinkage in the half-standard-error box. Every inner radius
  giving at most 97% origin coverage has coverage below 93.123% at the
  Gaussian mean pair $(0.5,0.5)$. At the 97% tuning, the zero-product test
  still meets the 95% requirement on both axes. [Counterexample and exact check](../docs/reports/phase8-gaussian-benchmark/local-adjustment.md)
- [x] Investigate whether the χ²₁ rule's local size slack can reduce
  origin coverage while keeping the inversion nonempty and preserving
  χ²₁ strong-path widths. Establish a uniform size bound and verify the
  inversion before moving a revised candidate to fitted-model work.

### Proof pass for the 0.21-standard-error square

Freeze the candidate for this pass. Use the χ²₁ radius outside
`[-0.21, 0.21]²` and the inner radius
$\Phi^{-1}(\Phi(0.21)-\sqrt{11/400}/2)$, about 0.000628 standard errors,
which gives exactly 97% origin coverage. The read-only check bounded
rejection by 3.724% for mean vectors of norm at most √2. It also checked
the axes and absolute products of at least 2.65. Deterministic spot
checks outside those regions are preliminary.

- [x] Replay the 0.21-square checks from the archived benchmark code.
  Verify the exact origin tuning, both axes, and the weak-path bound.
  For absolute products of at least 2.65, verify that the original disk
  cannot reach the target anywhere inside the adjustment square. Record
  the replay commands in the [local-adjustment note](../docs/reports/phase8-gaussian-benchmark/local-adjustment.md).
- [x] Close the unbounded part first. By symmetry, take `u ≥ v > 0` and
  `0 < uv < 2.65`. For `u ≥ 20`, check whether the rectangle
  `[1.7, 1.8] × [4.1, 4.2]` lies in the original acceptance tube and
  outside the two reference arcs from the Gaussian benchmark proof.
  Bound its Gaussian mass below and the adjustment square's mass above.
  A verified rectangle mass at least as large as the square's mass
  certifies 95% coverage in this entire tail.
- [x] Certify the bounded remainder with `u < 20` once the tail bound is
  established. Use deterministic integration to locate the tightest
  cases, then bound the extra accepted mass and the mass lost to the
  adjustment over parameter boxes. Use outward-rounded or exact bounds.
  The checkpoint is either a certificate covering every box or a
  verified mean pair with rejection above 5%. If any box stays
  unresolved, record it and stop this proof pass. A finite grid of
  pointwise passes leaves the coverage question open.
- [x] Check usefulness before regression
  transfer. Verify the inversion is connected and nonempty and preserves
  the original strong-path width limit. Compare widths and how often the
  adjustment activates at the origin and nearby means. The tuned disk
  is nearly a point inside the square. Bring that tradeoff to the author
  before choosing a candidate for fitted-model work in Section 3.

The tail proof and the 827-box exact certificate complete the uniform
95% coverage argument in the ideal Gaussian experiment. The interval
is nonempty and preserves strong-path widths. At the origin the
adjustment activates 2.767% of the time and reduces mean width by
about 1.59%. Whenever it activates, the adjusted width is below 0.01%
of the original width. See the [proof and replay](../docs/reports/phase8-gaussian-benchmark/local-adjustment.md#uniform-coverage-in-a-021-standard-error-square).

- [x] Screen a gentler adjustment. One-sided truncation to the observed
  product sign retains at least half the original width for every
  observation. It preserves at least 95% Gaussian coverage, exactly 97%
  at the double null, and the original strong-path width limit. The
  double-null mean width falls by about 0.75%. See the
  [candidate proof and checks](../docs/reports/phase8-gaussian-benchmark/local-adjustment.md#gentler-adjustment-by-one-sided-truncation).
- [x] Carry the one-sided rule forward as a fitted-model research
  candidate. Its width gain is modest and it makes a sign claim on
  activation. Check the origin gate before considering package work.

Phase 8 stays NO-GO pending a candidate that clears the frozen T5
gates and a review of fitted endpoints. No new simulations ran.

Advance when there is a full test family with a uniform size argument
and a practically useful gain over χ²₁. Define the gain before screening.
A better test of `P_med = 0.5` can be evaluated separately under
its own size and power criteria. It supplies a decision for one target.
[Miles and Chambaz](https://arxiv.org/html/2107.07575v4)

## 3. Connect the rule to the fitted mediation model

The [fitted-model note](../docs/reports/phase8-gaussian-benchmark/fitted-model.md#fitted-one-sided-adjustment)
transfers the one-sided adjustment to exact Gaussian profile inversion
with common controls and estimated variances. The 95% asymptotic bound
is uniform on fixed compact sets of raw path coefficients, including
sequences leaving bounded local path regions.

- [x] Derive the local `P_med` constraint with estimated
  residual variances and standardized path estimates. Compare the
  constrained and unconstrained profile likelihoods with their Gaussian
  approximations. State the uniformity domain and address both paths
  weak, either path stronger, and covariate adjustment.
- [x] Check inversion against both constrained likelihood branches, using
  deterministic fixtures. Record the treatment of fitting failures and
  endpoint accuracy. For a fitted-data claim, state the assumptions and
  whether the guarantee is asymptotic or finite sample.

The six profile fixtures pass. At the activation boundary a nonzero
probit cut can round to 0.5 on the closed probability scale. Numerical
representation of the cut remains open for any future implementation.

## 4. Check whether selective widening is feasible

- [x] Score the four frozen origin cells for the one-sided rule. All four
  are INCONCLUSIVE. Even excluding the null everywhere inside the 0.21
  square leaves the same coverage counts. The frozen origin gate rules
  out further changes confined to this square with the baseline outside.
- [x] Certify the 0.27-standard-error square with a 95.5% ideal origin
  target. The rule preserves uniform 95% Gaussian coverage, retains at
  least half the original width, and passes both gates in the four saved
  origin cells. If every active interval still excludes zero, including
  zero on every inactive origin row gives a largest upper bound of 96.905%.
- [x] Replay the 100 baseline cells. The minimum gate is inconclusive
  in 15 cells. Any rule that only shrinks the χ²₁ interval can only
  decrease the inclusion counts, so it cannot pass the minimum gate. The
  worst cell needs at least 18 net additional inclusions out of 2,000.
  [Certificate and saved-data replay](../docs/reports/phase8-gaussian-benchmark/larger-adjustment.md)

### 4.1 Check the saved inputs before choosing a rule

- [x] Verify the archive has 2,000 rows in each of 100 cells. It has
  truth and three likelihood ratios on each row, no signed path estimates,
  and both χ²₁ endpoints for replications 1–50 in each cell.
- [x] Map inputs and outcomes for a target-independent cutoff that can
  only increase on inactive rows. The saved LRs determine inclusion on
  those rows. All 44 cells with ambiguous active inclusions already
  pass the minimum gate on inactive baseline inclusions alone. The 15
  cells that need more inclusions have no ambiguous active rows.
- [x] Derive a numerical route to paired widths. The absolute standardized
  paths determine the canonical profile. Recover its probability-scale
  conversion from the saved baseline endpoint pair on each width row.
  Reflection leaves the width unchanged. This route uses the same 50
  pairs per cell and requires numerical error checks before scoring.
  [Saved-data feasibility](../docs/reports/phase8-gaussian-benchmark/saved-widening-feasibility.md)

### 4.2 Freeze one design and its width budget

- [x] Keep the 0.27 activation event and the clipped interval on active
  rows. On inactive rows, require a connected interval containing the
  χ²₁ interval. This preserves the ideal 95% coverage and half-width
  guarantees by set inclusion. Require the enlargement to vanish in the
  strong-path limit, for example by confining it to a bounded region of
  standardized estimates. State the fitted asymptotic scope and check
  inversion with estimated variances and common controls.
- [x] Use deterministic boundary fixtures at both signs and on both
  sides of the trigger. Verify that the authoritative endpoint
  representation excludes `P_med = 0.5` on every active row even when
  conversion to the probability scale rounds the cut to 0.5. Verify
  this property in scoring and in the representation intended for users.
  The 96.905% bound relies on it. Three additional inclusions beyond the
  worst-case inactive count in the tightest origin cell would breach
  the ceiling.
  [Rounding fixture](../docs/reports/phase8-gaussian-benchmark/fitted-model.md#deterministic-endpoint-checks)
- [x] Record one rule, its parameters, and the evidence and stopping
  criteria before opening any row-level recovery or width results.
  Specify the root checks and endpoint and scale error bounds for the
  paired widths. If these cannot support the width threshold, stop and
  document the smallest evidence request for author review.
  Apply the proposed research width budget to the 50 rows with saved
  baseline endpoints in each cell. Divide mean candidate width by mean
  χ²₁ width on the `P_med` scale. Require a ratio of at most 0.995 in each
  origin cell and at most 1.01 in each nonorigin cell. This reserves a
  small net width gain at the origin and limits the mean width cost elsewhere.
  Report the row count, the 95th percentile of paired width increases,
  and inversion failures separately. For uncertain or missing widths,
  use justified bounds or mark the criterion inconclusive.
  [Frozen widening design and deterministic checks](../docs/reports/phase8-gaussian-benchmark/frozen-widening-design.md)

### 4.3 Screen once and decide

- [ ] Implement and verify the frozen endpoint and scale enclosures.
  Check the numerical branches on fixed fixtures before replaying the
  50 saved pairs per cell. A convergence flag alone cannot verify a
  width comparison.
- [ ] Replay the single frozen rule. Require the pointwise exact 95%
  Clopper–Pearson lower bound to reach 0.94 in all 100 cells and the
  upper bound to stay at or below 0.97 in the four origin cells. For
  uncertain inclusions, use the low count to verify the lower bound and
  the high count to verify the upper bound. Report recovered and lost
  inclusions as ranges where needed, and give origin counts, paired
  widths, and inversion failures.
  [Frozen scoring specification](../docs/specs/SPEC-2026-10-15-t5-prototype-audit.md)
- [ ] Stop the widening screen if any gate or width criterion fails or
  cannot be verified. Keep Phase 8 at NO-GO and record the limiting cell
  or missing evidence. A pass is a saved-lattice screen for a rule
  developed after the baseline results were known. Bring it to the
  author with the proof, numerical checks, and a proposal for independent
  confirmation before any GO decision. New simulations, a package API
  change, and manuscript work each require separate authorization.
