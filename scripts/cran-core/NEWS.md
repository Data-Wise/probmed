# probmed 0.5.0

First CRAN release. It contains the core of the 0.4.x line: the single-mediator `pmed()` and its
`PmedResult` class.

* `pmed()` computes P_med for Gaussian and binary mediators and outcomes with covariates, from
  formulas or from a `medfit::MediationData` object (`extract_mediation()` is re-exported).
* Inference methods: `"plugin"`, `"parametric_bootstrap"`, `"nonparametric_bootstrap"`, `"mbco"`
  (deterministic likelihood-ratio interval for Gaussian models) and `"model_bootstrap"`.
* The core excludes sensitivity analyses, simulation scripts and research results.
* Requires `medfit` 0.21.3 or later.
* The experimental estimators and parallel mediation that appeared in the GitHub-only releases 0.3.0
  to 0.4.2 are not part of this CRAN release. Those GitHub releases remain available at
  <https://github.com/Data-Wise/probmed/releases>; this release does not remove or replace them.
