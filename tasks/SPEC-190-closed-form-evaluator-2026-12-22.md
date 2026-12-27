# SPEC: opt-in closed form for Gaussian models (#190)

Status: **being replaced.** The author changed the default and the argument on 2026-12-26 (`tasks/GRILL-release-0.9.0-2026-12-26.md`); task D0 of `tasks/plan-release-0.9.0.md` rewrites this spec. Do not build from it. Before that: approved 2026-12-22 (rev 2), with `"simulate"` as the default.

## Problem

For Gaussian models P_med has a closed form, used by `"mbco"` and by parallel mediation. The other methods simulate `n_sim` outcome pairs for the point estimate and for every bootstrap draw. At `n_sim = 10000` the plug-in Monte Carlo SD is 0.0049, and it does not shrink as N grows.

## Interface

`evaluator = c("simulate", "auto", "closed_form")` on the four `pmed()` methods, default `"simulate"`.

| Value | Gaussian, identity-link models | Binary mediator or outcome |
|---|---|---|
| `"simulate"` | as today, bit for bit | as today |
| `"auto"` | closed form | simulation |
| `"closed_form"` | closed form | stop before any draw |

- **MBCO and parallel** are always closed form. An omitted `evaluator`, `"auto"` and `"closed_form"` all run and give today's result; an explicit `"simulate"` stops. A non-identity Gaussian link stops under every value, as today.
- The argument goes after `outcome_treatment` (last named argument in the parallel method) and before `...`, so positional calls keep working. Match exactly: `NULL`, partial strings and vectors stop. An omitted argument is `"simulate"`.
- For MBCO and parallel this needs `missing(evaluator)` in each method, passed down explicitly.
- `evaluator` is swallowed by `...` today and ignored. After this change it is validated.
- `diagnostics$evaluator` records `"simulate"` or `"closed_form"`, never `"auto"`. Under the closed form `n_sim` is validated but unused, and `diagnostics$n_sim` is `NA`.

## Formula

P_med = Phi( a * theta * D / sqrt(2 * (theta^2 * sigma_M^2 + sigma_Y^2)) ), with D = `x_value - x_ref`. theta = b for an additive model and b + d * h with `X:M`, where h is `outcome_treatment`.

- Covariates cancel because both outcomes share the same covariate values.
- **Zero denominator:** 0.5 if the numerator is 0, otherwise 0 or 1 by its sign. A missing or non-finite sigma stops before any draw for the plug-in and for the parametric and model bootstraps, which use the extract's sigmas. It gives an invalid draw only where a refit supplies the sigma. Simulation also stops for a missing sigma of a Gaussian model since 0.7.4 (author decision 2026-12-25; it was treated as 0 before).
- `x_value == x_ref` gives exactly 0.5 where simulation gives 0.4972 in a probe.
- **Which residual variance:** the one stored in the extract, the same one simulation uses. `lm`/`glm` store the df-corrected SD. lavaan stores the ML SD by default and the n - 1 version under Wishart likelihood. MBCO uses ML variances, so it differs slightly from the closed-form plug-in on an `lm` extract (0.569063 against 0.568642 in one probe) and equals it on a default lavaan extract. Document this; do not convert.

## Per method

1. `"plugin"`: one evaluation, no random numbers. An unseeded call leaves the stream alone; a supplied `seed` still sets it, as the help page promises.
2. `"parametric_bootstrap"`: coefficient draws come first, so with the same seed they match the simulated run. Sigmas stay fixed at the extract values, as today.
3. `"nonparametric_bootstrap"`: each refit supplies its coefficients and sigmas. The fallback point estimate, used when fewer than 99% of draws are valid, calls `.pmed_plugin()` and must receive the evaluator.
4. `"model_bootstrap"`: each refit is evaluated directly, and so is the point estimate, which now uses `100 * n_sim` pairs. The common-random-number anchor and re-centering are not used, since there is no simulation noise to remove. The 99% valid-draw rule is unchanged.

Draws from methods 3 and 4 will not match across evaluators for the same seed. Document it.

## Tests

- Closed form against an oracle written independently in the test (numerical integration or a direct normal-difference calculation, not the package's own helper): additive and `X:M`, several h, reversed and non-unit contrasts, negative coefficients.
- Closed form against simulation at large `n_sim`, 4e6 pairs, within 4 Monte Carlo standard errors (about 0.001). Use unequal sigmas away from 1, such as 0.6 and 1.7, so that SD/variance and mediator/outcome mix-ups are visible. Positive control: the formula without the factor 2 must fail the same test. An ML/df mix-up (about 0.0004) is too small for this test; the exact oracle covers it.
- Closed-form plug-in equals MBCO's estimate on a lavaan extract (both ML), within the MBCO solver tolerance, 1e-6.
- `"simulate"` and an omitted argument give the same estimates, draws and bounds as 0.7.1 and the same `diagnostics` as the commit before the change (0.7.1 lacks the refit entries), apart from the new entry. Compare two installed builds in a script; do not commit hard-coded draws, which can differ by platform.
- Same-seed parametric `ie_boot_estimates` match across evaluators.
- Unseeded plug-in closed form leaves `.Random.seed` unchanged; a seeded one leaves it as `set.seed(seed)` does.
- A nonparametric run forced below 99% valid draws has a closed-form point estimate.
- `"closed_form"` stops for a binary mediator or outcome; `"auto"` simulates there. A Gaussian log link stops under all three values.
- Explicit `"simulate"` stops for MBCO and parallel; a misspelled, partial or `NULL` value stops on all four methods.
- Zero-sigma cases and an invalid draw inside a bootstrap.
- Bootstrap spread: the SD of the closed-form draws against the SD of the same function of independently drawn coefficients, 4000 draws, within 7% (4 relative standard errors of 1.6% for the difference of two SDs).

## Documentation

NEWS; `evaluator`, `n_sim` and `seed` in the help pages; `PmedResult` diagnostics; one paragraph in the methods article; the evaluator in `summary()`. Run `Rscript scripts/parity-manuscript.R` and report every DRIFT row.

## Success criteria

No default result changes. Before 0.8.0, a small coverage run compares the two evaluators on one Gaussian design; it is reported, not used as a gate.

## Out of scope

Changing the default; a closed form for binary models; converting sigmas between ML and df-corrected.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "evaluator|estimand|bootstrap|mbco|parallel")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today (beyond what this spec lists).
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL with no blocker; the formula was confirmed against numerical integration (300 cases, largest difference 3e-16). Applied: non-identity links, the comparison baseline, the nonparametric fallback, missing sigmas by method, seed behavior, a workable positive control, argument position and matching, `n_sim` in the diagnostics, documentation and the parity script.
- Rev 2, second independent review, 2026-12-22: ready, no findings.
