# Release plan: probmed v0.10.0 (GitHub release only), reviewed and approved 2026-12-27

Two independent pieces: the sensitivity plots on medfit's class, and limits for parallel MBCO (#248). Decisions: `tasks/GRILL-release-0.10.0-2026-12-27.md`.

**Not authorized:** code before the author approves the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

**Order:** each piece has its own spec, branch and pull request into `dev`. Neither waits for the other until the release.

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
- [ ] **P3. Checks.** Suite with medfit 0.21.3 and 0.28.0. Hosted CI installs CRAN's medfit and would skip the new tests, so one hosted job, on pull requests into `dev` and `main`, installs medfit v0.28.0 and
  runs the plot test files with `scripts/run-tests-no-skip.R`. It is not a required check unless the author adds it, so the release waits for it to be green. Help, reference index, the sensitivity article, NEWS.
  - Built on 2026-12-27 on `feature/0.10.0-sensitivity-plots` (spec `tasks/SPEC-sensitivity-plots-2026-12-27.md`). medfit has the three objects as text. Review of the code: three reviewers, each finding rechecked by a second one; no wrong number.
    Fixed: titles turned sideways by `par(las = 2)`, title settings of `par()` ignored, a threshold line reduced to a point when one path is nearly zero, three wrong sentences in help and NEWS, and gaps in the tests. 35 planted mistakes, all caught.

## M. Parallel MBCO limits (#248)

**What is wrong.** With several mediators and paths near zero, the indirect-effect limits can be cut short or missing. The P_med limits can also be too narrow and still say `ok`, because the search and its check stop at the same local best fit.

**Why the draft failed** (local branch `wip/parallel-mbco-limits`): reviews found wrong limits marked as verified, 13 of 2,818 P_med limits in one, and in the other an upper limit of .575 where .690 is accepted.
The search and its check used different starting points and still stopped at the same local best fit. The tests could not see it. More starting points repaired 11 of the 13.
The review of this plan found that the draft's **indirect-effect** limits can be wrong too, when a mediator equation has a strong covariate that the outcome equation lacks (.136 reported, .158 accepted; 0.9.0 is right there). So no part of the draft is a candidate as it stands.

- [ ] **M0. Find a simpler method first, without package code. Both limits are needed;** for each, the simplest method that holds is proposed to the author.
  1. **Save the inputs:** case generators, expected limits as numbers and reference solvers. Copies are in `_agents_workspace/mbco-parallel-248/` (not in git).
  2. **Indirect effect.** Along each ray from the estimate the likelihood ratio rises, so there is one root on each side, as for one mediator. The hard part is the inner minimum, which can have several local optima.
  3. **P_med.** First candidate: for given outcome paths b, the best a and all variances follow from two scalars, so only the k paths b need a search. For k = 2 that search can be exhaustive, about 2 seconds per limit in a trial.
     For k > 2 a global check is still needed. If there is none, a limit is given only where a search of the whole accepted set confirms it (a grid of stated resolution, or a bound). A second local search does not count.
  - **Judged by** references that share no code with the method; for k = 2 an exhaustive grid.
    - Cases: all review cases (seeds 5500257, 4200154, 5100035, 5200134, 5400122, 5300044, 5500150, 8000009, 8100014; indirect effect 10650, 20800, 20040; Codex's cases), and several thousand new data sets with seeds not used in development: ordinary ones,
      and hard ones (small n, strongly correlated mediators, k = 2 to 5, different covariates per equation).
    - "Wrong" is a limit off by more than 1e-4 of the interval width. **One limit that is wrong and marked `ok` rejects the method.**
    - The share of withheld limits is reported beside that of 0.9.0. If more ordinary limits are withheld than in 0.9.0, the author decides.
- [ ] **M1. Spec with the result of M0. Stop for approval.** It also covers what depends on these limits: the NIE interval, withheld today for this reason (whether it returns is the author's decision), and the #248 messages of `print()`, `confint()`
      and `as.data.frame()`, separately for P_med and the indirect effect, and kept for results saved by older versions.
- [ ] **M2. Build, tests first.** The review cases are tested against the references; those with a wrong limit marked `ok` in 0.9.0 (all P_med seeds checked except 5300044) must fail on 0.9.0 first. New limits are compared with the references, not with 0.9.0, whose ordinary limits are off by
      up to about 3e-4 of the width. The caller's random numbers are untouched. Messages and their tests, help, the two articles, and NEWS with the advice to rerun parallel `"mbco"` results.
- [ ] **M3. One review of the finished piece, before it is merged into `dev`.**

**If M is not ready:** if M0 finds no method that holds, or one review rejects the new method, it goes to the author with two choices, release the plots without it or wait.

## Small

- [x] **S1.** `extract_mediation.Rd` documents arguments without a usage section; R-devel reports it. Add the usage; it is the only such page.

## Release

- [ ] Suite with the local S7, with CRAN's S7 and medfit 0.21.3, and with medfit 0.28.0; `rcmdcheck --as-cran`, also on R-devel; release gate; both sites; parity script; `compare-builds.R` against 0.9.0, where only parallel `"mbco"` results may differ (limits, status, diagnostics, messages, the NIE interval if it returns). The script exits 1 for any changed value, so its list is read and each difference explained.
- [ ] Review of the whole change, then the pull request into `main`. The merge, tag and GitHub release wait for the author.

## Adversarial review of this plan (2026-12-27)

Four reviewers (plots, packaging, parallel MBCO, facts), and a second reviewer for each who tried to disprove the findings. 25 findings, 24 of them held in whole or in part (some were found twice). No decision of the author was contradicted. The largest: the acceptance rule for M0 let a
bad method through; the threshold line and the colors of the contour plot; nothing about the #248 messages and the withheld NIE interval. All are worked in above. Version 0.10.0 passes the scripts and tests that read versions, and an `autoplot()` method with ggplot2 only suggested works with both S7 versions.

## Open questions

None for the plan. Each spec lists its own.
