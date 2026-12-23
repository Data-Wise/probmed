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
- [ ] R4. Local checks on this tree.
- [ ] R5. Pull request into `main`; hosted checks green.
- [ ] R6. Adversarial review triaged.
- [ ] R7. Merge with a merge commit and `--match-head-commit` (author).
- [ ] R8. Tag and GitHub release `v0.7.2` (author); close #216, #218, #219, #223 and #228 as each applies.
- [ ] R9. Live site and clean install.
- [ ] R10. Merge `main` back into `dev`, bump to `0.7.2.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- R6 (2026-12-23, Codex on `dev` `5b6b0c5` against `origin/main` `dcb2102`): needs attention, three high findings, all
  already planned for 0.7.3 (#233 and T4) and all present in 0.7.1. Accepted as known limitations of this release by
  the author's decision to release.
