## 1. Attacks on the other proposals

**opus-correct**

- **Fatal.** A maintainer adds the required generic null test, calls `pmed_sensitivity()` at `b = 0`, and compares the result to the fit’s unrelaxed `P_med`. The test fails for correct code. `R/sensitivity.R` returns the indirect-to-total ratio at zero bias (F8). The reference value must come from each analysis’s own estimand.
- **Serious.** A maintainer corrects a `.designs` row in `R/sensitivity-registry.R`. A user then reloads a saved result from an earlier version and calls `sensitivity_ledger(x)`. The lookup gives the old computation today’s scientific description. A class check cannot establish which computation produced the saved result. The design needs immutable versioned IDs or metadata stored at creation.

**opus-min**

- **Fatal.** A release maintainer runs `scripts/make-cran-core.sh`, trusting catalog rows to travel with their source files. The script leaves `R/sensitivity-probability.R` in place, and `test-core-only.R` has no explicit check for `pmed_probability_sensitivity` (F4). Local ownership of rows leaves the CRAN exclusion gap open.
- **Serious.** A user filters `d <- incr_sensitivity(...)` with `d[d$delta > 0, ]` and passes the result to `sensitivity_label()`. Logical-row filtering drops the attribute carrying the lookup key (F2, F5). The label disappears after an ordinary operation on the returned data frame.

**opus-substrate**

- **Serious.** A user calls `incr_sensitivity()` and hands the returned data frame to a reporting helper that reads the proposed S7 fields. Neither reparented class is involved in that return path (F5). Validating the two S7 classes leaves the incremental result uncovered.
- **Serious.** An analyst stacks `tipping_points()` output for `gaussian_cross_world` and filters by parameter scale and target. The proposed columns cannot show which `rho_m` was held fixed on a `rho_y` slice. Two rows can agree on every comparison field while answering different scenario questions.

## 2. Attack on the consensus

All four agreed to expose the relaxed assumption, and all four treated bare A-numbers as usable keys. F3 makes that agreement unsafe. A catalog query for `A4` can return the ratio-bias analysis to a reader looking for positivity sensitivity. Use semantic keys for lookup and source-qualified references for display. Describe `b` as an additive numerator offset with the denominator held fixed. Its historical motivation does not establish which causal assumption the offset relaxes. For residual correlation, record the scoped A2 reference and both held A5 parts (F6).

## 3. Rulings

- **(a)** Store metadata on each S7 result. Attach incremental metadata to the returned frame and make the accessor fail clearly when it is missing.
- **(b)** Keep one help index with exact calls, supported models, and explicit coverage gaps. Use scoped assumption references.
- **(c)** Export `sensitivity_info()` only. Keep the existing functions as execution entry points.
- **(d)** Keep existing names and signatures. Lead help and print headings with the estimand.
- **(e)** Test public calls against analysis-specific baselines and metadata expectations. Verify exclusions on the regenerated CRAN core.

## 4. What I would steal

Take opus-min’s source-local ownership of analysis descriptors and opus-correct’s coverage check for the discovery index. Take opus-substrate’s idea of common tipping fields as a documentation convention, with the target, fixed coordinates, domain, and crossing status made explicit.

## 5. Concessions

F1 establishes that the S7 parent can provide an inherited computed property. My objection is its limited reach across the current return types. F2 also defeats my Round 1 claim that attaching metadata prevents incremental scale ambiguity. The attribute describes the original returned frame. Filtering can drop it, and other edits can leave a stale label attached. The accessor cannot certify a transformed frame. My hand-kept index needs a coverage check, and my Round 1 instruction to exclude the surface from `production` needs an explicit change to the generator and a check of its output (F4).