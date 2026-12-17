# ADR-005 Numerical conventions

## Status

Proposed 2026-12-16. Not accepted: the author has not decided. Nothing here changes `R/`, a test or CI, and nothing authorizes a release, a CRAN submission or a manuscript submission.

## Date

2026-12-16

## Context

medfit's `planning/specs/ADR-numerical-conventions-2026-12.md` (itself Proposed, 2026-12-15, read-only from this repo) collects eleven numerical decisions, N-1 to N-11, from medfit incidents. It tags N-1, N-4, N-6 and N-10 as MediationVerse scope, meaning probmed, RMediation and medsim also adopt them, and offers N-7 to the siblings. probmed has no numerical ADR of its own, and `docs/decisions/` holds ADR-001 to ADR-004 only.

A read-only grep of `R/` at `origin/dev` `a7d754b` and the 2026-12-16 parity review of the manuscript values found:

- No `det()` or `prod()` in `R/`.
- No parallelism in `R/`; the manuscript and simulation scripts parallelize outside the package.
- Fixed absolute tolerances in the MBCO code (listed under "Open items").
- The Imagery plugin value 0.67980 is reproducible under seed 2024 but differs from its closed form 0.67903 by about 0.0008 (Monte Carlo SE about 0.005). The MBCO baseline in the manuscript's notes is probmed's own 0.4.0 output, which differs from the independent script by 5e-6 and 8e-6. "Matches" therefore meant "reproducible", not "accurate".

## Decisions

1. **Log scale (medfit N-1).** A product, ratio or likelihood factor over many terms, or over terms spanning many orders of magnitude, is formed as a sum of logs and compared on the log scale. A log determinant comes from a Cholesky factor, never `det()`. Use `log1p` and `expm1` near zero. Check: in a diff that touches `R/`, grep for `det(` and `prod(` and read every hit over probabilities, counts or likelihood terms. Evidence: none; this is a convention, and `R/` currently has no such calls.
2. **Centered coordinates (medfit N-4).** No reported number depends on extended-precision accumulation, and a quantity invariant to location is formed in centered coordinates. Gaussian covariates cancel exactly in the core, so the rule binds the binary and standardization paths. No test pins behavior at large mean/SD today.
3. **Seed independent of workers (medfit N-6).** A seed gives the same result for any number of workers. The package has no parallel path; the rule binds any future one. `pmed()` with a seed resets and advances the caller's RNG on purpose (as medfit's ADR notes); that stays documented behavior.
4. **Derived tolerances (medfit N-7, offered to the siblings).** A tolerance in a test or a gate is derived from the measured error of its reference, fixed before the comparison, and bracketed by a planted defect that must fail. A parity claim states what it proves: reproducibility under a fixed seed, accuracy against an independent oracle, or both.

Decisions not adopted: N-2, N-3, N-5, N-8, N-9 and N-11 are medfit-specific (floors in its solver, its acceptance gate, its counts, its BLAS gates, its frozen fixtures, its cancellation cutoffs). N-10 (locale) is not examined here.

## Consequences

- Review of a change touching `R/` gains the grep in decision 1 and the claim check in decision 4.
- No code or test changes follow from accepting this ADR on its own; each would be a separate, reviewed change.

## Open items (inventory, not decisions)

Fixed absolute tolerances in the MBCO code, each to be derived from measured error or kept with a stated reason (decision 4):

- `R/compute-mbco-verified.R`: `|pnorm(actual) - pnorm(qstar)| <= 1e-8` and `ll <= ll_free + 1e-6` (line 88 to 89); `tol <- min(1e-9, step / 1e6)` (121); `|f.root| > 1e-5` (124); `max(10 * tol, 1e-7)` (126); `ftol_rel = 1e-12`, `xtol_rel = 1e-10` (30 to 33).
- `R/compute-mbco.R`: `-nll(o$par) <= ll_free + 1e-6` (114); the `1e-5` clamp on `ps` (152); the `c(1e-4, 1 - 1e-4)` scan domain (160).
- `R/compute-parallel-mbco.R`: `ftol_rel = 1e-8` and the `1e-6 * max(1, |best|)` continuation threshold (#164).

Also open: a test that pins behavior at large mean/SD for the binary standardization path (decision 2), and a plain-language statement in the manuscript notes of which parity claims are reproducibility and which are accuracy (decision 4).

## Review record

Not yet reviewed. The medfit ADR it draws on is itself Proposed.
