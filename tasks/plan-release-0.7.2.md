# Release plan: probmed v0.7.2 (GitHub release only)

Requested by the author on 2026-12-23. The request covers the release branch, the version bump and the pull request
into `main`. Merging it, the tag and the GitHub release wait for the author. Not authorized: CRAN, win-builder, the
pmed manuscript. Template: `tasks/plan-release-0.7.1.md`.

## Scope (`dev` `5b6b0c5` against `origin/main` `dcb2102`)

A patch release. `NAMESPACE` and `data/` do not add or remove a name.

- #216 (PR #232): every extract marked `X:M` gets the strict refit check.
- #218, #219, #223 (PR #234): parallel extracts are checked; terms and hand-built products that give a wrong P_med stop;
  text from the data is never run as code; checks no longer move the random-number stream.
- #228 (PR #229): `weights`, `offset` or `subset` passed to `pmed()` stops.
- #221 (PR #227) and `5b6b0c5`: medfit article, website and help corrections.

**Known, not in this release (0.7.3):** #233 (non-additive terms in single-mediator extracts) and the two edited-extract
gaps in T4 of `tasks/plan-233-nonadditive-extract-terms.md`. All are also in 0.7.1; NEWS and `?pmed-MediationData` state
#233. Two lavaan problems, stated in the articles: a standardized extract gets the unstandardized P_med from the
nonparametric bootstrap, and `model_bootstrap` gives no interval with covariates.

## Steps

- [x] R0. `release/0.7.2` from `dev`.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.2 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [x] R4. Local checks on this tree.
- [x] R5. Pull request into `main`; hosted checks green.
- [x] R6. Adversarial review triaged.
- [x] R7. Merge with a merge commit and `--match-head-commit` (author).
- [x] R8. Tag and GitHub release `v0.7.2` (author); close #216, #218, #219, #223 and #228 as each applies.
- [x] R9. Live site and clean install.
- [x] R10. Merge `main` back into `dev`, bump to `0.7.2.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- R6 (2026-12-23, Codex on `dev` `5b6b0c5` against `origin/main` `dcb2102`): needs attention, three high findings, all
  already planned for 0.7.3 (#233 and T4) and all present in 0.7.1. Accepted as known limitations of this release by
  the author's decision to release.
- R4 (2026-12-23, `6c52bd5`, macOS arm64): full suite with `NOT_CRAN=true` in five parts, 38 files, 7,779 expectations
  passed, 0 failed, 1 skipped (`test-release-version.R`, which passed in the no-skip run), 13 warnings (the intended
  lavaan parallel notice); no-skip runner "90 tests in 6 files: none failed or skipped"; "Release gate passed.";
  `rcmdcheck --no-manual` 0/0/0; `parity-manuscript.R` 0 accuracy FAIL, 0 DRIFT; both site flavors "Built-site checks
  passed."
- R5, first run (2026-12-23, `2fd4b29`): hosted R-CMD-check failed on all five platforms with one warning, "'::' or
  ':::' import not declared from: 'withr'" (read on four; the devel message was not read). `test-label-text.R` (#234)
  uses `withr`, which `DESCRIPTION` did not list. Fix: `withr` in `Suggests`. The R4 `rcmdcheck` ran without `--as-cran`
  and did not report it; `rcmdcheck --as-cran --no-tests` gives 1 warning before the fix and 0/0/0 after. Use
  `--as-cran` in R4 from now on.
- Invariance against 0.7.1 (run at `a10d557`; only roxygen comments changed in `R/` since): 1,104 calls, no returned
  value changed; 93 calls that stopped by mistake now run; 2 now stop on purpose.
- R5, second run: all eight hosted checks passed on `812c95f`.
- R7 (2026-12-23, author's go-ahead): PR #235 merged into `main` as `e0257e0` with a merge commit
  (`--match-head-commit`); the tree equals `812c95f`; the pkgdown run on `main` passed.
- R8: tag `v0.7.2` and the GitHub release made from `e0257e0`, notes from NEWS. #218 and #223 closed (#216, #221 and
  #228 were closed before); #219 open for lavaan `sampling.weights`.
- R9: the live site serves 0.7.2 and all 172 sitemap URLs return 200. A clean install of the release tarball reports
  0.7.2; a seeded additive fit records `refit_verified = TRUE` (0.5485); a hand-built `X*M` column, `weights` passed to
  `pmed()` and a weighted parallel extract stop; the unweighted parallel extract runs.
- R10: `release/post-0.7.2-dev-bump` returns `main` to `dev`, bumps to `0.7.2.9000`, and updates the `CLAUDE.md`
  Version line and `.STATUS`.
