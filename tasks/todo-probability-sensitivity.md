# Tasks: `pmed_probability_sensitivity()` (#75)

Plan: `tasks/plan-probability-sensitivity.md`. Spec: revision 4. Files per task
are at most 5.

- [x] **T1: Scaffold, eligibility, class shell**
  - Acceptance: `PmedProbabilitySensitivity` S7 class exists with the spec's
    properties; `pmed_probability_sensitivity()` validates `method`, `held_arm`,
    `outcome_order`, `threshold`, `rho` vs `scenarios` (wrong-method argument errors,
    `|rho| >= 1` errors); eligibility errors for binary, lavaan, interactions,
    covariate-subset violation, `sM`/`s` non-positive, `medfit_weights` attribute;
    accepts `PmedResult` and `MediationData`; extracts `a, b, sM, s, Delta`.
  - Verify: `devtools::test(filter = "sensitivity-probability")` (argument and
    eligibility tests written first, seen failing).
  - Files: `R/sensitivity-probability.R`, `tests/testthat/test-sensitivity-probability.R`,
    `DESCRIPTION` (Imports `graphics`), `NAMESPACE`.

- [x] **T2: Method 1 math (`residual_correlation`)**
  - Acceptance: `P(rho)` equals the manuscript's `pmed_sensitivity()` to `1e-12`;
    `rho*` at the default level; level roots via the verified quadratic with
    `crosses`, `A = 0`, negative discriminant, `t` near 0 and 1; attainable range
    (stationary point and two limits, `beta = 0`, `a Delta = 0`, `b = 0`); `lower`
    mapping with `z_t = -qnorm(t)`.
  - Verify: closed-form tests plus the 200/2000-draw numeric checks recreated as
    testthat property tests (dense-grid sign changes all matched).
  - Files: `R/sensitivity-probability.R`, `tests/testthat/test-sensitivity-probability.R`.

- [x] **T3: Method 2 math (`gaussian_cross_world`)**
  - Acceptance: `P` equals manuscript eq. `a5-var` to `1e-12`; degenerate set
    (`rho_y = 1` and (`rho_m = 1` or `b = 0`)) returns `1/0/0.5` with `degenerate`;
    attainable ranges for `mu > 0` and `mu < 0`; level curve with the sign condition
    before squaring and NA off `[-1, 1]`; `mu = 0` empty for `t != 0.5`, whole domain
    at 0.5; `lower`.
  - Verify: closed-form tests; sign-filter failure case from the Codex review
    (`a = Delta = b = sM = s = 1`, `t = Phi(-1)`) must return no point.
  - Files: `R/sensitivity-probability.R`, `tests/testthat/test-sensitivity-probability.R`.

- [ ] **T4: Result assembly, crossings, ranges, print**
  - Acceptance: `@scenarios`, `@reference` (closed form, informational
    `fit_estimate`), `@threshold`, `@contrast`, `@crossings` (`in_grid`, `crosses`),
    `@range_attainable` and `@range_evaluated` with endpoint flags (flipped for
    `lower`), `@diagnostics`; `identically_at_threshold` only when `P` equals the
    threshold everywhere; `print()` names the held/relaxed assumption and "no
    sampling uncertainty"; `@reference$closed_form` agrees with
    `pmed(method = "plugin", n_sim = 1e6, seed)` within 0.002.
  - Verify: object-contract tests; print snapshot or `expect_output` checks.
  - Files: `R/sensitivity-probability.R`, `tests/testthat/test-sensitivity-probability.R`.

- [ ] **T5: `plot()` methods (base graphics)**
  - Acceptance: `type = "trace"`, `"contour"` (regular grid only, else a clear
    error) and `"range"` run for the applicable method, return `invisible(x)`,
    draw the stored threshold, mark the independence reference and label "sensitivity
    range, no sampling uncertainty".
  - Verify: tests record the plot (`recordPlot`/`pdf(NULL)`), assert the drawn
    threshold equals `@threshold` and the range shown equals `@range_*`.
  - Files: `R/sensitivity-probability.R` (or `R/methods-print.R`), test file.

- [ ] **T6: Monte Carlo oracle and positive controls**
  - Acceptance: layers (i) and (ii) for Method 1 and the paired-draw oracle for
    Method 2 pass at the spec's tolerances (fixed seed, `n_draw = 4e6`, `N = 1e6`);
    every positive control (flipped sign, within-world coupling, fixed-`b, s`,
    swapped `rho_m`/`rho_y`, no sign filter, no verification step, `lower` not
    flipped, `Delta` ignored) makes its check fail.
  - Verify: the test file runs these under `skip_on_cran()`; run with
    `NOT_CRAN=true devtools::test(filter = "sensitivity-probability")`, record
    pass counts and wall time.
  - Files: `tests/testthat/test-sensitivity-probability-oracle.R`, helper if needed.

- [ ] **T7: Docs, NEWS, pkgdown, full check**
  - Acceptance: roxygen with `@examples` (additive Gaussian fit) and a section
    stating what each method holds or relaxes and that results are not identified;
    NEWS entry under the development version; `_pkgdown.yml` reference entry beside
    `pmed_sensitivity`; `devtools::document()` clean; full `devtools::test()` and
    `rcmdcheck` clean; `.STATUS` untouched.
  - Verify: `Rscript -e 'devtools::test()'`, `rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")`; counts in the commit message.
  - Files: `R/sensitivity-probability.R`, `man/*.Rd`, `NAMESPACE`, `NEWS.md`, `_pkgdown.yml`.
