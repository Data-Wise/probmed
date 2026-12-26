# Release plan: probmed v0.7.5 (GitHub release only)

Requested by the author on 2026-12-25 as a release pull request into `main`. The author authorized the merge once checks are green, the tag, the GitHub release, closing #251 and the merge back into `dev` later that day. Not authorized: CRAN, win-builder, the pmed manuscript. Template: `tasks/plan-release-0.7.4.md`.

## Scope (`dev` `20aa9ae` against `origin/main` `abb6632`)

A patch release with the four fixes of PR #252 (#251, #248 for one mediator, a warning for #247, the refit warning for #219 and
#243) and a stop in `mbco` for an SEM that fixes the a or b path. `NAMESPACE` and `data/` do not change. Proposal and
as-built record: `tasks/PROPOSAL-0.7.5-2026-12-25.md`. Users must rerun some one-mediator `mbco` results (NEWS).

**Known, not in this release:** see "Known problems" in the 0.7.5 section of NEWS.

## Steps

- [x] R0. `release/0.7.5` from `dev`.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.5 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [x] R4. Local checks on this tree, with `rcmdcheck --as-cran`.
- [x] R5. Pull request into `main`; hosted checks green.
- [x] R6. Adversarial review of the final code triaged.
- [x] R7. Merge with a merge commit and `--match-head-commit` (author).
- [x] R8. Tag and GitHub release `v0.7.5` (author); close #251.
- [x] R9. Live site and clean install.
- [x] R10. Merge `main` back into `dev`, bump to `0.7.5.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- **R4** on `488ab06` (later commits change only one test file and this record): suite 43 files, 735 tests, 8,408 expectations, 0
  failed, 1 expected skip; `rcmdcheck --as-cran --no-manual` 0 errors, 0 warnings, 0 notes; release gate passed; no-skip run
  90 tests in 6 files, none failed or skipped; parity 0 accuracy FAIL, 0 DRIFT; both sites built and checked.

- **R6, Codex review of the release diff on `5c1be1d`:** release with named changes. All were reproduced, fixed and tested: an unused
  factor with a matching name switched off a valid residual check; a dummy for every treatment level (`0 + arm`) gave a
  comparison based on group means; a P_med root located to 1e-9 could miss the cutoff for a small contrast, so the interval was
  withheld (now retried at 1e-13); NEWS corrected. Not taken up: levels unused in the fitted rows leave the check off, with a
  warning. The wrong primary estimate for `0 + arm` in parallel models is older than 0.7.5 and is in NEWS.
- **R6, Codex confirmation on `71c20e6`:** no wrong MBCO limit from the second root search. Two more cases in the parallel check, both
  reproduced, fixed and tested: a stored treatment indicator hid the group mean, and five or more columns that share a factor's
  name switched the check off. The readings of a name are now built from whole factors. Codex has not reviewed this last change.
  Instead, 2,000 random designs with clashing names were compared with the true residual correlation (scratch run): 1,483 usable, 952
  checked and right, 0 wrong, 531 not checked with a reason, and none lost that 0.7.4 had right (0.7.4 checked 176).
- **R6, final Codex review on `f683e52`** (author's request; also covers #254 and #255): no numerical problem in the one-mediator limits,
  the fixed-path stop, the refit warning or the test changes. The wider parallel residual check was rejected again, with two new
  ordinary cases: a factor with an unused first arm, and seven yes/no covariates that share factor names. It recommended to keep the
  0.7.4 calculation and only add the warning. **Done:** `R/standardize.R` is that of 0.7.4 again, and `R/compute-parallel.R` differs from it
  only in the warning and its comment. The earlier entries above on that check describe code that is no longer in the release.
- **medfit 0.27.0:** 38 test files (without the site, gate and manuscript files), 651 tests, 0 failed, on `f683e52`.
- **R4, final code** (`376aca8`): suite 43 files, 722 tests, 8,384 expectations, 0 failed, 1 expected skip; `rcmdcheck --as-cran --no-manual` 0 errors, 0
  warnings, 1 note (new submission); release gate passed; no-skip run 90 tests in 6 files; parity 0 accuracy FAIL, 0 DRIFT; both sites built and checked.
- **R5:** PR #253, all eight hosted checks green on `376aca8`. **R7:** merged as `b65b06e`; its tree equals that of `376aca8`.
- **R8:** tag and release `v0.7.5` on `b65b06e`, after the site build on `main` succeeded; #251 closed.
- **R9:** the live site shows 0.7.5 and all 186 sitemap addresses return 200; the tag installs into an empty library and an `mbco` example runs with status ok.
- **R10:** branch `release/post-0.7.5-dev-bump`.
