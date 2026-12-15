---
name: probmed-math-review
description: "Method for adversarial review of probmed statistical specs, derivations and tests: independent re-derivation, numeric checks, oracle independence, Monte Carlo tolerances, positive controls, edge cases, and the ranked-findings report. Use for adversarial review, review the spec, check the math, derive or verify a formula, are these tests strong enough, or a second opinion on an estimand or sensitivity analysis in the probmed package."
---

# probmed math review

A spec that "looks right" is not reviewed. The reviewer re-derives, simulates, and tries to break it. Revision 1 of the #75 spec passed a read-through and still had an unstated coupling assumption, a false-crossing bug in a level-set formula, and a Monte Carlo oracle that reused the code under test; independent re-derivation found all of them.

## Method

1. **Give the reviewer the artifact, not your conclusion.** A reviewer handed a hypothesis tends to confirm it. State the file, the repo context, and the question only.
2. **Re-derive from the model definitions.** Every closed form, direction of monotonicity, range, root count and edge case, without reading the author's derivation first.
3. **Check numerically.** Dense grids, random parameter draws (hundreds), and direct simulation from structural parameters in a scratch directory. Compare to the closed form to stated precision.
4. **Attack edge cases.** Zero effects, sign flips, boundaries, tangency, leading coefficient zero, near-unit correlations, extreme tail levels (never form `1 - t` for a tiny `t`), numerical stability.
5. **Check the test plan.** Would the oracle catch a wrong implementation? An oracle that reuses the inversion under test cannot. Compute Monte Carlo standard errors (`sqrt(p(1-p)/n)`) and check each tolerance is neither flaky (a few SE) nor vacuous. Require positive controls: wrong variants that differ from the truth by a stated margin and must be rejected.
6. **Check consistency.** Labels against the manuscript and Definition 1 (`.pmed_core_simple()`), contradictions between sections, claims the review log says were resolved.

## Report format

Ranked findings, each with severity (blocker / major / minor) and evidence (a derivation line or a numeric result), then an explicit verdict: ready to implement, or not ready. No praise. A check that could not run is reported as unverified.

## Running two independent reviewers

Run a second reviewer in parallel with no shared context (for example one on a stronger model and one through the codex agent, instructed to run in the foreground and return the findings, not a "started" message). Compare the reports: agreement on a finding raises confidence; a finding raised by only one is verified by a numeric check before it is accepted.

## After the review

Apply every accepted finding to the spec in one pass, update the spec's review log with finding to resolution, and re-review when formulas changed materially. Record new numeric checks as tests; a derived property that only lives in a scratch script will be lost.
