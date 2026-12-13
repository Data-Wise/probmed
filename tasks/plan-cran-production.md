# probmed 0.5.0 CRAN readiness

**13 December 2026 · Submission on hold.** [PR #102] merged into
`production` at `681780e`. No archive has final author approval.
Draft [PR #108] targets `production`. Merge, upload and submission remain on hold.

## Scope and verified baseline

`production` is generated from a pinned `dev` revision. Change the upstream
source or generator templates, regenerate on a feature branch and review the
diff. Never merge the generated core back into `dev` or `main`. The GitHub
release and public site remain on `main`. Keep experimental estimators,
parallel mediation and unpublished research out of this package.
Phase 8, I7 and #47 remain on hold.

- [x] **C0–C1.** PR #102 used `74036d0` for the single-mediator core.
      Exports are `pmed`, `PmedResult` and `extract_mediation`. The harness
      passed 42 probes and rejected all 13 planted defects.
- [x] **C3–C4, C15b.** Exclusion and documentation checks passed. The core
      site scan covered 71 pages and 67 article links. NEWS explains which
      features from earlier GitHub versions are excluded.
- [x] **C6.** The [hosted matrix] passed all five jobs at `fd1525e`, whose
      tree exactly matches the merge. Windows and macOS ran R release.
      Ubuntu ran release, oldrel-1 and devel. Each reported OK with 371
      passes and one source-only skip. Each job built from checkout.

The [earlier plan] records the development runs. The local archive from
`7c87695` differs in provenance from the hosted builds. Only excluded plan
and status files changed between that commit and the merge. Its SHA-256 was
`2f14432e7cae6c765a99a33fb64c49e868352bdf05e0832127f208bf60783aaa`.

- macOS R 4.6.2 used development medfit 0.21.3.9000. The
  `--as-cran --no-manual` check had zero errors, zero warnings and one
  “New submission” NOTE. Tests took 161 CPU seconds and 269 seconds elapsed.
- Offline Linux ARM64 checks with released medfit 0.21.3 passed on R 4.4.3,
  4.5.3, 4.6.2 and devel r90732. They omitted the manual and incoming checks.

## Draft PR #108

Regenerate from merged `dev` at `9f2054e895a367308b101c3c63f118a880e9ab5d`.
The [first matrix] passed at `8bd0a9b` before the review corrections.
Check the latest head separately. All 49 probes passed and the harness
caught all 23 planted defects. The core workflow omits Quarto setup and
fails on Linux if Quarto is visible or Pandoc is missing.

The full source suite passed 409 expectations in 110 tests. Both macOS
R 4.6.2 and Linux R 4.4.3 passed `R CMD check --no-manual` with 371
expectations and one source-only skip each. Neither check reported an
error, warning or NOTE.

### Review corrections and local verification

- The generator moves nloptr into Imports. Test both the direct declaration
  and availability in a hard-dependency installation.
- Check the archive root against an exact inventory, including hidden names.
  Run the four installed articles in separate R sessions. The interval guide
  now creates its own fit. The estimand guide has no analysis code.
- Repeat the minimum-version check on the frozen file. On Linux ARM64,
  R 4.4.3 used medfit 0.21.3, S7 0.2.1, testthat 3.2.2, knitr 1.42,
  rmarkdown 2.25 and xfun 0.41 without Quarto. Older knitr through 1.41
  imported the deprecated xfun helper. With knitr 1.35, rechecking the
  vignettes failed under xfun 0.41. With rmarkdown 2.11, the renderer
  compared an R version to a number and failed on R 4.4.
- Linux verification archive SHA-256
  `8b30222b51a3144205b0eb4d8c2c44f25f7bad43b7df2629cd6e37ab05df4f69`.
  R 4.1.3 installed this archive with medfit 0.21.3, S7 0.2.1 and
  nloptr 2.1.1. All 16 displayed R chunks passed. Repeat with
  `Rscript --vanilla scripts/cran-core/examples.R LIBRARY ARTICLE`,
  using each file stem in turn. This checks runtime compatibility only.
  Retain R 4.1 as the declared floor.

### Earlier checks before review corrections

- [x] **C11. Citation.** Removed the unverified “In Press” claim from the
      package source, regenerated help and both website introductions.
      The DOI identifies Tofighi and Kelley's interval method. Preserve
      the author's arXiv-first sequence. Add a paper citation only after
      verifying a public identifier.
- [x] **C9. Metadata and minimum versions.** No exact name match appeared
      in CRAN, its archive or Bioconductor's release software index.
      Checked the ORCID name, license fields, DOI, URLs and spelling.
      The Windows R 4.6 index lists medfit 0.21.3. The tests require
      testthat 3.2.2 for `expect_s7_class()`. Linux R 4.4.3 passed with
      that version, S7 0.2.1 and medfit 0.21.3. The archived S7 version
      failed to compile on macOS R 4.6.2. Use current S7 there. The R 4.1.3
      check above updates the evidence behind the [November decision].
- [x] **C2. Runtime.** Profiling identified repeated full interval fits.
      Reused three fits for print and contrast assertions. Retained the
      independent repeatability fit and both null branches. The full
      source suite passed 409 expectations in 110 tests, with no skips,
      warnings or failures. The first revised macOS check used 132 CPU
      seconds for tests versus 161 previously. Dependency versions and
      system load differed.
- [x] **C8. Portability.** The old source build failed on all four articles
      without Quarto, even though its built archive passed. The generator
      now writes four R Markdown vignettes with knitr. A fresh Linux
      R 4.6.2 build and check passed with Pandoc and no Quarto executable.
      All four delivered HTML files had titles and content. Both excluded
      site-only integrations still use Quarto.
- [x] **C1–C4. Regeneration.** Opus reviewed `3b1fa6d` with no blocking
      findings. Generator `62674c9` now rebuilds Suggests by package name
      and requires knitr 1.35 for YAML chunk options. An isolated test with
      knitr 1.35 and xfun 0.26 verified eval and include controls.
      All 46 probes passed. Independent generation and a second pass agreed
      with snapshot `d54032f` from input `61af617`. Both archive runs caught
      all 17 planted defects. Minimal installation and bootstrap parity passed.
- [x] **C2. Coverage.** Measured 98.08% overall and 100% in
      `R/compute-core.R` at `3b1fa6d`. The review corrections leave
      the statistical implementation unchanged.
- [x] **C4b. Website.** Sonnet approved release `637a150` and dev `94c0a3e`.
      Follow-ups `554cf63` and `d13d77a` catch a missing standalone dev
      homepage. Keyboard checks passed at seven widths with JavaScript on
      and off. The combined preview passed on 272 pages (120 release and
      152 dev). The live switch worked in both directions after #103
      and #104. Dev navigation, installation and footer updates shipped
      in #105 and #107. The homepage was verified after #106.
      Build core docs from a clean snapshot to avoid stale tracked HTML.
      All 71 pages passed the clean crawl.

### Archive evidence

Local verification archive from `d54032f`, SHA-256
`782ce4fdbddb708da10512f316c7a28fa1aec5aa5ecf183726226d628e767f04`.

- macOS R 4.6.2 with released medfit 0.21.3 ran online
  `--as-cran --no-manual` on this archive. Zero errors and warnings, one
  “New submission” NOTE. Tests used 150 CPU seconds and 165 seconds elapsed.
  Both installed checks skipped the source-tree and off-CRAN cases.
  Both cases passed in the full source suite.
- Linux ARM64 R 4.4.3 independently built the same source without Quarto
  using S7 0.2.1, testthat 3.2.2, medfit 0.21.3 and Pandoc 3.12.1.
  The offline `--no-manual` check passed. Each platform recorded 367
  expectations and two skips in its installed run. Recheck runtime on an
  idle host before freezing. The prior macOS run took 103 CPU seconds.

Confirm maintainer mailbox access and copyright details with the author
before submission.

For each package change, record the exact input commit, regenerate with
roxygen2 7.3.3 and repeat C1–C4. From a clean production-based feature
worktree, use the approved input revision in both harness calls.

```sh
bash scripts/cran-core/regression.sh all
bash scripts/test-cran-core.sh 9f2054e
PROBMED_KEEP_ARTIFACTS=1 bash scripts/test-cran-core.sh 9f2054e --baseline
```

## Final verification and decisions

1. **C5. Freeze one file.** Build the reviewed commit with current R release
   or patched using `R CMD build`. Inspect its contents, save the source SHA,
   tool versions and archive SHA-256, and retain that exact file. Run
   `R CMD check --as-cran probmed_0.5.0.tar.gz` online with PDF manual and
   released dependencies on current R-devel and release. Follow the
   [CRAN policy] fallback if devel is unavailable and document why.
   Require zero errors and warnings. Explain every NOTE and skip. Check
   spelling, external links, examples, rendered articles and PDF output.
2. **C6–C7. Verify platforms.** Repeat the hosted matrix for any changed
   candidate. Confirm Windows dependency availability. With separate upload
   approval, send the frozen file to win-builder release and devel. Review
   both reports and record dates, versions, timings and outcomes.
3. **C10. Prepare submission comments.** Reconcile the excluded
   `cran-comments.md` and `scripts/cran-core/cran-comments.md` drafts with
   actual results, dependency gaps and NOTE explanations. Review the
   [submission checklist]. A rebuilt archive needs a new digest and checks.
4. **C12–C13. Stop for the author.** Review the exact archive, DESCRIPTION,
   NEWS, help, vignettes and comments together. Record approval of the
   digest. Obtain separate explicit authorization for submission and
   confirmation. Record the receipt only after submission.
5. **C14–C15. Later actions.** For corrections, regenerate and repeat the
   affected gates and all archive checks. Each resubmission needs approval.
   After acceptance and separate authorization, tag `cran-v0.5.0` on
   `production`, update installation guidance and record the outcome.

**C1b. Repository follow-up.** Add the exclusion guard to pull requests
targeting `production`. Until then, dispatch the matrix explicitly and check
the reviewed head. This automation is separate from CRAN submission.

[PR #108]: https://github.com/Data-Wise/probmed/pull/108
[first matrix]: https://github.com/Data-Wise/probmed/actions/runs/49165488734
[PR #102]: https://github.com/Data-Wise/probmed/pull/102
[hosted matrix]: https://github.com/Data-Wise/probmed/actions/runs/49151358982
[earlier plan]: https://github.com/Data-Wise/probmed/blob/681780e1eb6008ebfbbf9396cce45df2a441fb8c/tasks/plan-cran-production.md
[November decision]: plan-cran-prep.md
[CRAN policy]: https://cran.r-project.org/web/packages/policies.html
[submission checklist]: https://cran.r-project.org/web/packages/submission_checklist.html
