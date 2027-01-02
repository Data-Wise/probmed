# Plan: probmed 0.14.0

Specs, approved and built: `SPEC-stated-zero-covariance-sem-2027-01-01.md` (PR 302), `SPEC-0.14.0-2027-01-01.md` (PRs 303 and 304). Also PR 301 (a test within simulation error). Needs medfit 0.32.0, published on GitHub on 2027-01-01 (v0.32.0, fc1a3a78) and on r-universe.

**Authorized by the author on 2027-01-01:** the release pull request once medfit 0.32.0 is published, its merge into `main` once green, the tag and the GitHub release. The merge back into `dev` belongs to them. **Not authorized:** an admin override, CRAN, the manuscript.

CRAN has medfit 0.21.3, so `DESCRIPTION` has `Remotes: Data-Wise/medfit@v0.32.0`. It must go before a CRAN submission. Not `@*release`: pak finds 0.32.0 with it, `remotes` 0.3.2. Update the tag when a later probmed needs or is tested with a newer medfit.

## Checks

- [x] Parity (`scripts/parity-manuscript.R`): 0 accuracy FAIL, 2 DRIFT (both limits of the parametric bootstrap, as in 0.13.0).
- [x] `compare-builds.R` against 0.13.0, both with medfit 0.32.0: 332 calls, no difference. It has none of the lavaan models whose results change; the review compared about 75 models, and NEWS covers every change it saw.
- [x] Release review (fresh reviewer): PASS, four minor points. Fixed: an outdated list of `diagnostics$parallel`, an older message for standardized extracts, an outdated comment. Accepted: the fixed tag in `Remotes:`.
- [x] Local release gate (`scripts/release-gate.R` against `main`): passed.
- [x] medfit 0.32.0 is what `pak`, `remotes` and r-universe install.
- [x] Suite with `NOT_CRAN=true` and medfit 0.32.0 on 86aab020: 1,087 tests, 0 failures, 8 skipped. `rcmdcheck --as-cran`: 0 errors, 0 warnings, 1 note (new submission, `Remotes`).
- [x] Release pull request into `main` (PR 305); all nine hosted checks green on 86aab020, with medfit 0.32.0 installed from `Remotes:`.
- [x] Released 2027-01-02 on the author's word: merged as e194b9a2, tag and GitHub release v0.14.0. Live site shows 0.14.0; a clean install from the tag into an empty library brings medfit 0.32.0 and runs.

**For the next version**
- `"mbco"` with several mediators and correlated residuals.
- One mediator: a model that gives both residual variances the same label stops by mistake ("duplicate model columns", `R/support-guard.R`).
- The older drawing code for a medfit without the plot class can go: `DESCRIPTION` requires a medfit that has it.
