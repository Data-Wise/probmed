# Release plan: probmed v0.10.0 (GitHub release only), reviewed and approved 2026-12-27

One piece: the sensitivity plots on medfit's class. Limits for parallel MBCO (#248) were the second piece and moved to a later release on 2026-12-27, on the author's decision (section M). Decisions: `tasks/GRILL-release-0.10.0-2026-12-27.md`.

**Not authorized:** code before the author approves the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

## P. Sensitivity plots

`.pps_plot_spec()` already holds everything a plot shows, as data. It stays the only source; a new converter turns it into a `SensitivityPlotData`.

| probmed | medfit type | To settle in the spec |
|---|---|---|
| trace | `"curve"` | crossings as points; the threshold, 0.5 and the reference as roles |
| contour | `"surface"`, midpoint 0.5 | the threshold as an exact line in `curves` with role `"threshold"` and its value in the key, no `"z"` reference at the same level; the color limits; see below |
| range | `"interval"` | open ends through `lower_closed` and `upper_closed`; row order |

- With medfit >= 0.28.0, `plot()` and the new `autoplot()` draw through the class. With an older one, `plot()` draws as today and `autoplot()` stops and says which medfit it needs and how to install it from GitHub, because CRAN's is older. Help and NEWS say the same.
- probmed must load, pass its tests and pass `R CMD check` with CRAN's medfit. So the class is looked up when needed (`medfit::SensitivityPlotData` in the code would be reported as a missing export), and ggplot2 is only suggested.
- **The threshold line of the contour plot needs its own calculation.** The stored crossings have one point per `rho_m` of the grid, so a steep line or a coarse grid leaves one dot or nothing (b = 5, threshold .62: one point). Today's drawing hides this,
  because it also draws a contour from the grid. The line is straight, so its two end points on the border of the plotted grid are enough. If the level is not reached inside the grid, there is no line and no key entry, but a note.
- **Color limits.** With the default grid, P_med is 1 or 0 in one corner. That stretches the scale to 0 to 1, and 90% of the cells look alike (a = .5, b = .4). The spec proposes narrower limits, with a note that values beyond them take the end color.
- The class is experimental. If it refuses our data, `plot()` draws the old way and warns, and `autoplot()` stops with a clear message. The tests treat the warning as a failure.
  Only building the object is guarded, not the drawing: a device that is too small gives medfit's own error, not a second page.
- The new contour plot has no gray helper lines, since it has a color scale and their labels can hide the independence marker.
- Titles say what is varied in plain words; the assumption number moves to the subtitle. This holds for both drawings. Each combination of method and plot gets its own title. The example in decision 9 does not fit all of them:
  the residual-correlation method holds A5, class A allows any dependence, and covariates correlate the two outcomes even at independence.
- Today's drawing gets its legend outside the plot, because it can hide part of a curve (seen in the trace plot with threshold .55).

Tasks

- [x] **P0. Spec, one page,** with the exact titles and all five combinations of method and plot drawn both ways side by side for the author, the contour also with the default scenarios and threshold. A draft converter drew all three on 2026-12-27 (scratch code, medfit 0.28.0), so the class can hold them. **Stop for approval.** Then send medfit the three objects as text.
- [x] **P1. The converter,** tested on data, not pixels: every number, end marker, level and note of the plot spec is in the object, for both methods, `outcome_order = "lower"`, flat results, crossings outside the grid, a steep threshold line, a coarse grid, a line outside the grid, a single `rho` value (`xlim` left empty), and a very narrow class A range.
- [x] **P2. `plot()` and `autoplot()`,** also with CRAN's S7, with ggplot2 absent, with a medfit that has no class, and with one that refuses the data. The legend of today's drawing.
- [x] **P3. Checks.** Suite with medfit 0.21.3 and 0.28.0. Hosted CI installs CRAN's medfit and would skip the new tests, so one hosted job, on pull requests into `dev` and `main`, installs medfit v0.28.0 and
  runs the plot test files with `scripts/run-tests-no-skip.R`. It is not a required check unless the author adds it, so the release waits for it to be green. Help, reference index, the sensitivity article, NEWS.
  - Merged into `dev` on 2026-12-27 (PR 275) and seen on the dev site. Built on `feature/0.10.0-sensitivity-plots` (spec `tasks/SPEC-sensitivity-plots-2026-12-27.md`). medfit has the three objects as text. Review of the code: three reviewers, each finding rechecked by a second one; no wrong number.
    Fixed: titles turned sideways by `par(las = 2)`, title settings of `par()` ignored, a threshold line reduced to a point when one path is nearly zero, three wrong sentences in help and NEWS, and gaps in the tests. 35 planted mistakes, all caught.

## M. Parallel MBCO limits (#248): moved to a later release

M0 looked for a method and tested three versions of it. Each round found a wrong limit marked `ok`, which rejects a method by the rule of this plan, so no spec was written and the package is unchanged.
The method, the evidence, the two open faults and what a next attempt needs are in `tasks/NOTES-248-method-search-2026-12-27.md`. #248 stays open, and its messages in `print()`, `confint()` and `as.data.frame()` and the withheld NIE interval stay as in 0.9.0.

## Small

- [x] **S1.** `extract_mediation.Rd` documents arguments without a usage section; R-devel reports it. Add the usage; it is the only such page.

## Release

- [x] Suite with the local S7, with CRAN's S7 and medfit 0.21.3, and with medfit 0.28.0 and 0.29.0; `rcmdcheck --as-cran`, also on R-devel; release gate; both sites; parity script; `compare-builds.R` against 0.9.0, where no value may differ.
  - Results on 69a7bada (2026-12-27, macOS): suite 50 files, 897 tests, 0 failed with medfit 0.29.0 and 0.28.0 (1 skipped each) and with CRAN's 0.21.3 (21 skipped), all with S7 1.0.1. `rcmdcheck --as-cran --no-manual`: 0 errors, 0 warnings, 1 note (new submission).
    `compare-builds.R` against 0.9.0: 332 calls, no differences. Parity: 0 accuracy FAIL, 0 DRIFT. Release gate and both sites pass. R-devel is left to the hosted checks, because Docker was not running.
  - Review of the whole change: three reviewers (plots, upgrading, documentation), each finding reproduced by a second one. No wrong number and nothing that blocks. Fixed: NEWS on near-dependent covariates (estimates and all methods, not only `"mbco"` limits), the stop on small figures in NEWS and help,
    "GitHub-only" on the home page and in the README, the missing hint to install pak, and medfit 0.29.0 in the plots job.
    Left: with an older medfit the contour plot also draws an interpolated threshold line, which is off on coarse grids that the user supplies; 0.9.0 does the same.
- [x] Review of the whole change, then the pull request into `main`. Released 2026-12-27: PR 279 merged as 446be7e7 with all eight checks green on 536fc234 (the first run failed on macOS, because a test used `svg()`, which needs cairo); tag and GitHub release v0.10.0; live site and clean install checked.
  - After the merge, the review of the next spec found that the known problem with covariates had been given the wrong cause. The release notes and NEWS on `dev` are corrected.

## Adversarial review of this plan (2026-12-27)

Four reviewers (plots, packaging, parallel MBCO, facts), and a second reviewer for each who tried to disprove the findings. 25 findings, 24 of them held in whole or in part (some were found twice). No decision of the author was contradicted. The largest: the acceptance rule for M0 let a
bad method through; the threshold line and the colors of the contour plot; nothing about the #248 messages and the withheld NIE interval. All are worked in above. Version 0.10.0 passes the scripts and tests that read versions, and an `autoplot()` method with ggplot2 only suggested works with both S7 versions.

## Open questions

None.
