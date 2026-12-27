# GRILL: probmed 0.9.0 plan (2026-12-26)

Target: the draft of `plan-release-0.9.0.md`. Answers by the author.

## Decisions

1. **The exact P_med becomes the default in 0.9.0;** simulation stays as an option that reproduces old results. This reverses the decision of 2026-12-22 ("the default stays simulate"),
   because S1 showed default P_med intervals 1.2 to 1.6 times too wide at N = 1000 when there is an effect.
2. **Two values, `evaluator = "exact"` (default) and `"simulate"`.** `"auto"` and `"closed_form"` are dropped, since every model has an exact P_med. Condition: the formula for a binary mediator
   with a Gaussian outcome (already used for the true values in `scripts/coverage-nie/design.R`; the old plan had missed it; checked against simulation in 8 models) passes its own independent review in D0.
3. **S2 runs the exact method only, 24 cells, on the datasets of S1:** designs 1 and 4 (Gaussian outcome) at N = 50, 250 and 1000, and design 4 with a = 0 at N = 250 and 1000, for the three
   bootstraps. Simulated results come from S1's saved per-dataset files. Binary outcomes need no run: the exact P_med interval is (NIE limits + 1) / 2, so S1's NIE coverage applies.
4. **`n_sim` supplied without `evaluator`: run exact and show one message** that `n_sim` is unused and that `evaluator = "simulate"` gives the old results. Old scripts keep running.
5. **0.9.0 holds the exact P_med and the leftover integer fix, nothing else.** The plot (#195), ordinal and count outcomes (#193) and the parallel MBCO limits (#248) are planned separately.
6. **Manuscript parity checks both evaluators and the sensitivity numbers.** `"simulate"` must reproduce the paper; new rows show the exact values beside it; new accuracy rows check the sensitivity
   numbers of the paper's Imagery figure. The paper stays as it is (it says that it simulated, with probmed 0.4.1 and 0.4.2). Measured 2026-12-26: at two decimals only the classroom range changes under exact,
   0.62 to 0.73 becoming 0.62 to 0.74 (classroom 7: .7344 simulated, .7356 exact). probmed's `pmed_probability_sensitivity()` already gives the paper's .4034, .7788 and crossing at .4220.
7. **The sensitivity plots move to medfit's `SensitivityPlotData` in a release of their own, after CRAN has a medfit with the class** (GitHub has it since medfit 0.28.0, 2026-12-26; CRAN has 0.21.3). The plot
   for `PmedResult` (#195) can join that release. Today's base plots stay until then.
8. **S2 gets 18 more no-effect cells** (after the Codex review): design 1 with a = 0, and designs 1 and 4 with b = 0, at N = 250 and 1000, three bootstraps. 42 cells in all; this extends decision 3.
   Both paths 0 stays with #47.

## What follows for the plan

- D0 rewrites SPEC-190: the default, the two values, the formula for a binary mediator with a Gaussian outcome, the `n_sim` message, S2.
- "Default results are identical to 0.8.0" no longer holds as an acceptance test. It becomes: `evaluator = "simulate"` is identical to 0.8.0, and every exact draw equals an independent oracle.
- The manuscript's published numbers were simulated, so `scripts/parity-manuscript.R` must ask for `evaluator = "simulate"`.
- #193 later needs a rule for outcomes without an exact formula; the argument must not promise that every future model is exact.

## Open questions

- None. Codex advised keeping simulation as the default for one more release; decision 1 stands, and the author sees S2 before the release.
