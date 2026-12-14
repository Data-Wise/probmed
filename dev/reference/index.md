# Package index

## Core Functions

Primary functions for computing P_med and extracting mediation
structures from fitted statistical models.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  : Compute P_med: Probabilistic Effect Size for Mediation
- [`pmed-formula`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
  : Compute P_med from Formula
- [`pmed-MediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-MediationData.md)
  : Compute P_med from MediationData
- [`extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  : Re-export extract_mediation from medfit

## Modern estimands

Cross-fitted, influence-function-based estimators beyond the core P_med:
the gauge residual (W = R/OE, with weak-identification gates),
incremental P_med, the Sobol variance-scale and Wasserstein versions,
and the scale-indexed rg-flow proportion mediated with cluster-robust
inference.

- [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md)
  : Gauge-Calibrated Proportion Mediated

- [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md)
  : Incremental Mediated Elasticity Curve

- [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
  : Additive Bias Sensitivity for the Incremental Mediated Elasticity

- [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md)
  : Sobol / Variance-Scale Proportion Mediated

- [`sobol_from_theta()`](https://data-wise.github.io/probmed/dev/reference/sobol_from_theta.md)
  : Map corner means to the Sobol variance decomposition

- [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md)
  : Wasserstein / Transport-Scale Proportion Mediated

- [`pmedW_dr()`](https://data-wise.github.io/probmed/dev/reference/pmedW_dr.md)
  : Doubly-Robust Wasserstein Proportion Mediated

- [`pmedW_md()`](https://data-wise.github.io/probmed/dev/reference/pmedW_md.md)
  : Multivariate Wasserstein Proportion Mediated

- [`sinkhorn_div()`](https://data-wise.github.io/probmed/dev/reference/sinkhorn_div.md)
  : Debiased Sinkhorn Divergence

- [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md)
  : Paired contrast of the proportion mediated between two scales

- [`rg_coarse_grain()`](https://data-wise.github.io/probmed/dev/reference/rg_coarse_grain.md)
  :

  Coarse-grain multilevel data to aggregation scale `m`

- [`g_hat_eif()`](https://data-wise.github.io/probmed/dev/reference/g_hat_eif.md)
  : Efficient-influence-function estimator of the scale-indexed
  proportion mediated

## Sensitivity analysis

Additive bias thresholds for mean-based shares and scenario analyses for
the probability of mediated shift under residual correlation or
cross-world coupling.

- [`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md)
  : Sensitivity Analyses in probmed
- [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  : Catalog of Sensitivity Analyses
- [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
  : Describe a Sensitivity Result
- [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
  : Additive Bias Sensitivity for an Indirect-to-Total Ratio
- [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  : Sensitivity of the Probability of Mediated Shift

## S7 Class Definitions

Formal class structures for mediation analysis objects. These classes
define the object-oriented architecture of the package.

- [`PmedResult()`](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  : P_med Result Class
- [`GaugePmedResult()`](https://data-wise.github.io/probmed/dev/reference/GaugePmedResult.md)
  : Gauge-Calibrated Proportion Mediated Result
- [`IncrPmedResult()`](https://data-wise.github.io/probmed/dev/reference/IncrPmedResult.md)
  : Incremental Mediated Elasticity Result
- [`SobolPmedResult()`](https://data-wise.github.io/probmed/dev/reference/SobolPmedResult.md)
  : Sobol / Variance-Scale Proportion Mediated Result
- [`WassersteinPmedResult()`](https://data-wise.github.io/probmed/dev/reference/WassersteinPmedResult.md)
  : Wasserstein / Transport-Scale Proportion Mediated Result
- [`RgFlowResult()`](https://data-wise.github.io/probmed/dev/reference/RgFlowResult.md)
  : Renormalization-Group Flow of the Proportion Mediated
- [`PmedSensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedSensitivity.md)
  : Sensitivity Result for an Indirect-to-Total Ratio
- [`PmedProbabilitySensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  : Result class for probability-of-mediated-shift sensitivity

## Methods and Utilities

Generic methods for working with probmed objects, including print,
summary, and visualization functions.

- [`print-PmedResult`](https://data-wise.github.io/probmed/dev/reference/print-PmedResult.md)
  : Print PmedResult
- [`summary-PmedResult`](https://data-wise.github.io/probmed/dev/reference/summary-PmedResult.md)
  : Summary Method
- [`plot()`](https://data-wise.github.io/probmed/dev/reference/plot-PmedProbabilitySensitivity.md)
  : Plot a probability-sensitivity result
- [`plot-PmedResult`](https://data-wise.github.io/probmed/dev/reference/plot-PmedResult.md)
  : Plot Bootstrap Distribution

## Datasets

Reference data shipped with the package.

- [`multilevel_designs`](https://data-wise.github.io/probmed/dev/reference/multilevel_designs.md)
  : Design metadata for candidate multilevel studies

## Internal Functions

Low-level computational functions. These functions are exported for
transparency but are not intended for direct use by end users.

- [`GaugePmedResult()`](https://data-wise.github.io/probmed/dev/reference/GaugePmedResult.md)
  : Gauge-Calibrated Proportion Mediated Result

- [`IncrPmedResult()`](https://data-wise.github.io/probmed/dev/reference/IncrPmedResult.md)
  : Incremental Mediated Elasticity Result

- [`PmedProbabilitySensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  : Result class for probability-of-mediated-shift sensitivity

- [`PmedResult()`](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  : P_med Result Class

- [`PmedSensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedSensitivity.md)
  : Sensitivity Result for an Indirect-to-Total Ratio

- [`RgFlowResult()`](https://data-wise.github.io/probmed/dev/reference/RgFlowResult.md)
  : Renormalization-Group Flow of the Proportion Mediated

- [`SobolPmedResult()`](https://data-wise.github.io/probmed/dev/reference/SobolPmedResult.md)
  : Sobol / Variance-Scale Proportion Mediated Result

- [`WassersteinPmedResult()`](https://data-wise.github.io/probmed/dev/reference/WassersteinPmedResult.md)
  : Wasserstein / Transport-Scale Proportion Mediated Result

- [`extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  : Re-export extract_mediation from medfit

- [`g_hat_eif()`](https://data-wise.github.io/probmed/dev/reference/g_hat_eif.md)
  : Efficient-influence-function estimator of the scale-indexed
  proportion mediated

- [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md)
  : Incremental Mediated Elasticity Curve

- [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
  : Additive Bias Sensitivity for the Incremental Mediated Elasticity

- [`multilevel_designs`](https://data-wise.github.io/probmed/dev/reference/multilevel_designs.md)
  : Design metadata for candidate multilevel studies

- [`plot()`](https://data-wise.github.io/probmed/dev/reference/plot-PmedProbabilitySensitivity.md)
  : Plot a probability-sensitivity result

- [`plot-PmedResult`](https://data-wise.github.io/probmed/dev/reference/plot-PmedResult.md)
  : Plot Bootstrap Distribution

- [`pmed-MediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-MediationData.md)
  : Compute P_med from MediationData

- [`pmed-ParallelMediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-ParallelMediationData.md)
  : Compute parallel (joint) P_med from a ParallelMediationData object

- [`pmed-formula`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
  : Compute P_med from Formula

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  : Compute P_med: Probabilistic Effect Size for Mediation

- [`pmedW_dr()`](https://data-wise.github.io/probmed/dev/reference/pmedW_dr.md)
  : Doubly-Robust Wasserstein Proportion Mediated

- [`pmedW_md()`](https://data-wise.github.io/probmed/dev/reference/pmedW_md.md)
  : Multivariate Wasserstein Proportion Mediated

- [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  : Sensitivity of the Probability of Mediated Shift

- [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
  : Additive Bias Sensitivity for an Indirect-to-Total Ratio

- [`print-PmedResult`](https://data-wise.github.io/probmed/dev/reference/print-PmedResult.md)
  : Print PmedResult

- [`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md)
  : Sensitivity Analyses in probmed

- [`rg_coarse_grain()`](https://data-wise.github.io/probmed/dev/reference/rg_coarse_grain.md)
  :

  Coarse-grain multilevel data to aggregation scale `m`

- [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md)
  : Paired contrast of the proportion mediated between two scales

- [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  : Catalog of Sensitivity Analyses

- [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
  : Describe a Sensitivity Result

- [`sinkhorn_div()`](https://data-wise.github.io/probmed/dev/reference/sinkhorn_div.md)
  : Debiased Sinkhorn Divergence

- [`sobol_from_theta()`](https://data-wise.github.io/probmed/dev/reference/sobol_from_theta.md)
  : Map corner means to the Sobol variance decomposition

- [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md)
  : Sobol / Variance-Scale Proportion Mediated

- [`summary-PmedResult`](https://data-wise.github.io/probmed/dev/reference/summary-PmedResult.md)
  : Summary Method

- [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md)
  : Gauge-Calibrated Proportion Mediated

- [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md)
  : Wasserstein / Transport-Scale Proportion Mediated

- [`.check_controls()`](https://data-wise.github.io/probmed/dev/reference/dot-check_controls.md)
  : Validate the numerical controls shared by every method

- [`.check_formula_data_complete()`](https://data-wise.github.io/probmed/dev/reference/dot-check_formula_data_complete.md)
  : Reject missing values in the user's data before any model is fitted

- [`.check_original_separation()`](https://data-wise.github.io/probmed/dev/reference/dot-check_original_separation.md)
  : Stop if the original fit of a binary equation is separated

- [`.check_supported_data()`](https://data-wise.github.io/probmed/dev/reference/dot-check_supported_data.md)
  : Data-level checks: missing rows, variable types, binary responses

- [`.check_supported_extract()`](https://data-wise.github.io/probmed/dev/reference/dot-check_supported_extract.md)
  : Validate an extracted single-mediator model before computation

- [`.check_supported_formulas()`](https://data-wise.github.io/probmed/dev/reference/dot-check_supported_formulas.md)
  : Reject structures a formula would fit but the core cannot represent

- [`.covariate_terms()`](https://data-wise.github.io/probmed/dev/reference/dot-covariate_terms.md)
  : Covariates the model uses beyond the treatment and mediator

- [`.crn_uniforms()`](https://data-wise.github.io/probmed/dev/reference/dot-crn_uniforms.md)
  :

  Uniforms for common random numbers in
  [`.pmed_core_simple()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_core_simple.md)

- [`.design_column()`](https://data-wise.github.io/probmed/dev/reference/dot-design_column.md)
  : Rebuild one model-matrix column from the stored data

- [`.design_matrices()`](https://data-wise.github.io/probmed/dev/reference/dot-design_matrices.md)
  : Rebuild the mediator and outcome design matrices of an extracted
  model

- [`.detect_separation()`](https://data-wise.github.io/probmed/dev/reference/dot-detect_separation.md)
  : Deterministic separation check for a binary-response design

- [`.extract_separation()`](https://data-wise.github.io/probmed/dev/reference/dot-extract_separation.md)
  : Separation status of an extracted model's binary equations

- [`.factor_dummy_sources()`](https://data-wise.github.io/probmed/dev/reference/dot-factor_dummy_sources.md)
  :

  Categorical variables whose `<variable><level>` dummy name equals
  `label`

- [`.family_label()`](https://data-wise.github.io/probmed/dev/reference/dot-family_label.md)
  : Describe a family for an error message

- [`.is_gaussian()`](https://data-wise.github.io/probmed/dev/reference/dot-is_gaussian.md)
  : Is a family Gaussian (NULL is treated as Gaussian)?

- [`.label_vars()`](https://data-wise.github.io/probmed/dev/reference/dot-label_vars.md)
  : Data variables a model-matrix column label refers to

- [`.mbco_branch_lr()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_branch_lr.md)
  : Branch likelihood-ratio statistics for H0: a = 0 and H0: b = 0

- [`.mbco_fit_pmed()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_fit_pmed.md)
  : Signed Gaussian P_med profile with positive variance coordinates

- [`.mbco_gll()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_gll.md)
  : Gaussian profile log-likelihood given SSE, variance V, and n rows.

- [`.mbco_invert()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_invert.md)
  : Invert an LR test: find where excess(t) = LR(t) - crit crosses zero.

- [`.mbco_invert_verified()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_invert_verified.md)
  : Verified bounded-resolution LR inversion for single-mediator models

- [`.mbco_ll_constrained_ie()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_ll_constrained_ie.md)
  :

  Maximized log-likelihood under the constraint `a*b` = ie0

- [`.mbco_ll_constrained_ie_parallel()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_ll_constrained_ie_parallel.md)
  : Maximized log-likelihood under the constraint sum(a\*b) = ie0
  (parallel).

- [`.mbco_ll_constrained_pmed()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_ll_constrained_pmed.md)
  : Maximized log-likelihood under the constraint P_med = pnorm(qstar).

- [`.mbco_ll_constrained_pmed_parallel()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_ll_constrained_pmed_parallel.md)
  : Maximized log-likelihood under the constraint joint P_med =
  pnorm(qstar).

- [`.mbco_ll_null()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_ll_null.md)
  : Gaussian exact-null union likelihood

- [`.mbco_lr_at()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_lr_at.md)
  : Profile LR statistic for H0: P_med = p (single-mediator Gaussian
  MBCO)

- [`.mbco_nlopt()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_nlopt.md)
  :

  One nloptr run in the [`optim()`](https://rdrr.io/r/stats/optim.html)
  result shape

- [`.mbco_optim()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_optim.md)
  : Convergence-checked nloptr minimizer with one deterministic fallback

- [`.mbco_parallel_ll()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_parallel_ll.md)
  : Joint Gaussian log-likelihood for the parallel free model at given
  params.

- [`.mbco_parallel_optim_best()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_parallel_optim_best.md)
  :

  Run Nelder-Mead from several starts, returning the best maximized
  log-likelihood (`-min value`), or NA if every start fails / is
  penalized.

- [`.mbco_parallel_starts()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_parallel_starts.md)
  : Deterministic perturbed warm starts for the parallel MBCO
  optimizers.

- [`.mbco_prep()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_prep.md)
  : Build design matrices and free-fit summaries for the MBCO
  optimization.

- [`.mbco_prep_parallel()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_prep_parallel.md)
  : Build design matrices and free-fit summaries for the parallel MBCO
  fit.

- [`.mbco_quadratic()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_quadratic.md)
  : Cached quadratic residual sum of squares for fixed nuisance designs

- [`.mbco_sse()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_sse.md)
  : Evaluate a precomputed residual quadratic

- [`.named_or()`](https://data-wise.github.io/probmed/dev/reference/dot-named_or.md)
  : Look up a named coefficient, returning a default when absent

- [`.needs_standardization()`](https://data-wise.github.io/probmed/dev/reference/dot-needs_standardization.md)
  : Does this model need covariate standardization?

- [`.offending_terms()`](https://data-wise.github.io/probmed/dev/reference/dot-offending_terms.md)
  : Model terms that involve a variable other than as its own main
  effect

- [`.ols_sse()`](https://data-wise.github.io/probmed/dev/reference/dot-ols_sse.md)
  : Residual sum of squares of an OLS fit of y on design matrix D.

- [`.pmed_compute()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_compute.md)
  : Core P_med Computation Dispatcher

- [`.pmed_compute_parallel()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_compute_parallel.md)
  : Dispatch parallel (joint) P_med by inference method.

- [`.pmed_core_simple()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_core_simple.md)
  : Simple P_med Core Computation

- [`.pmed_mbco()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_mbco.md)
  : MBCO Confidence Interval for P_med (Gaussian single-mediator model)

- [`.pmed_model_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_model_boot.md)
  : Model-based response bootstrap for P_med (opt-in)

- [`.pmed_nonparametric_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_nonparametric_boot.md)
  : Nonparametric Bootstrap for P_med

- [`.pmed_parallel_boot_result()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_boot_result.md)
  :

  Assemble a bootstrap `PmedResult` (shared by both parallel
  bootstraps).

- [`.pmed_parallel_closed()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_closed.md)
  : Closed-form joint P_med for parallel mediators (Gaussian).

- [`.pmed_parallel_coef_names()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_coef_names.md)
  :

  Names of the structural coefficients (a_j, b_j) in the parallel
  estimates vector / vcov. Uses the structural aliases `a{j}` / `b{j}`,
  which BOTH the lm/glm and lavaan medfit extractors expose (with full
  vcov rows) – unlike the source-specific `m{j}_<tx>` / `y_<mediator_j>`
  names, which exist only in the lm/glm extractor and would break the
  parametric bootstrap on a lavaan extract.

- [`.pmed_parallel_mbco()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_mbco.md)
  : MBCO confidence interval for parallel joint P_med (Gaussian).

- [`.pmed_parallel_nonparametric_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_nonparametric_boot.md)
  : Nonparametric bootstrap for parallel joint P_med.

- [`.pmed_parallel_parametric_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_parametric_boot.md)
  : Parametric bootstrap for parallel joint P_med.

- [`.pmed_parallel_plugin()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_plugin.md)
  : Plugin (point estimate only) for parallel joint P_med.

- [`.pmed_parallel_require_gaussian()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parallel_require_gaussian.md)
  : Require a Gaussian parallel extract (finite residual SDs present).

- [`.pmed_parametric_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_parametric_boot.md)
  : Parametric Bootstrap for P_med

- [`.pmed_plugin()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_plugin.md)
  : Plugin Estimator (Point Estimate Only)

- [`.pps_assemble_m1()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_assemble_m1.md)
  : Assemble Method 1 results

- [`.pps_assemble_m2()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_assemble_m2.md)
  : Assemble Method 2 results

- [`.pps_check_eligible()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_check_eligible.md)
  : Eligibility checks (spec "Eligibility"); errors before any
  computation

- [`.pps_check_params()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_check_params.md)
  : Validate the fitted parameters used by the Method 1 / 2 formulas

- [`.pps_choice()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_choice.md)
  : Resolve a choice argument whose default is the full choice vector

- [`.pps_default_scenarios()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_default_scenarios.md)
  :

  Default Method 2 scenario grid: 21 x 21 points on `[-1, 1]^2`

- [`.pps_draw()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_draw.md)
  : Draw a plot specification with base graphics

- [`.pps_fmt_range()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_fmt_range.md)
  : Format an interval with endpoint-inclusion brackets

- [`.pps_gaussian_identity()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_gaussian_identity.md)
  : Is a family absent, empty or Gaussian with identity link?

- [`.pps_held_value()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_held_value.md)
  :

  Treatment value held fixed under `held_arm`

- [`.pps_limits()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_limits.md)
  : Padded y or x limits that never collapse to a point

- [`.pps_m1_p()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_p.md)
  :

  Method 1 probability `P(rho)` (`lower = TRUE` returns `1 - P`)

- [`.pps_m1_p0()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_p0.md)
  :

  Independence reference `P0` (`lower = TRUE` returns `1 - P0` without
  cancellation)

- [`.pps_m1_range()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_range.md)
  : Attainable range of Method 1 on the probability scale

- [`.pps_m1_roots()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_roots.md)
  :

  Roots of `P(rho) = t` (data frame with `rho`, `crosses`)

- [`.pps_m1_z()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_z.md)
  :

  Method 1 z-score as a function of `rho` in (-1, 1)

- [`.pps_m1_zu()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m1_zu.md)
  :

  Method 1 z-score on the `u = rho / sqrt(1 - rho^2)` scale

- [`.pps_m2_check_rho()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_check_rho.md)
  : Validate and recycle a pair of Method 2 correlation vectors

- [`.pps_m2_curve()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_curve.md)
  :

  Level-`t` curve of Method 2: `rho_y` as a function of `rho_m`

- [`.pps_m2_degenerate()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_degenerate.md)
  : Where is the Method 2 variance exactly zero?

- [`.pps_m2_p()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_p.md)
  :

  Method 2 probability over paired `(rho_m, rho_y)` (`lower = TRUE`:
  `1 - P`)

- [`.pps_m2_range()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_range.md)
  : Attainable range of Method 2 on the probability scale

- [`.pps_m2_v()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_m2_v.md)
  : Variance of the mediated shift under Method 2

- [`.pps_plot_spec()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_plot_spec.md)
  :

  Plot specification: everything
  [`plot()`](https://rdrr.io/r/graphics/plot.default.html) draws, as
  data

- [`.pps_prepare()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_prepare.md)
  : Fitted parameters and contrast for the sensitivity analysis

- [`.pps_regular_grid()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_regular_grid.md)
  :

  Complete rectangular grid of Method 2 scenarios for `contour`

- [`.pps_unweighted_check()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_unweighted_check.md)
  : Does the extract reproduce an unweighted OLS fit of its stored data?

- [`.pps_validate_args()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_validate_args.md)
  :

  Validate the user-facing controls of
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)

- [`.pps_validate_slots()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_validate_slots.md)
  : Structural checks of the stored results (used by the S7 validator)

- [`.qr_sse()`](https://data-wise.github.io/probmed/dev/reference/dot-qr_sse.md)
  : Residual sum of squares against a precomputed QR decomposition.

- [`.split_coefs()`](https://data-wise.github.io/probmed/dev/reference/dot-split_coefs.md)
  : Split a joint coefficient vector into mediator and outcome parts

- [`.std_for()`](https://data-wise.github.io/probmed/dev/reference/dot-std_for.md)
  : Standardization inputs for one coefficient vector, or NULLs if not
  needed

- [`.std_linear_predictors()`](https://data-wise.github.io/probmed/dev/reference/dot-std_linear_predictors.md)
  : Per-row covariate linear predictors at x = 0 and m = 0

- [`.supported_family()`](https://data-wise.github.io/probmed/dev/reference/dot-supported_family.md)
  : Is a (family, link) pair one the core can simulate?

- [`lm_class`](https://data-wise.github.io/probmed/dev/reference/lm_class.md)
  : S3 Class Wrappers for S7

- [`` `%||%` ``](https://data-wise.github.io/probmed/dev/reference/null-coalesce.md)
  : Null coalescing operator

- [`probmed-package`](https://data-wise.github.io/probmed/dev/reference/probmed-package.md)
  [`probmed`](https://data-wise.github.io/probmed/dev/reference/probmed-package.md)
  : probmed: Probabilistic Effect Sizes for Causal Mediation Analysis

- [`standardize`](https://data-wise.github.io/probmed/dev/reference/standardize.md)
  : Observed-sample covariate standardization

- [`support-guard`](https://data-wise.github.io/probmed/dev/reference/support-guard.md)
  : Supported-model guard for single-mediator P_med
