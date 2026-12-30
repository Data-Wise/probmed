# Limits for parallel MBCO (#248): the method search of 2026-12-27

**Result:** no method was accepted, so #248 moved out of 0.10.0. No package code changed. The rule was: a limit off by more than 1e-4 of the interval width and marked `ok` rejects the method.

## The method

Branch and bound. A local solver proposes a limit. Ranges of the outcome paths, of the rise in the outcome sum of squares and, for P_med, of the variance term are then ruled out with a lower bound on the likelihood ratio, until no accepted value beyond the limit remains.
If that takes more than 1,000 ranges, or a check fails, the limit is withheld. It works for any number of mediators and different covariates per equation. Mediator residuals are independent, as in the package.

## The three rounds

| Version | Data sets judged | Wrong limits found by the attackers |
|---|---|---|
| 1 | 2,102 | a covariate or treatment with a huge offset; a mediator that is a combination of outcome covariates |
| 2 | 4,332 | a raw time stamp that `lm()` drops and the method kept; P_med rounded next to 1; checks too loose at levels of 2% and below |
| 3 | 4,632 | the two below |

The judges found no wrong limit in any round (16,464 `ok` limits for version 3). No reviewer found an error in the bound or its proof; every fault was in the arithmetic around it.
Version 3 withheld 0 (indirect effect) and 2 (P_med) of 2,000 limits on new ordinary data, and took about 0.1 s per interval.

## Open faults of version 3 (both reproduced)

1. **Chain of near-copies.** Four covariates, each almost a copy of the one before. `lm()` keeps all of them, but the condition number of the centered, scaled design is 5e15 to 4e16 in the four wrong cases, and the QR of `.reduce()` gives a wrong residual sum of squares for X (25.8 for 6.4).
   Limits are off by up to 16% of the width. The comparison with `lm()` cannot see it, because both share the error. **0.9.0 has the same fault:** `pmed(method = "mbco")` gives the same wrong P_med interval, without a warning. At this extreme the `lm()` fit itself is off, so every method is affected. The default `"parametric_bootstrap"` fails much earlier, for another reason: its draws lose accuracy (`tasks/plan-release-0.11.0.md`, piece C).
   About 313,000 random chains gave no wrong `ok` limit, but only about 645 of them gave a limit.
2. **P_med below about 1e-308.** Such numbers have a fixed spacing, so the test for limits that a double cannot hold does not work. Off by up to 85% of the width; needs a contrast of about 109 SD or more.

## For a next attempt

- Withhold when the condition number of the design is too large, with a threshold set by tests, or reduce the data in higher precision. Use the fixed spacing 2^-1074 in the test of fault 2. Both are untested as repairs.
- `eigen()` and `.inner_min()` fail on overflow; the search should keep its last valid bound instead of withholding.
- P_med with mediator residuals correlated at .95 or more is withheld in 4% to 10% of data sets.
- At levels of about .5 and below the estimate can lie outside its interval, because it uses `lm()` variances and the limits use maximum likelihood variances.
- Tests of limits alone do not protect such code: the local solver is right even when the proof is broken. Needed are a test that a known accepted point is never ruled out, a high-precision check of the bound with narrow ranges, and one test per output guard.
- The next review should start from fresh data checks on the arithmetic, not on the search.

Code, references, review reports and scripts are in `_agents_workspace/mbco-parallel-248/` (not in git): `m0/v3/method3.R`, `m0/v3/attack-data/repro_wrong.R`, `m0/reference/`.

## Version 4 (2026-12-29 and 30): accepted by the author after repairs

By the strict rule version 4 failed: Codex found six wrong `ok` limits (outcome in units near 1e-162), and Neon a gap in the rounding allowance of the bound. The first repair failed too, with seven (treatment in units near 1e±308). The final version, `m0/v4/method4e.R`, gives no limit when a variable or the contrast is outside 1e-60 to 1e60.
Codex passed it (516 limits, largest error 4e-6 of the width). The judge found 0 wrong among 71,798 limits of the version without that last rule, which can only withhold and touches none of the judge's data.
Both open faults of version 3 are closed: about 10,000 near-copy chains gave no `ok` limit, and tiny P_med values none that was wrong. The author accepted it on 2026-12-30. Next: `tasks/SPEC-parallel-mbco-limits-2026-12-30.md`.
