# Plan: the ten open issues after 0.7.1 (2026-12-22)

Tasks are tracked in GitHub Issues (one issue per task, or a split noted below). This file is the
ordered index, with the acceptance criteria and the decisions that the issues do not record.
`tasks/plan.md` and `tasks/todo.md` are historical (superseded 2026-10-15) and are not replaced.

**State, 2026-12-24:** Phase 1 shipped in 0.7.2 (2026-12-23); #219 stays open for `sampling.weights`. 0.7.3 (2026-12-24)
fixed #233. Three lavaan issues opened after this plan come next, as 0.7.4 (Phase 1b): #243, #241 and #242. Then Phase 2.
The task boxes below were not kept up; the build record is `tasks/plan-spec-builds-2026-12-22.md`.

Base: `dev` `652acbb` (0.7.1.9000, after #229). Each task gets its own `feature/*` branch and a
squash PR into `dev`, with the failing test first, the full suite (`NOT_CRAN=true`) and
`rcmdcheck(args = "--no-manual")`.

## Triage

Fact checks were run against `dev` `652acbb` on 2026-12-22.

| Issue | Kind | State found | Size | Target |
|---|---|---|---|---|
| #216 marked `X:M` extracts skip the refit check | correctness | open; `.pmed_compute()` checks only when `probmed_xm` is absent (`R/compute-core.R`) | M | 0.7.2 |
| #218 weighted parallel extracts unchecked (plug-in, parametric) | correctness | open; `.pmed_compute_parallel()` calls `.pmed_parallel_require_reproducible()` only for nonparametric and MBCO (`R/compute-parallel.R:51`) | M | 0.7.2 |
| #223 `LTRUE` collision; RNG advanced during verification | correctness (edge) | open, not reproduced | S | 0.7.2 |
| #219 lavaan: product column, `sampling.weights`, `X:M` error | correctness + message | parts 1 and 3 open; part 2 waits on Data-Wise/medfit#750 | S–M | 0.7.2 (1, 3) |
| #194 Makarov bound; NEWS 0.5.0 note | docs | item 2 is already fixed (NEWS.md:300 says they "first appear in 0.6.0"); item 1 is half done (`?pmed_probability_sensitivity` already names the Makarov (1982) bounds; the sensitivity article does not) | XS | 0.7.2 |
| #195 `PmedResult` polish | API | duplicate `.onLoad` already fixed (only `R/zzz.R`); `plot()` error still omits `model_bootstrap`; no `as.data.frame()`, `confint()` or `autoplot()` | XS + S + S | split: 0.7.2 / 0.8.0 |
| #190 closed-form Gaussian evaluator | estimator change | open; changes every Gaussian plug-in and bootstrap estimate if made the default | M | 0.8.0, needs a decision |
| #191 NIE on the response scale | new output | open; NIE_RD = 2·P_med − 1 for binary Y holds under every coupling (P_med = ½ + ½·E[Y(x,M(x)) − Y(x,M(x*))]; Codex matched it on 1,771 binary joint tables). a·b·Δ holds for Gaussian M and Y only | M | 0.8.0 |
| #47 `model_bootstrap` coverage at the null | research | held: `tasks/todo.md` I7 is STOPPED (I6 failed), no package change authorized | L, hopper | unscheduled |
| #193 ordinal and count outcomes | new families | open; guard stops cleanly today | XL, needs its own spec | unscheduled |

## Dependency graph

```text
T1 #216  R/compute-core.R, R/refit-check.R, R/xm-interaction.R ── T3 #223 (R/standardize.R, R/refit-check.R)
T2 #218  R/compute-parallel.R only (no shared file with T1)
T4 #219  R/xm-interaction.R:212 (the interaction reader) ── after T1 (same file)
docs only: T5 #194, T6 #195a (parallel to everything)
T7 #190 evaluator            (independent)
T8 #191 NIE ── T9 #195b as.data.frame/confint (reports both) ── T10 #195c autoplot
```

T1 and T2 share no file and can run in parallel. T3 follows T1 only. T4 follows T1 because both
edit `R/xm-interaction.R`. T8 does not need T7: the Gaussian NIE is a·b·Δ (or a·θ_M(h)·Δ) per draw,
and the binary NIE is 2·P_med − 1 of each draw, whatever evaluator produced it.

## Phase 1: refit-check gaps (patch release 0.7.2)

### T1 (#216): run the strict check for marked `X:M` extracts

**Description:** `.pmed_compute()` trusts the `probmed_xm` marker. Run the strict agreement check of
#211 (every coefficient, each covariance block, both residual SDs) on the saved design for a marked
extract too. The converter already runs `.refit_agreement(ex, strict = TRUE)` before dispatch unless
`verified` is set (`R/xm-interaction.R:247`) and stops on an inconclusive result: keep that stop and its
message, and share one strict check so no extract is checked twice. Converter behavior does not change.

**Acceptance criteria:**
- [ ] The issue's tampered `@source_extract` (`y_M` doubled) stops under all five methods.
- [ ] A marker and `probmed_design` copied onto a weighted fit stops.
- [ ] The strict check runs exactly once per call (counted with `testthat::local_mocked_bindings()`
      on a wrapper), and the tampered extract gets the refit rejection, not the marker guard's message.
- [ ] A saved-design round trip (`pmed(result@source_extract)`) passes and records `refit_verified = TRUE`.
- [ ] Invariance: against an installed v0.7.1 (tarball from the GitHub release, same seeds), untouched
      formula and converter results give identical estimates, bootstrap draws and interval endpoints
      under all five methods. Diagnostics are compared separately (new fields are allowed).

**Verification:** the new tests fail first; `devtools::test(filter = "refit|xm")`; the full suite;
rcmdcheck; `Rscript scripts/parity-manuscript.R` (0 FAIL, 0 DRIFT).

**Files:** `R/compute-core.R`, `R/refit-check.R`, `R/xm-interaction.R`, `tests/testthat/test-refit-check.R`,
`NEWS.md`. **Spec first:** a short `tasks/SPEC-216-marked-xm-refit-2026-12-22.md` with a
`probmed-reviewer` pass (the issue asks for spec and review). **Size:** M.

### T2 (#218): parallel refit check under every method

**Description:** in `.pmed_compute_parallel()` (`R/compute-parallel.R:51`), run the reproducibility
check for the plug-in and the parametric bootstrap as well. A mismatch stops. An unverifiable extract
(lavaan, no stored data) warns once and records `refit_verified`. Keep the existing lavaan estimator
restrictions (ML, Wishart, EQS likelihoods; the GLS stops) unchanged.

**Acceptance criteria:**
- [ ] The issue's weighted parallel extract stops under all four parallel methods.
- [ ] The unweighted control gives the same seeded estimates as v0.7.1.
- [ ] A parallel lavaan extract warns once under the plug-in and the nonparametric bootstrap.
- [ ] Per method: an extract with missing data and the diagnostics fields behave as in v0.7.1 when
      the check passes.

**Verification:** tests fail first; `devtools::test(filter = "parallel")`; the full suite; rcmdcheck.
**Files:** `R/compute-parallel.R`, `tests/testthat/test-pmed-parallel.R`, `NEWS.md`,
`vignettes/medfit-integration.qmd` and `vignettes/package-comparison.qmd` (both cite #218 as a known
limit). **Depends on:** none (runs in parallel with T1). **Size:** M.

### T3 (#223): verification edge cases

**Description:** (a) the RNG is consumed where `.design_column()` evaluates a bare term
(`eval(expr, data, baseenv())`, `R/standardize.R:90`). Save and restore `.Random.seed` around
verification only (not around the bootstrap rebuild), and handle a session with no `.Random.seed` yet; (b) treat a logical `L` together with a
numeric or logical `LTRUE` as a possible cause and name the pair in the stop, unless a saved design exists
(amended 2026-12-22; it first said "unverifiable, warn").

**Acceptance criteria:**
- [ ] With `I(C + 0 * stats::rnorm(length(C)))`, `.Random.seed` is identical before and after the check.
- [ ] The `L`/`LTRUE` pair still stops on a bare extract, with a message that names the pair, and passes with a saved design (amended 2026-12-22, `SPEC-223`).
- [ ] A session with no `.Random.seed` still has none after the check.
- [ ] The spec states what the bootstrap rebuild of the design does with the `L`/`LTRUE` pair.
- [ ] No other estimate changes (the full suite is unchanged).

**Verification:** tests fail first; the full suite. **Files:** `R/standardize.R`, `R/refit-check.R`,
`tests/testthat/test-refit-gaps.R`. **Depends on:** T1. **Size:** S.

### T4 (#219, parts 1 and 3): lavaan inputs

**Description:** (1) stop when an outcome predictor equals `X * M` in the stored data, pointing to the
formula interface; (3) replace the "could not read the model coefficients" error for a lavaan `X:M`
extract (raised in `R/xm-interaction.R:212`) with "lavaan interaction extracts are not supported; use
the formula interface". Keep the new message lavaan-specific; a non-lavaan extract keeps the old one. Part 2
(`sampling.weights`) needs medfit to record weights (Data-Wise/medfit#750, another repository: no work
there without permission). Keep #219 open for part 2.

**Acceptance criteria:**
- [ ] The issue's `XM` column extract stops with a message naming the formula interface.
- [ ] The lavaan `X:M` extract stops with the new message.
- [ ] A legitimate predictor that is collinear with X and M, but not equal to X·M, is not flagged.
- [ ] The lavaan article already states that `sampling.weights` are not detected
      (`vignettes/lavaan-integration.qmd:122`); add the product-column case.

**Verification:** tests fail first (`skip_if_not_installed("lavaan")`); the full suite.
**Depends on:** T1 (same file). **Files:** `R/xm-interaction.R`, possibly `R/support-guard.R`, `tests/testthat/test-support-guard.R`,
`vignettes/lavaan-integration.qmd`, `NEWS.md`. **Size:** S–M.

### T5 (#194, item 1): name the Makarov bound

**Description:** `?pmed_probability_sensitivity` already names the Makarov (1982) bounds. Add them to
the sensitivity article, and say there that `range_class_a` is the full range over couplings, of which
the lower endpoint is the Makarov lower bound. Close #194 with a note that item 2 was already fixed.
**Acceptance:** the article names and cites the bound and distinguishes the endpoint from the range; checkRd is clean; the
`test-docs-site.R` and G9 site checks pass. **Size:** XS.

### T6 (#195a): `plot()` error text

**Description:** the error in `R/methods-print.R:133` lists two bootstrap methods; add
`model_bootstrap`. **Acceptance:** a plug-in result's `plot()` error names all three methods; a test pins
the message. **Size:** XS.

### Checkpoint 1: release 0.7.2

- [ ] T1 to T6 merged into `dev`; the full suite with no failures; rcmdcheck 0/0/0.
- [ ] `scripts/release-gate.R`, the no-skip runner and the parity script pass.
- [ ] An adversarial review (Codex) of `origin/main..dev` before the release PR.
- [ ] The author approves the release PR into `main` (not automatic).

## Phase 1b: lavaan fixes (patch release 0.7.4, added 2026-12-24)

One spec, `tasks/SPEC-241-242-lavaan-stops-2026-12-24.md`, approved by the author 2026-12-24. Built
2026-12-25; the release is the author's decision.

| Issue | Problem | Fix |
|---|---|---|
| #243 | lavaan and `fit_sem()` extracts are refitted without intercepts: wrong nonparametric results, `model_bootstrap` interval too narrow | add the intercept column |
| #241 | a standardized lavaan extract mixes standardized paths with raw data and covariance | stop, except `plugin` |
| #242 | `model_bootstrap` gives no interval for lavaan extracts with covariates | stop with a clear message |

## Phase 2: outputs and evaluator (minor release 0.8.0)

### T7 (#190): closed-form Gaussian evaluator

**Description:** add `evaluator = c("auto", "closed_form", "simulate")`. For an additive Gaussian model,
evaluate Φ(a·b·Δ / sqrt(2(b²σ_M² + σ_Y²))) per draw, as the parallel and MBCO paths already do.
Document which residual variance enters the formula (ML or df-corrected). Default: `"simulate"` (decision 1);
the closed form is opt-in. Scope: plug-in, parametric and nonparametric bootstrap, and
`model_bootstrap` with a Gaussian mediator and outcome (binary models keep simulation). **Acceptance:**
with the default, every seeded estimate, draw and interval equals 0.7.x exactly; closed form matches `simulate` with a large `n_sim` within
Monte Carlo error; a positive control against the exact truth; parity script DRIFT rows reported.
**Spec first** with a `probmed-math-review` pass. **Size:** M.

### T8 (#191): `nie_estimate` on the response scale

**Description:** add `nie_estimate`, with an interval from the same bootstrap draws. The definition
depends on the families: a·b·Δ for a Gaussian mediator and outcome (Δ = `x_value` − `x_ref`); with
`X:M`, a·θ_M(h)·Δ where θ_M(h) = b + d·h and h is the outcome-model treatment level; 2·P_med − 1 (the
risk difference) for a binary outcome; for a binary mediator with a Gaussian outcome,
b·{P(M = 1 | x) − P(M = 1 | x*)}, averaged over the covariates the way P_med averages them
(the T8 spec states how). The coefficient product a·b is
not the NIE outside the Gaussian case (Codex: 0.4621 against a·b = 2 in a mixed-family example).
**Acceptance:** closed-form checks for both families; the interval bounds map by the same monotone
transform for binary Y ([.25, .75] maps to [−.5, .5]); the first NEWS section names the new property
(G4 checks exports and data sets only, so this is checked by hand). **Depends on:** none.
**Size:** M.

### T9 (#195b): `as.data.frame()` and `confint()` for `PmedResult`

**Acceptance:** both methods are registered and documented, with one row each for P_med and the NIE;
`confint()` returns the MBCO interval for `method = "mbco"` and stops with a clear message for
`method = "plugin"` (no interval); tests; the first NEWS section names both methods. **Depends on:** T8. **Size:** S.

### T10 (#195c): `autoplot()`

**Description:** a ggplot2 `autoplot()` with ggplot2 in Suggests. The dichotomized-outcome helper in
#195 is out of scope (left in the issue as optional). With no bootstrap draws (plug-in, MBCO) it
stops with the same message as `plot()`. **Size:** S. **Depends on:** T9 (optional).

### Checkpoint 2: release 0.8.0

Same gates as Checkpoint 1, plus a `probmed-math-review` of T7 and T8 and the parity-script DRIFT
report in the release PR.

## Unscheduled (needs the author)

- **#47:** I7 is STOPPED and no package change is authorized (`tasks/todo.md` lines 287 to 291). It
  needs null calibration cells on hopper (pilot through `sbatch` first). It resumes only on the author's
  go-ahead. Note: T7 does not cover `model_bootstrap` (binary models have no closed form).
- **#193:** XL. The spec is written now (decision 3); the build is split into slices (Poisson, negative
  binomial, cumulative link), each validated by simulation before support is advertised.
- **#219 part 2:** waits on Data-Wise/medfit#750.

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| T1 or T2 rejects valid fits (a false stop) | High | Invariance tests against v0.7.1 on the eleven-fit grid used for #209 |
| T7 as the default changes published numbers | High | Author decision; DRIFT rows; NEWS states the change |
| T3's RNG restore hides a seed bug elsewhere | Low | Test `.Random.seed` identity only around the check |
| T4's product detection flags an unrelated column equal to X·M by chance | Low | Exact equality on the stored data only; message names the column |

## Review record

Codex adversarial review, 2026-12-22: NOT READY. All findings were applied to this version: T1 and T2
share no file (T2 is `R/compute-parallel.R` only); T3 follows T1 only; T8 does not depend on T7; T1
keeps the converter's strict check and its stop (`R/xm-interaction.R:247`) and gains single-call,
round-trip and draw-level invariance criteria; T2 keeps the lavaan estimator rules; T3 names the RNG
site (`R/standardize.R:90`) and the no-seed case; T4 names the error site (`R/xm-interaction.R:212`)
and a collinear-predictor control; T5 is article-only; T7 states the `model_bootstrap` scope and seed
invariance; T8's NIE is defined per family; T9 and T10 state behavior with no bootstrap draws; new S7
properties and methods are named in NEWS by hand because G4 checks exports and data sets only.

## Decisions (author, 2026-12-22)

1. #190: opt-in first. `evaluator = "simulate"` stays the default in 0.8.0; the closed form is
   selected by the argument, so published numbers do not change.
2. #47: kept held. No work until the author authorizes it.
3. #193: spec it now, in parallel with 0.7.2, with no code
   (`tasks/SPEC-193-ordinal-count-outcomes-2026-12-22.md`).
4. Before any code, the plan is committed to `dev` through a docs PR.

5. The five specs for T3 to T10 are approved, and each replaces its task text above where they differ:
   T3 keeps the stop; T4 covers every source, not only lavaan, and any column equal to the product up to
   a linear function of X and the mediators; T8 computes the binary-outcome NIE exactly, not as
   2·P_med − 1. The build order is in `tasks/plan-spec-builds-2026-12-22.md`.
6. #195: ggplot2 may go in Suggests for `autoplot()`.
