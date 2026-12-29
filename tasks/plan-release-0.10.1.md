# Release plan: probmed v0.10.1 (GitHub release only)

One change: the draws of the default bootstrap (`tasks/SPEC-bootstrap-draws-2026-12-27.md`, merged as PR 282). The author asked for the release pull request on 2026-12-28.

**Not authorized:** the merge into `main`, the tag, the GitHub release and CRAN without the author's word.

- [x] Version 0.10.1 in `DESCRIPTION` and `NEWS.md`.
- [x] Suite with the current medfit and with CRAN's; `rcmdcheck --as-cran`; release gate; both sites; `Rscript scripts/parity-manuscript.R`; `compare-builds.R` against 0.10.0, where only results of the default method may differ.
  - Results on macOS, 2026-12-28, S7 1.0.1 (R code of 1526ddb4; only NEWS and plans changed after it). Suite: 51 files, 914 tests, 0 failed with medfit 0.29.0 (12,902 passed, 1 skipped) and 0.21.3 (11,808 passed, 21 skipped; built from medfit's tag, because the download from CRAN failed).
    `rcmdcheck --as-cran --no-manual`: 0 errors, 0 warnings, 0 notes. Release gate, both sites and the 92 release tests pass. Parity: 0 accuracy FAIL, 2 DRIFT (the two default-bootstrap limits, as expected).
    `compare-builds.R` against 0.10.0: 332 calls, 53 differ, all of the default method; no call changed between a result and a stop.
- [x] Review of the whole change since 0.10.0. No fault in the code. NEWS was too narrow (several mediators in lavaan fits, extreme means in Gaussian models, the mediator in the known problem, the advice to switch methods); corrected and rechecked: PASS.
- [ ] Pull request into `main`, hosted checks green.
- [ ] Merge, tag, GitHub release, live site and clean install, merge back into `dev`. Each waits for the author.
