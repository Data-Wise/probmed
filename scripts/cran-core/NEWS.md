# probmed 0.5.0

* The core supports single-mediator models with Gaussian or binary responses.
  Use `pmed()` with formulas or a `MediationData` object from `extract_mediation()`.
* `PmedResult` reports the estimated score and optional bootstrap or
  likelihood-ratio intervals.
* Printed scores count ties as one half, including for binary outcomes.
* Requires `medfit` 0.21.3 or later.
