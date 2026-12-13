# probmed 0.5.0 CRAN readiness

**13 December 2026 · Submission on hold.** [PR #102] merged into
`production` at `681780e`. No archive has final author approval. Resolve the
citation, dependency and runtime questions before freezing a candidate.

## Scope and verified baseline

`production` is generated from a pinned `dev` revision. Change the upstream
source or generator templates, regenerate on a feature branch and review the
diff. Never merge the generated core back into `dev` or `main`. The GitHub
release and public site remain on `main`. Keep experimental estimators,
parallel mediation and unpublished research out of this package.
Phase 8, I7 and #47 remain on hold.

- [x] **C0–C1.** The generator uses `74036d0` for the single-mediator core.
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

## Before freezing a candidate

- [ ] **C11. Verify the reference first.** Confirm the author's arXiv-first
      sequence. Verify or remove “In Press” in `R/probmed-package.R` and
      regenerate the package help. The DOI in DESCRIPTION covers the
      interval method. Cite the package paper only with verified details.
      Review DESCRIPTION and any proposed `inst/CITATION` together.
- [ ] **C9. Check metadata and dependencies.** Check name availability
      against CRAN, its archive and Bioconductor. Review title, description,
      license, copyright, ORCID, maintainer email and URLs. Test with only
      declared dependencies and released medfit. Exercise minimum medfit
      0.21.3, S7 0.2.1 and testthat 3.0.0 where compatible. Record gaps.
      Retain R >= 4.1 and the [November decision] to defer R 4.1.3 testing.
      Restore the missing compatibility caveat in the README template.
- [ ] **C8. Verify vignette portability.** Build and check on a clean host
      without the Quarto executable. Inspect all four shipped articles
      (introduction, cookbook, confidence intervals and estimand note).
      Two integration articles are excluded. Resolve missing content or
      rebuild failures before freezing. Keep vignette checks enabled.
- [ ] **C2. Profile and verify.** Measure the slowest tests with released
      dependencies. Reduce costly repetitions if needed while retaining
      representative scientific checks on CRAN. Repeat the full source
      suite (previously 409 passes), including tie handling, direct-effect
      invariance, bootstrap reproducibility and union-null cases. Recheck
      coverage above 90% overall and 100% in `R/compute-core.R`. The prior
      98.08% and 100% measurements predate the final PR corrections.
- [ ] **C4b. Public site.** Check that GitHub-only features are clearly
      labeled on the main site. Route any changes separately via review
      and deployment approval.

For each package change, record the exact input commit, regenerate with
roxygen2 7.3.3 and repeat C1–C4. From a clean production-based feature
worktree, use the approved input revision in both harness calls.

```sh
bash scripts/cran-core/regression.sh all
bash scripts/test-cran-core.sh 74036d0
PROBMED_KEEP_ARTIFACTS=1 bash scripts/test-cran-core.sh 74036d0 --baseline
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

[PR #102]: https://github.com/Data-Wise/probmed/pull/102
[hosted matrix]: https://github.com/Data-Wise/probmed/actions/runs/49151358982
[earlier plan]: https://github.com/Data-Wise/probmed/blob/681780e1eb6008ebfbbf9396cce45df2a441fb8c/tasks/plan-cran-production.md
[November decision]: plan-cran-prep.md
[CRAN policy]: https://cran.r-project.org/web/packages/policies.html
[submission checklist]: https://cran.r-project.org/web/packages/submission_checklist.html
