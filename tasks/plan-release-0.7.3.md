# Release plan: probmed v0.7.3 (GitHub release only)

Requested by the author on 2026-12-24. The request covers the release branch, the version bump and the pull request
into `main`. Merging it, the tag and the GitHub release wait for the author. Not authorized: CRAN, win-builder, the
pmed manuscript. Template: `tasks/plan-release-0.7.2.md`.

## Scope (`dev` `97cf648` against `origin/main` `e0257e0`)

A patch release with one change, #233 (PR #237), and its two edited-extract fixes (T4). `NAMESPACE` and `data/` do not
change. Spec, evidence and reviews: `tasks/plan-233-nonadditive-extract-terms.md`.

**Known, not in this release:** an extract without stored data can hide a term built from the factor behind the
treatment (stated in NEWS and `?pmed-MediationData`; also in 0.7.2). The two lavaan problems listed in the 0.7.2 plan.

## Steps

- [x] R0. `release/0.7.3` from `dev`.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.3 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [ ] R4. Local checks on this tree, with `rcmdcheck --as-cran`.
- [ ] R5. Pull request into `main`; hosted checks green.
- [ ] R6. Adversarial review triaged.
- [ ] R7. Merge with a merge commit and `--match-head-commit` (author).
- [ ] R8. Tag and GitHub release `v0.7.3` (author); close #233.
- [ ] R9. Live site and clean install.
- [ ] R10. Merge `main` back into `dev`, bump to `0.7.3.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record
