# Release plan: probmed v0.10.0 (GitHub release only), draft, 2026-12-27

Two independent pieces: the sensitivity plots on medfit's class, and limits for parallel MBCO (#248). Decisions: `tasks/GRILL-release-0.10.0-2026-12-27.md`.

**Not authorized:** code before the author approves the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

**Order:** each piece has its own spec, branch and pull request into `dev`. Neither waits for the other until the release.

## P. Sensitivity plots

`.pps_plot_spec()` already holds everything a plot shows, as data. It stays the only source; a new converter turns it into a `SensitivityPlotData`.

| probmed | medfit type | To settle in the spec |
|---|---|---|
| trace | `"curve"` | crossings as points; the threshold, 0.5 and the reference as roles |
| contour | `"surface"`, midpoint 0.5 | the exact threshold path in `curves` with role `"threshold"`, branches split by an `NA` row, no `"z"` reference at the same level, its value in the key; limits set so that the path does not widen the axes |
| range | `"interval"` | open ends through `lower_closed` and `upper_closed`; row order |

- With medfit >= 0.28.0, `plot()` and the new `autoplot()` draw through the class. With an older one, `plot()` draws as today and `autoplot()` stops and says which medfit it needs.
- probmed must load, pass its tests and pass `R CMD check` with CRAN's medfit. So the class is looked up when needed (`medfit::SensitivityPlotData` in the code would be reported as a missing export), and ggplot2 is only suggested.
- The class is experimental. If it refuses our data, `plot()` draws the old way and warns, and `autoplot()` stops with a clear message. The tests treat the warning as a failure.
- The new contour plot has no gray helper lines, since it has a color scale and their labels can hide the independence marker.
- Titles say what is varied in plain words; the assumption number moves to the subtitle. This holds for both drawings.
- Today's drawing gets its legend outside the plot, because it can hide part of a curve (seen in the trace plot with threshold .55).

Tasks

- [ ] **P0. Spec, one page,** with the exact titles and the three plots drawn both ways side by side for the author. A draft converter drew all three on 2026-12-27 (scratch code, medfit 0.28.0), so the class can hold them. **Stop for approval.** Then send medfit the three objects as text.
- [ ] **P1. The converter,** tested on data, not pixels: every number, end marker, level and note of the plot spec is in the object, for both methods, `outcome_order = "lower"`, flat results, crossings outside the grid, a threshold path with two branches, and a very narrow class A range.
- [ ] **P2. `plot()` and `autoplot()`,** also with CRAN's S7, with ggplot2 absent, with a medfit that has no class, and with one that refuses the data. The legend of today's drawing.
- [ ] **P3. Checks.** Suite with medfit 0.21.3 and 0.28.0. Hosted CI installs CRAN's medfit and would skip the new tests, so one hosted job installs medfit v0.28.0 and fails on a skip. Help, the sensitivity article, NEWS.

## M. Parallel MBCO limits (#248)

**What is wrong.** With several mediators and paths near zero, the indirect-effect limits can be cut short or missing. The P_med limits can also be too narrow and still say `ok`, because the search and its check stop at the same local best fit.

**Why the draft failed** (local branch `wip/parallel-mbco-limits`): two reviews found wrong limits marked as verified (13 of 2,818 P_med limits in one review; the other accepts .690 where the draft's upper limit is .575). The tests could not see it.
More starting points repaired 11 of the 13. A third version of the same idea is not the plan.

- [ ] **M0. Find a simpler method first, without package code.** In this order; the first one that holds is proposed to the author.
  1. **Indirect effect alone.** The second review found no wrong indirect-effect limit; Codex found wrong and missing ones near zero. Look for a reduction to one dimension, as for one mediator, which has only one root on each side.
  2. **P_med.** Look for the same reduction. If there is none, give the P_med limits only where a check that does not share the search's starting points confirms them, and withhold them otherwise, with the reason.
  - Judged by reference limits that share no code or starting points with the method, on all review cases (seeds 5500257, 4200154, 5100035, 5200134, 5400122, 5300044, 5500150 and Codex's cases) and on ordinary data. **One limit that is wrong and marked `ok` rejects the method.**
- [ ] **M1. Spec with the result of M0. Stop for approval.**
- [ ] **M2. Build, tests first.** The review cases become tests that fail on 0.9.0. Results that were right stay the same. The caller's random numbers are untouched.
- [ ] **M3. One review of the finished piece.**

**If M is not ready:** after one rejected review of the new method, it goes to the author with two choices, release the plots without it or wait.

## Small

- [ ] **S1.** `extract_mediation.Rd` documents arguments without a usage section; R-devel reports it. Add the usage and look for others.

## Release

- [ ] Suite with the local S7, with CRAN's S7 and medfit 0.21.3, and with medfit 0.28.0; `rcmdcheck --as-cran`, also on R-devel; release gate; both sites; parity script; `compare-builds.R` against 0.9.0, where only the parallel MBCO limits may differ.
- [ ] Review of the whole change, then the pull request into `main`. The merge, tag and GitHub release wait for the author.

## Open questions

None for the plan. Each spec lists its own.
