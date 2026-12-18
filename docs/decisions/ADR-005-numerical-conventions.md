# ADR-005 Numerical conventions

## Status

Proposed 2026-12-16, revised the same day after an adversarial review (see "Review record"). Not accepted: the author has not decided. Nothing here changes `R/`, a test or CI, and nothing authorizes a release, a CRAN submission or a manuscript submission.

## Date

2026-12-16

## Context

medfit's `planning/specs/ADR-numerical-conventions-2026-12.md` (itself Proposed, 2026-12-15; read-only from this repo) collects eleven numerical decisions, N-1 to N-11, from medfit incidents. It tags N-1, N-4, N-6 and N-10 as MediationVerse scope (probmed, RMediation and medsim also adopt them), tags the principles of N-2, N-3 and N-11 as MediationVerse with medfit-only numbers, and offers N-7 to the siblings. It names probmed in N-6. probmed has no numerical ADR of its own; `docs/decisions/` held ADR-001 to ADR-004.

A read-only grep of `R/` at `origin/dev` `a7d754b`, the 2026-12-16 parity review of the manuscript values and a second adversarial review found:

- No `det(`, `prod(`, `solve(` or `chol` in `R/`, and no parallelism in `R/` (the manuscript and simulation scripts parallelize outside the package).
- A seeded `pmed()` plugin resets and advances the caller's RNG. `method = "mbco"` leaves the caller's RNG untouched, and `.mbco_parallel_starts()` saves and restores it around its own `set.seed(20260611L)`.
- The Gaussian core is not exact at extreme location. `.pmed_plugin()` passes the outcome intercept and `c_prime * x_value` into the linear predictors and compares raw sums (`R/compute-core.R:66, 173-174`). On the Imagery data with seed 2024 and the outcome shifted by k: plugin 0.67980 at k = 0 and 1e12, 0.68015 at 1e14, 0.58555 at 1e16; an outcome intercept of 1e17 gives 0.49999 with every comparison a tie. Reproduced by the author's session and by the reviewer.
- The Imagery plugin value 0.67980 is reproducible under seed 2024 but differs from its closed form 0.67903 by about 0.0008 (Monte Carlo SE about 0.0047). The closed form also depends on the sigma convention: 0.679028 with the OLS residual SD, 0.679668 with the ML one.
- The manuscript notes' MBCO baseline came from the independent `code/mbco_pmed.R`; probmed's MBCO limits differ from it by 5.2e-6 and 8.1e-6 (`RENV-NOTES.md`). "Matches" in the parity check therefore meant "reproducible", not "accurate".
- Fixed absolute tolerances throughout (listed under "Open items").

## Decisions

1. **Log scale (medfit N-1).** A product, ratio or likelihood factor over many terms, or over terms spanning many orders of magnitude, is formed as a sum of logs and compared on the log scale. A log determinant comes from a Cholesky factor, never `det()`. Use `log1p` and `expm1` near zero. Check: in a diff touching `R/`, grep for `det(` and `prod(` and read every hit over probabilities, counts or likelihood terms. Evidence: none; `R/` has no such calls today.
2. **Centered coordinates (medfit N-4).** No reported number depends on extended-precision accumulation, and a quantity invariant to location is formed in centered coordinates. The Gaussian core does not yet meet this: covariates and intercepts cancel algebraically, not numerically, and the measured breakdown is at an outcome shift of about 1e14 (see Context). That is far beyond realistic data, so this ADR records it and does not require a fix; any fix is a separate reviewed change. No test pins behavior at large mean/SD for any path, and the binary standardization path has not been run at large shifts.
3. **Seed independent of workers, and RNG hygiene (medfit N-6).** A seed gives the same result for any number of workers; the package has no parallel path, so the rule binds any future one. Seeded `pmed()` resets and advances the caller's RNG on purpose and that stays documented behavior. Code that must not disturb the caller's RNG saves and restores `.Random.seed` (the MBCO start generator does; `method = "mbco"` does not touch it).
4. **Derived tolerances (medfit N-7, offered to the siblings).** A tolerance in a test or a gate is derived from the measured error of its reference, fixed before the comparison, and bracketed by a planted defect that must fail. A parity claim states what it proves: reproducibility under a fixed seed, accuracy against an independent oracle, or both, and names the sigma convention when it compares to a closed form.
5. **Floors, relative thresholds and cancellation (the principles of medfit N-2, N-3 and N-11).** A threshold on a scale-dependent quantity is relative to that quantity's own scale, a floor is expressed in the variable's natural unit, a solver status is not a certificate, and a statistic formed through cancellation is refused or returned `NA` below a documented cutoff. probmed has matching constructs that are inventoried below but not yet judged against this rule; the continuation threshold `1e-6 * max(1, |best|)` (#164) is the one that already follows it. medfit's numbers stay medfit-only.
6. **Locale (medfit N-10).** No result depends on locale collation. Checked read-only: every `sort()` and `order()` in `R/` operates on numbers, so nothing needs changing; a future character sort must use an explicit method.
7. **Conventions already in the repo that this ADR records:** common random numbers are re-centered on a control variate (`R/compute-model-bootstrap.R:20-22`; a CRN interval shifts otherwise), and an MBCO optimizer that reports convergence is not thereby optimal, so a profile is checked against a reference profile (`R/compute-parallel-mbco.R`, #163 and #164).

Not adopted: medfit N-5 (counts and overflow), N-8 (BLAS gates), N-9 (frozen optimizer fixtures) and the medfit-only numbers of N-2, N-3 and N-11. probmed has no BLAS gate, and the repo notes contain no BLAS reference.

## Alternatives considered

- **Adopt all eleven medfit decisions.** Rejected: five of them rest on medfit machinery probmed does not have (its solver floors, acceptance gate, count products, BLAS gates, frozen fixtures).
- **Point at medfit's ADR instead of writing one.** Rejected: that ADR is still Proposed and can change, and the extreme-shift and parity findings above are probmed's own.
- **Fix the Gaussian core now.** Not in this ADR: it changes `R/`, needs its own spec and oracle, and the breakdown is far beyond realistic data.
- **No ADR.** Rejected: the parity review showed "matches" is easy to over-read, and the tolerance inventory had no home.

## Consequences

- Review of a change touching `R/` gains the grep in decision 1 and the claim check in decision 4.
- No code or test changes follow from accepting this ADR alone; each follow-up is a separate reviewed change.

## Open items (inventory, not decisions)

Each to be derived from measured error, made relative, or kept with a stated reason.

- Gaussian core at extreme location (decision 2): `R/compute-core.R:66, 173-174`. Decide whether to center, and add a test that pins behavior at large mean/SD for both the Gaussian and binary paths.
- MBCO: `R/compute-mbco-verified.R:30-33` (`ftol_rel = 1e-12`, `xtol_rel = 1e-10`), `:88-89` (`1e-8`, `1e-6`), `:121` (`min(1e-9, step / 1e6)`), `:124` (`1e-5`), `:126` (`max(10 * tol, 1e-7)`); `R/compute-mbco.R:25` (`tol = step / 100`), `:114` (`1e-6`), `:152` (`1e-5` clamp), `:160` (domain `c(1e-4, 1 - 1e-4)`); `R/compute-parallel-mbco.R:151-154` (`ftol_rel = 1e-8`), `:208`, `:249-250`, `:314` (`check_tol = 1e-2`), `:346`, `:408` (`1e-5` clamp), `:420`, `:422`.
- Outside MBCO: `R/compute-parallel.R:131, 139`; `R/separation.R:23`; `R/sensitivity.R:44, 150` (ratio cutoffs); `R/sensitivity-probability.R:258, 451-474, 694-699`.
- About 344 tolerance-like lines in `tests/` are not inventoried; decision 4 applies to them when each is next touched.
- The manuscript notes: state which parity claims are reproducibility and which are accuracy (decision 4).

## Update 2026-12-17 (the parity gate, #181)

Status stays Proposed; the text above is the 2026-12-16 record and is not rewritten.

- **Decision 2 ("No test pins behavior at large mean/SD for any path") is partly out of date.**
  `tests/testthat/test-parity-gate.R` now pins the Gaussian plugin's invariance to an outcome
  location shift: identical to 1e-12 at shifts 0 and 1e6 (same seed), and within a derived bound
  at 1e9 (the 1 - 1e-6 Poisson quantile of the number of pairs within three spacings of a tie,
  times 1 / n_sim; about 2e-6, measured 2.5e-7), because rounding can both tie and flip
  comparisons. Shifts of 1e12 and above remain unpinned, the binary path has no such pin, and
  the Gaussian core is not centered. The open item on the Gaussian core (decision 2) therefore
  stays open for the binary path and for shifts of 1e12 and above. The Context section does not
  repeat the "no test pins" statement; only decision 2 and the first open item do.
- **Decision 4 (derived tolerances).** The MBCO parity tolerance of 1e-4 in that test is a ceiling
  kept for cross-platform headroom, not a derived tolerance: probmed matches the independent
  solver to about 1e-10 (3e-11 to 2.4e-10 on the stand-in). The two parametric-bootstrap
  comparisons the test cannot detect (dropping the per-draw Monte Carlo noise, using the ML sigma)
  are recorded in `tasks/plan-parity-gate.md`.

## Review record

2026-12-16: adversarial review by `probmed-reviewer` on the Fable model, verdict not ready (2 major, 5 minor). Corrections applied in this revision: the Gaussian-exactness claim (decision 2 and Context), the medfit scope description and the N-2, N-3, N-10 and N-11 treatment (decisions 5 and 6), the open-items inventory, the reversed MBCO baseline sentence, the RNG notes, the missing Alternatives section, and the CRN and MBCO lessons (decision 7). Not verified by the review: medfit's two-level tolerances ADR, the covr notes, and the binary path at large mean/SD. This revision has not been reviewed again.
