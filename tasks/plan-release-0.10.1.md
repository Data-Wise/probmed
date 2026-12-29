# Release plan: probmed v0.10.1 (GitHub release only)

One change: the draws of the default bootstrap (`tasks/SPEC-bootstrap-draws-2026-12-27.md`, merged as PR 282). The author asked for the release pull request on 2026-12-28.

**Not authorized:** the merge into `main`, the tag, the GitHub release and CRAN without the author's word.

- [x] Version 0.10.1 in `DESCRIPTION` and `NEWS.md`.
- [ ] Suite with the current medfit and with CRAN's; `rcmdcheck --as-cran`; release gate; both sites; `Rscript scripts/parity-manuscript.R`; `compare-builds.R` against 0.10.0, where only results of the default method may differ.
- [ ] Review of the whole change since 0.10.0.
- [ ] Pull request into `main`, hosted checks green.
- [ ] Merge, tag, GitHub release, live site and clean install, merge back into `dev`. Each waits for the author.
