# Plan: #192 slice 2, bootstrap paths for `X:M`

Spec: `tasks/SPEC-xm-interaction-2026-12-20.md` (rev 7). Slice 1: PR #204 (`2a82d70`), plugin path only; every other method stops on a marked extract (`R/xm-interaction.R:171`).
Branch: `feature/xm-slice2` (worktree `~/.git-worktrees/probmed/feature-xm-slice2`), from `origin/dev` `c663b8a`. PR into `dev`.
Slice 3 (MBCO, `model_bootstrap`, `.mb_draw()`) stays stopped and out of scope.

## Findings that shape the plan

- `.design_column("X:M", data)` evaluates `X:M` as R's sequence operator, not a product (`R/standardize.R:46-88`). A bare marked extract therefore cannot rebuild its design today. T1 fixes this first, since the nonparametric bootstrap needs it.
- The binary-mediator gap from PR #204 (deviation 5) is already closed upstream. medfit rejects every non-Gaussian or non-identity mediator or outcome with an interaction ("Four-way decomposition currently supports continuous (Gaussian) ...", "... requires the identity link"). The guard has been in every tag since medfit v0.10.0, and the floor is 0.21.3; it was probed on 0.21.3.9000 for binomial, quasibinomial, Poisson and `gaussian(log)`. A hand-built `InteractionMediationData` carries no family slot and cannot be checked. T4 pins the medfit contract with tests and, at the author's request, adds probmed's own data-based guard on the extract path.

## Tasks (sequential; at most five files each)

| Id | Task | Files | Acceptance | Verify |
|---|---|---|---|---|
| T1 | `.design_column()` returns the product for a `A:B` label whose two parts are numeric data columns; keep every existing stop | `R/standardize.R`, `tests/testthat/test-xm-interaction.R` | Spec test 11: `X:M` and `M:X` equal `X*M` on a fixture where `X:M` as a range would differ; a bare marked extract's `.design_matrices()` includes the product column; the existing standardize tests are unchanged | `NOT_CRAN=true Rscript -e 'devtools::test(filter="xm-interaction|standardize")'` |
| T2 | Parametric bootstrap uses `.b_eff(theta_star[, nm_b], theta_star[, nm_xm], h)` for `b_s` and for `ie_boot_estimates`; lift the method stop for `"parametric_bootstrap"` | `R/compute-bootstrap.R`, `R/xm-interaction.R`, test file | Point estimate equals the plugin; the bootstrap mean is within 3 bootstrap SE of the closed form at both `hold_at` levels and both spec contrasts; the IE draw mean is within 3 SE of `a*theta_M(h)` (spec test 6); the stale-marker check passes for this method | as T1, filter `xm-interaction|bootstrap` |
| T3 | Nonparametric bootstrap uses `b_boot <- .b_eff(cy[med], cy[label], h)`; the design is built once per run (stored `probmed_design` or `.design_matrices()`); lift its stop | `R/compute-bootstrap.R`, `R/xm-interaction.R`, test file | Spec test 10: the end-to-end run on the DGP is finite, its draw mean is within 3 bootstrap SE of the closed form, and both label orders and a bare extract with no `probmed_design` run; a main-effect-covariate model runs for plugin and parametric | as T2 |
| T4 | Pin the extract-path family contract **and** add probmed's own guard (author's choice, 2026-12-20, defense in depth). `.xm_as_mediation()` stops with a probmed message naming #192 when the mediator or outcome column in `ix@data` is non-numeric (factor, logical, character) or has at most two distinct non-missing values, or when `ix@sigma_m` or `ix@sigma_y` is not finite and positive. A linear-probability fit of a 0/1 mediator with `X:M` therefore stops too; the message says so | `R/xm-interaction.R`, test file | Tests: (a) `extract_mediation()` with an interaction and a binomial mediator, binomial outcome, Poisson mediator or `gaussian(log)` mediator errors with "Four-way decomposition"; (b) a hand-modified `InteractionMediationData` (0/1 mediator column, 0/1 outcome column, factor mediator, `sigma_m = NA`) reaching `pmed()` stops with probmed's message (assert the text); (c) the Gaussian DGP still passes. Roxygen states the rule | as T1 |
| T5 | Docs: NEWS bullet (plugin plus both bootstraps; MBCO and `model_bootstrap` still stop), method roxygen, the `.STATUS` slice line, the CLAUDE.md `X:M` line, cookbook and troubleshooting text that says plugin only; `devtools::document()` | `NEWS.md`, `R/methods-pmed.R`, `vignettes/cookbook.qmd`, `vignettes/troubleshooting.qmd`, `CLAUDE.md` (`.STATUS` in a separate commit) | `grep -rniE "plugin.only|only .*plugin"` shows no stale plugin-only claim; the docs tests pass | `NOT_CRAN=true Rscript -e 'devtools::test(filter="docs")'` |

## Mutation checks (tester)

- T2: drop `inter*h` in the parametric `b_s`; the T2 tests must fail.
- T3: use `cy[med]` without `.b_eff()`; the T3 tests must fail.
- T1: return `eval(str2lang(label))` for `A:B` (the old behavior); test 11 must fail.

## Finish

Run the full suite with `NOT_CRAN=true` and `scripts/run-tests-no-skip.R` in the worktree, then rcmdcheck. Get a blind `probmed-reviewer` pass on the diff, then the PR into `dev` (standing authorization for PRs and merges into `dev` this session, gated on green and the leak scan).
