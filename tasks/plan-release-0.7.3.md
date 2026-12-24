# Release plan: probmed v0.7.3 (GitHub release only)

Requested by the author on 2026-12-24, first as a release branch and pull request into `main`, then as "finish the
release" with updated website documents. That covers the merge into `main`, the tag and the GitHub release once every
check is green. Not authorized: CRAN, win-builder, the pmed manuscript. Template: `tasks/plan-release-0.7.2.md`.

## Scope (`dev` `946d993` against `origin/main` `e0257e0`)

A patch release with one change, #233 (PR #237, follow-up PR #238), its two edited-extract fixes (T4), and corrections
to five articles from a website audit. `NAMESPACE` and `data/` do not change. Spec, evidence and reviews:
`tasks/plan-233-nonadditive-extract-terms.md`.

**Known, not in this release:** an extract without stored data can hide a term built from the factor behind the
treatment (NEWS, `?pmed-MediationData`; also in 0.7.2); a miscoded row in a dummy column hides such a term (also in
0.7.2); the constructed corner cases in spec rev 7; the two lavaan problems listed in the 0.7.2 plan.

## Steps

- [x] R0. `release/0.7.3` from `dev`; `dev` merged again after #238.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.3 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [x] R4. Local checks on this tree, with `rcmdcheck --as-cran`.
- [ ] R5. Pull request into `main`; hosted checks green.
- [x] R6. Adversarial reviews triaged (spec rev 7).
- [ ] R7. Merge with a merge commit and `--match-head-commit`.
- [ ] R8. Tag and GitHub release `v0.7.3`; close #233.
- [ ] R9. Live site and clean install.
- [ ] R10. Merge `main` back into `dev`, bump to `0.7.3.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- **R6:** two reviews of the first release branch found three gaps; fixed in #238. Two Codex passes on the fix; findings
  fixed or accepted in spec rev 7. A blind audit of the website sources found one wrong message and four gaps, all
  corrected in #238. No new article is needed: every exported function, method and data set has a page, and the
  missing reporting advice went into the interval article.
- **R4** on `ec7f77c` (later commits change only this record): suite 39 files, 8,130 pass, 0 fail, 1 expected skip (the
  release-version test outside a pull request into `main`, which passes in the no-skip run); `rcmdcheck --as-cran
  --no-manual` 0 errors, 0 warnings, 1 note (new submission); parity 0 accuracy FAIL, 0 DRIFT; release gate passed;
  no-skip gate 90 tests, none failed or skipped; both sites built and checked. Seeded calls: 59 of 59 identical to
  0.7.2 and 56 of 56 to 0.7.1. Grid: 3,542 additive runs unchanged, no additive model stopped.
