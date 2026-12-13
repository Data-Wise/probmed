# probmed 0.5.0

* The four guides now build without Quarto.
* The core now declares its MBCO optimizer, nloptr, as a direct dependency.
* The core supports single-mediator models with Gaussian or binary responses.
  Use `pmed()` with formulas or a `MediationData` object from `extract_mediation()`.
* `PmedResult` reports the estimated score and optional bootstrap or
  likelihood-ratio intervals.
* The printed interpretation now explains that ties count as one half.
  Estimates are unchanged.
* This core excludes experimental estimators and support for multiple mediators
  from earlier GitHub versions. Those [releases](https://github.com/Data-Wise/probmed/releases)
  remain available.
* Requires `medfit` 0.21.3 or later.
