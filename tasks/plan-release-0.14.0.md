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
- [ ] Suite with `NOT_CRAN=true` and `rcmdcheck --as-cran` on the final commit.
- [ ] Release pull request into `main`; hosted checks green; merge.
- [ ] Tag, GitHub release, live site, clean install, merge back into `dev`.
