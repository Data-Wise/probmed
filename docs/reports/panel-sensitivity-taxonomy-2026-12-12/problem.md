# Problem: how should probmed tell sensitivity analyses apart, now and later?

You are a design seat. Read-only: do not edit any file. Return your answer as text.
Do not assume the current approach is right; design from the problem below.

## Context (hard facts, verified in the repo or manuscript)
- probmed (R, S7 classes) estimates P_med, a probabilistic effect size for causal mediation. The manuscript
  (~/projects/research/pmed/pmed.qmd) labels five identification assumptions: A1 sequential ignorability
  (treatment-outcome and mediator-outcome unconfoundedness given C); A2 (pairwise / joint form; its model-level
  content is the between-equation residual correlation rho = Cor(e_M, e_Y)); A3, A4 (the usual NIE bundle);
  A5 cross-world joint independence, two parts: (i) M(1) indep M(0) | C, (ii) Y(1,M(1)) indep Y(1,M(0)) | M(1), M(0), C.
  P_med depends on the JOINT law of two cross-world outcomes; NIE depends only on the marginals.
- Today the package exports three sensitivity surfaces, with no shared type, vocabulary or index:
  1. `pmed_sensitivity()` -> `PmedSensitivity`: additive bias b on the numerator of the indirect/total RATIO
     (mean-based, "M-Y confounding, A4"); bias grid, tipping points, optional E-value. Its docs say the
     manuscript's A2/A5 analyses are out of scope.
  2. `incr_sensitivity()`: runs (1) row-wise over an incremental-P_med curve.
  3. `pmed_probability_sensitivity(fit, method = "residual_correlation" | "gaussian_cross_world", ...)` ->
     `PmedProbabilitySensitivity` (just merged, #76/#79): method 1 varies rho (A2 / M-Y confounding) but
     evaluates the two-draw probability UNDER A5; method 2 keeps fitted marginals and relaxes A5 via cross-world
     couplings (rho_m, rho_y). Both are scenario analyses on one estimand (P_med, Gaussian additive model,
     unweighted lm), output: scenario table, tipping/crossings, attainable range, plot.
- Sibling packages: medrobust (measurement-error / misclassification bounds), medfit (model extraction),
  RMediation, medsim. Other probmed estimands (ward_residual, incr_pmed, sobol_pmed, wasserstein_pmed,
  rg_flow_contrast) have no sensitivity analysis yet.
- A `production` branch ships a CRAN-bound core (pmed() only); modern estimands stay experimental. S7 classes;
  R >= 4.1; no CRAN submission is authorized. Plan changes must not break the exported signature of existing
  functions without a deprecation path.

## The question
How do we distinguish types of sensitivity analysis (confounding / A2, A4 M-Y bias, A5 cross-world coupling,
and future ones: A1 treatment confounding, measurement error, positivity, non-Gaussian / interaction model
misspecification, estimand-specific ones) so that a user can tell WHICH assumption is being relaxed, ON WHICH
estimand, with WHICH parameterization, and so that a new type is cheap to add? Cover: naming, class/type
structure, a vocabulary or registry, a discovery/dispatcher surface, documentation, and what to do with the
three existing functions.

## Success criteria (numbered; address each)
1. Each analysis states, machine-readably, the assumption relaxed (A1..A5, parametric), the estimand, the
   sensitivity parameter and its scale, and the output kind (tipping point / trace / range / E-value).
2. No result mislabels itself (e.g. rho is the A2 parameter but method 1 is evaluated under A5; the object must
   say so).
3. Adding a type later touches few files and needs no change to existing exported signatures.
4. A user can discover "what sensitivity analyses exist for my assumption/estimand" without reading three help
   pages.
5. Results of different types are comparable where that is honest (e.g. a common tipping-point summary) and
   explicitly not comparable where it is not.
6. Compatible with the CRAN-core split, S7, and a deprecation path for existing names.
7. Small: the smallest structure that meets 1-6; say what you refuse to build.

## Incidents (real, from this repo's history)
See incidents.md.
