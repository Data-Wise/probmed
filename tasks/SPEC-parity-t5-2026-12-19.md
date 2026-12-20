# SPEC: T5, `scripts/parity-manuscript.R` (parity gate Layer B)

Status: rev 5, built (commit fb025f6 and its follow-up), 2026-12-20; was draft rev 4, 2026-12-19 (decisions D1 to D5 from `docs/ideas/GRILL-parity-t5-2026-12-19.md` folded in), previously rev 2, revised after a blind `probmed-reviewer` pass (verdict FAIL on rev 1: two blockers, four majors; all addressed here, none re-reviewed). Source: `tasks/plan-parity-gate.md` (T5 and "Open after #181"), `docs/ideas/probmed-paper-gap.md` ("Parity result"), `tests/testthat/helper-parity.R`. Built on `fix/0.6.2-patch`; see `tasks/plan-parity-gate.md` "T5 as built".

## Goal

One script a maintainer runs before a release PR. It reruns the manuscript's Imagery calls on the current probmed and reports, row by row, whether each value is (a) accurate against an independent reference and (b) unchanged against the manuscript baseline. It answers two different questions and keeps them apart:

- **Accuracy** (pass or fail): is probmed right?
- **Drift** (informational): is probmed unchanged since the manuscript's last run?

A reproducible value is not an accurate one (the plugin 0.67980 reproduces under a fixed seed but differs from the closed form 0.67903 by 7.7e-4, within Monte Carlo error). The script must never report "reproducible" as "correct".

## Not goals

- Not part of `devtools::test()` or the no-skip gate (Layer A, `test-parity-gate.R`, is the pass/fail test).
- Ships no data rows. `memory_exp` is loaded from the installed RMediation at runtime. RMediation is GPL (>= 3) and probmed is MIT; `memory_exp` also originates from the MacKinnon et al. 2018 supplement, so copying it is a licence question this spec does not settle.
- Does not edit the manuscript repository (read-only reference).

## Inputs

| Input | Source | Note |
|---|---|---|
| `RMediation::memory_exp` (369 x 5: `study`, `repetition`, `recall`, `imagery`, `x`) | installed package, runtime | RMediation 1.6.1 present locally; `requireNamespace()` failure stops the script with a message, never skips silently |
| Data coding | `memory_exp$x` is a factor (levels `repetition`, `imagery`; 181 and 188), not 0/1 | the script recodes to 0/1 (`imagery` = 1) before calling `parity_suff_stats()` (it returns NA for `a` and `sxx` on the factor) and before any `pmed()` call (treatment coefficient `ximagery` otherwise). The manuscript's calls must be reconciled with this recoding (open question 1) |
| Independent solver | `parity_mbco_interval()` and `parity_suff_stats()` in `tests/testthat/helper-parity.R` | sourced by path, not copied, so there is one solver |
| Closed form | `parity_closed_form()` in the same helper | OLS sigma convention, stated in the output |
| Manuscript calls | `~/projects/research/pmed/pmed.qmd` lines 604-669 (branch `draft`, read-only, read 2026-12-19) | recode `x` with `as.numeric(x) - 1`; `set.seed(2024)` before each of: parametric bootstrap `pmed(recall ~ x + imagery, formula_m = imagery ~ x, treatment = "x", mediator = "imagery", method = "parametric_bootstrap")`, the same call with `method = "plugin"` (`@estimate`), and the binary plugin with `recall_hi` (`as.integer(recall >= median(recall))`) and `family_y = "binomial"`; `method = "mbco"` has no seed. All use the default `n_sim` (10000), so the manuscript plugin has SE about 4.7e-3 |
| Baselines | manuscript `docs/RENV-NOTES.md` lines 119-160 (read-only) | hard-coded in the script with provenance. See open question 5 for a conflict between this file and `docs/ideas/probmed-paper-gap.md` |

## Rows and acceptance

Each row prints: label, probmed value, reference, difference, tolerance, status.

| Row | Reference | Pass rule |
|---|---|---|
| Dataset pin | hard-coded `parity_imagery_constants()` | `n`, `a`, `b`, `sse_m`, `sse_y`, `sxx` recomputed from `memory_exp` equal the constants to 1e-8; a failure here says the data changed, so every later DRIFT row is void |
| Plugin P_med, accuracy | closed form 0.67902805 (OLS sigma) | a separate call at `n_sim = 2e7` (4 SE = 4.2e-4, below the 6.4e-4 OLS-versus-ML gap, so this row can see an ML sigma used inside the core; at 2e6 it could not, a third review rescaled sigma in `.pmed_plugin` and the row passed at 1.06e-3 against 1.32e-3). The manuscript's `n_sim = 1e4` gives 4 SE of about 1.9e-2, which proves nothing |
| Plugin P_med (`pmed_cont`), drift | the manuscript call above, seed 2024, default `n_sim` | drift only against the baseline in open question 5 |
| Sigma convention | deterministic: the residual SDs probmed used, `res@source_extract@sigma_m` and `@sigma_y` (not `sigma(lm)`, which tests R), against `parity_imagery_constants()$sigma_m_ols` and `$sigma_y_ols` | within 1e-8; this row catches an OLS-to-ML change in the extracted SDs (medfit or the extraction), not one made later inside the plugin core; the plugin row at 2e7 covers that. Layer A reads the same slots at `test-parity-gate.R:118` |
| MBCO lower and upper limits | independent solver on `memory_exp` | within 1e-6, a ceiling (measured probmed minus solver on macOS arm64: -8e-12 and 1.7e-10; probmed's root tolerance is `min(1e-9, step/1e6)` and the SBPLX noise is unmeasured elsewhere, so 1e-8 would be about 10 times the root tolerance with no margin). The reviewer forced bracket steps of 0.05 to 0.25 in `.mbco_invert_verified` (the path `pmed()` uses here) and the limits moved by at most 2e-10, so a coarser step is not a defect this row can catch; a root tolerance of step/100 makes the verified inversion return NA, and an NA limit is a FAIL. 1e-6 is chosen as a ceiling for platform headroom (hosted macOS-26 arm64 failed a degenerate-design test that local and Ubuntu passed); on this platform 1e-8 would also pass, and the ceiling is to be tightened after a Linux and Windows run |
| (not built) MBCO LR at each limit on the helper's profile | the cutoff `qchisq(0.95, 1)` = 3.8415 | equal within 1e-6. This only re-tests the root finding, because the helper's own profile is evaluated at probmed's limits (LR minus cutoff is -8e-13 and -1.7e-11 at the solver limits, 1.6e-9 and 3.5e-8 at probmed's; 1e-6 in LR is about 5e-9 in p, so the LR row is stricter than the limit row). The likelihood itself is grounded by the next row |
| Profile cross-check | brute-force constrained fit on the raw (recoded) `memory_exp` at each limit, a different code path from the helper's sufficient-statistic profile | LR within 1e-6 of the cutoff; without this row nothing independent checks the sums-of-squares algebra. It shares the helper's reduction (constraint solved for the outcome variance) and the Gaussian likelihood, so the `pnorm` constraint formula itself is covered only by the closed-form row |
| MBCO limits vs the manuscript baseline 0.64089143, 0.71773741 | baseline | report the 5e-6 and 8e-6 gaps labeled "within the baseline solver's tolerance (uniroot tol 1e-4)"; never a fail. The LR at the baseline limits (3.8425, 3.8431) is recorded in `tasks/plan-parity-gate.md` and is not a script row |
| Parametric bootstrap interval | baseline [0.63839750, 0.71550750] | drift only (identical under the fixed seed) |
| Binary `pmed_bin`, accuracy at `n_sim = 2e6` | exact integral of the fitted logistic-normal risks (`parity_binary_reference()`) | within 4 SE at an explicit `n_sim = 2e6` (4 SE about 1.4e-3; at the manuscript's 1e4 it is 0.019 and proves nothing); a reference off by 5e-3 must fail; baseline 0.62935000 is drift only. Data columns: the helper needs `m`, `y` and `x`, so the script builds them from `imagery`, `recall` and the recoded `x` |

Exit status: nonzero if any accuracy row fails or RMediation is missing; drift rows never change the exit status, they print `DRIFT` and the release PR must mention each one (the `CLAUDE.md` step below).

## Decisions from the grill (2026-12-19)

- **D1 baselines:** the seeded drift rows pin the current values (`pmed_cont` 0.67980000, `pmed_bin` 0.62935000) with provenance (as built: the measurement date and call settings; medfit, RMediation, probmed versions, `RNGkind()`); the RENV-NOTES values print as "known, unexplained".
- **D2 home:** a manual release step, recorded in the next `tasks/plan-release-*.md` (the template later plans copy) and in `CLAUDE.md`. Not CI.
- **D3 grounding:** the profile cross-check row is kept, bounded to the two limits, with its own planted-defect check.
- **D4 licence:** runtime load of `memory_exp`, no data shipped, header cites RMediation (GPL >= 3) and the MacKinnon et al. 2018 supplement. Not a legal conclusion.
- **D5 release:** no release for this work alone; land on `dev` by PR and release for a user-visible reason.

## Release step (recorded in the CLAUDE.md Testing section)

`CLAUDE.md` Testing section (where it was built; the release-gate paragraph only lists the no-skip files). No `tasks/plan-release-*.md` exists yet, so the step is not in a release plan checklist; add it to the next one. Provenance in the script names versions and `RNGkind()` but not a git sha. The step text: "run `Rscript scripts/parity-manuscript.R` and report any DRIFT row in the release PR". The Testing section's "still to build" sentence is removed in the same change.

## Tasks

1. **Spec review** (this file): adversarial review by `probmed-reviewer` before any code. Verify: a ranked findings list ending `Verdict: PASS`.
2. **Script and a planted-defect check** (S): write the script test-first where a test is possible. A thin `tests/testthat/test-parity-manuscript.R` that sources the script's pure functions (row builder, status rules) with synthetic rows, or else not run in CI at all (open question 3). Acceptance: each accuracy rule fails on a planted defect: ML sigma fails the sigma-convention row (it cannot fail the plugin row); a perturbed cutoff fails the LR row; a limit shifted by 1e-5 fails the MBCO row; a changed `a` or `sse` fails the dataset pin; a wrong binary reference fails the binary row; a limit moved by 1e-5, or an NA limit (what a step/100 root tolerance produces), fails the MBCO limit row. Each defect is applied to the code or inputs, never to the tolerance. Files: `scripts/parity-manuscript.R`, optionally one test file.
3. **Release wiring** (S): the `CLAUDE.md` step. Verify: `grep` shows the step and the removed "still to build" sentence.
4. **Rehearsal** (S): run on the release candidate branch on macOS, record the table in the release PR. Not run on Linux or Windows unless the script is added to a CI job (open question 3).

## Risks

- **Circularity.** The helper solver and probmed share the likelihood, so agreement shows consistency, not that the likelihood is right. The manuscript's independent `code/mbco_pmed.R` grounds it only to its own tolerance (LR 3.8425 and 3.8431 at its limits). The brute-force profile row on the raw data is the independent check; the LR-equals-cutoff row alone is not.
- **Seed brittleness.** Drift rows depend on the RNG stream and on medfit and RMediation versions. Print the three versions and `RNGkind()` in the header so a drift row can be attributed.
- **Stale baselines.** Baselines are copied from a note in another repository; record their date and commit in the script header.

## Open questions (need the author)

1. ~~The exact calls and seeds.~~ Resolved 2026-12-19 by a read-only look (see Inputs).
2. Licence: is running against RMediation's installed copy enough, or does the MacKinnon et al. 2018 supplement need a note in the script header?
3. Should the script run in CI when RMediation is installed (informational job), or stay a manual release step?
5. **Baseline conflict.** `RENV-NOTES.md` records `pmed_cont` 0.67776800 and `pmed_bin` 0.62684835 (probmed 0.3.0) and says all four probmed values still match exactly at probmed 0.4.1; `probmed-paper-gap.md` records the baseline as 0.67980000 and `pmed_bin` 0.62935000 and says dev reproduces them. Both cannot be the same seed-2024 call. Measured 2026-12-19 on this worktree (dev code, seed 2024, default `n_sim`, the manuscript's recoding): `pmed_cont` 0.67980000 and `pmed_bin` 0.62935000, matching `probmed-paper-gap.md`, not `RENV-NOTES.md`. So the RENV-NOTES values (0.67776800, 0.62684835) are not reproduced by current probmed under the same calls; the notes' claim of exact matches at 0.4.1 is unexplained (a changed RNG draw order or chunk, or a stale note). The script should pin the current values with that provenance and report the RENV-NOTES values as a known, unexplained difference until the author decides.
4. Is the 1e-6 MBCO ceiling acceptable? It was measured on macOS arm64 only; Linux and Windows have not run the script.
