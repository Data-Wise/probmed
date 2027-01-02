# P_med Result Class

S7 class for P_med computation results.

## Usage

``` r
PmedResult(
  estimate = integer(0),
  ci_lower = integer(0),
  ci_upper = integer(0),
  ci_level = integer(0),
  method = character(0),
  n_boot = NA_integer_,
  boot_estimates = numeric(0),
  ie_estimate = NA_real_,
  ie_ci_lower = NA_real_,
  ie_ci_upper = NA_real_,
  ie_boot_estimates = numeric(0),
  x_ref = integer(0),
  x_value = integer(0),
  source_extract = NULL,
  converged = logical(0),
  diagnostics = list(),
  call = NULL,
  nie_estimate = NA_real_,
  nie_ci_lower = NA_real_,
  nie_ci_upper = NA_real_,
  nie_boot_estimates = numeric(0)
)
```

## Arguments

- estimate:

  Numeric: P_med point estimate

- ci_lower:

  Numeric: lower bound of confidence interval

- ci_upper:

  Numeric: upper bound of confidence interval

- ci_level:

  Numeric: confidence level (e.g., 0.95)

- method:

  Character: inference method used

- n_boot:

  Integer: number of bootstrap samples (NA if not bootstrap)

- boot_estimates:

  Numeric vector: bootstrap distribution (empty if not bootstrap)

- ie_estimate:

  Numeric: coefficient product `a * b` on the fitted models' scales. In
  additive linear models the indirect effect for the specified contrast
  is `a * b` times `(x_value - x_ref)`. With nonlinear links the product
  generally differs from the natural indirect effect on the response
  scale.

- ie_ci_lower:

  Numeric: lower bound of the product's confidence interval

- ie_ci_upper:

  Numeric: upper bound of the product's confidence interval

- ie_boot_estimates:

  Numeric vector: bootstrap distribution of the coefficient product

- x_ref:

  Numeric: reference treatment value

- x_value:

  Numeric: treatment value for contrast

- source_extract:

  medfit::MediationData or medfit::ParallelMediationData object: source
  of the estimates

- converged:

  Logical: did computation converge

- diagnostics:

  List: method-specific numerical interval diagnostics and the outcome
  of the refit check of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md):
  `refit_verified` (`TRUE`, or `NA` when the check could not run),
  `refit_reason`, `refit_vcov_agrees` and `refit_recorded` (`TRUE` when
  medfit recorded no offset and no weights other than 1). `evaluator`
  says how P_med was computed, `"exact"` or `"simulate"`, and, except
  for `"mbco"` and several mediators, `n_sim` is the number of simulated
  pairs (`NA` when exact). Results saved by versions before 0.9.0 have
  no `evaluator`; theirs were simulated, except for `"mbco"` and several
  mediators. For the parametric bootstrap with one mediator,
  `residual_sd` says for each Gaussian equation, `m` and `y`, whether
  its residual SD was `"drawn"` or `"fixed"` (since 0.13.0). With
  several mediators, `diagnostics$parallel` says how the residual
  correlation of the mediators was used: `residual_covariance` is
  `"data"`, `"model"` (the covariances of a lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  model), `"stated_zero"` (the model states a 0 for every pair) or
  `"independent"` (for `"mbco"` without stated zeros; else with the
  `reason` why the correlation is not available), and `draw_matrix`
  names the covariance matrix the default method drew from.
  `unstated_pairs` are the pairs that the model does not mention,
  `zero_pairs` those it holds at 0, and `zero_test_p` is the p-value of
  the test that compares these with the data.

- call:

  Call object: original function call

- nie_estimate:

  Numeric: natural indirect effect on the response scale,
  `E[Y(x, M(x))] - E[Y(x, M(x*))]`, for the contrast `x_value` against
  `x_ref`: a risk difference for a binary outcome, in the outcome's
  units for a Gaussian one. With an `X:M` term the outcome model holds
  the treatment at the level set by `outcome_treatment`. Results saved
  by versions before 0.8.0 do not have the `nie_*` properties.

- nie_ci_lower, nie_ci_upper:

  Numeric: bounds of its confidence interval; `NA` when no interval is
  reported. `diagnostics$nie` holds the `status` and, when a method that
  gives intervals reports none, the `reason`. The plug-in never has an
  interval: its status is `"none"`, with no reason. Parallel MBCO before
  0.12.0 never reported one (GitHub \#248). The article "Choosing a
  confidence interval" shows how often these intervals contain the true
  value in simulated data.

- nie_boot_estimates:

  Numeric vector: its bootstrap distribution, `NA` for a draw that is
  not valid (empty if not bootstrap)
