# SPEC: sensitivity plots on medfit's plot class (0.10.0, part P), 2026-12-27

Plan: `tasks/plan-release-0.10.0.md`. Decisions: `tasks/GRILL-release-0.10.0-2026-12-27.md`. **No code before the author approves this spec.** Facts marked (run) were measured with scratch code and medfit 0.28.0.

## 1. What users get

- `plot()` on a `pmed_probability_sensitivity()` result: same call, same three types, same return value (`x`, invisibly). With medfit >= 0.28.0 it draws through `medfit::SensitivityPlotData`; with an older one it draws as today, with the new titles and the legend outside.
- **New: `ggplot2::autoplot()`** with the same `type` argument. It returns a ggplot, so users can change it. It needs ggplot2 and medfit >= 0.28.0.
- No number, result object, `print()` text or argument changes.

## 2. Texts, in both drawings

| Method, type | Title | Subtitle |
|---|---|---|
| residual correlation, trace | P_med under unmeasured mediator-outcome confounding | Varies the error correlation. Keeps assumption A5 (independent draws). |
| residual correlation, range | Range of P_med under unmeasured confounding | the same |
| cross-world, trace | P_med if the two draws are correlated | Varies one correlation, the other is 0. Relaxes assumption A5. |
| cross-world, contour | P_med if the two draws are correlated | Varies both correlations. Relaxes assumption A5. |
| cross-world, range | Range of P_med if the two draws are dependent | Gaussian: correlated. Class A: any, with joint A2. Both relax A5. |

- "The two draws" are the mediator and outcome error of the two compared outcomes; the help page of the plot says so, says that the dependence is beyond the covariates, and that A2 and A5 are assumptions of the P_med paper.
  "The two potential outcomes are correlated", the example of decision 9, would be wrong: covariates correlate them even at independence.
- Key: "threshold 0.650" (today "level 0.650"), "no effect (0.5)" (today "neutral 0.5"), and "crossing" (new in today's drawing). The marker at correlation 0 (today "independence reference") is "independence" for the cross-world method and
  "no confounding (rho = 0)" for residual correlation, where the draws are independent at every `rho`. A threshold of 0.5 has one entry, "threshold 0.500 (no effect)".
- The note "Level 0.500 is not reached anywhere in the domain." becomes "P_med = 0.500 is not reached at any correlation."
- Axis labels and the footer stay.

## 3. From the plot data to medfit's class

`.pps_plot_spec()` stays the only source of what is drawn. A new internal function, `.pps_medfit_plot(spec)`, turns it into the object. The spec gains the threshold line and the color limits, so that they can be tested without medfit.

| Part | Trace, `"curve"` | Range, `"interval"` | Contour, `"surface"`, midpoint 0.5 |
|---|---|---|---|
| Data | one series per curve | rows Gaussian or attainable, evaluated, class A, from the bottom up; open ends as `FALSE` | `x`, `y`, `z` |
| Threshold | y reference | x reference | line in `curves`, role `"threshold"` |
| 0.5, if not the threshold | y reference, role `"null"` | x reference, `"null"` | none: the color scale is centered there, and P_med is on one side of 0.5 everywhere |
| Independence | point, role `"reference"`, if 0 is in the plotted range | x reference | point at (0, 0), if it is in the grid |
| Crossings | points inside the grid, a note for the others; none for a curve that equals the threshold everywhere | - | - |
| Axis limits | as today; `xlim` empty if there is one `rho` value | as today | the ranges of the grid |

**Threshold line.** The level set is the straight line 2 b² sM² (1 - rho_m) + 2 s² (1 - rho_y) = (a b D / z)², with z the normal quantile of the threshold (sign reversed for `outcome_order = "lower"`).
**There is a line only if z and a b D are not 0 and have the same sign;** the square hides this, and without the check the line of 1 - threshold would be drawn.
It is cut at the border of the grid and drawn between its two end points. If it does not meet the grid, there is no line and no key entry and, unless another note about the threshold is already shown, a note says "The threshold 0.650 is not reached in the evaluated grid."
The ends are compared with a relative tolerance of 1e-9. A line shorter than that meets the grid in one corner only; the corner gets a crossing point labeled "threshold 0.650".
The stored `@crossings` do not change.

**Color limits.** With d the distance of a cell from 0.5, the scale runs from 0.5 to 0.5 ± m, on the side where P_med lies. m is twice the 90th percentile of d, but at least the distance of the independence value, at most the largest d, and never less than .01.
If every d is 0, the limits are .49 and .51. The threshold does not widen the scale, since its line has its own key entry.
A note gives the range: "P_med runs from 0.538 to 1.000 in the evaluated grid." If m is below the largest d, it goes on: "Values beyond 0.768 have the darkest color." A result with a zero effect needs no such note.
The limits and this note are for the new drawing only; today's drawing keeps its scale and does not print the note.
Reason (run): with the default scenarios one corner has P_med = 1 or 0, and on a full scale 90% of the cells look alike.

There are no gray helper lines in the new drawing. Today's drawing keeps them, because it has no color scale.

## 4. Which drawing is used

1. The class is looked up when a plot is drawn: medfit >= 0.28.0 is installed and exports `SensitivityPlotData`. Otherwise `plot()` draws the old way, without a message.
2. Only the call that builds the object is guarded. If medfit refuses it, `plot()` draws the old way and warns: "medfit <version> did not accept the plot data (<its message>), so the older drawing is used. Please update probmed." The warning has the class `probmed_warning_plot_fallback`.
3. Errors in our own conversion and errors while drawing are not caught. A device that is too small gives medfit's own message.
4. `autoplot()` has no older drawing. Without the class it stops: "autoplot() needs medfit 0.28.0 or later, which is not on CRAN yet. Install it with remotes::install_github(\"data-wise/medfit@v0.28.0\"), then restart R." A refusal by medfit stops with medfit's message. Without ggplot2, `ggplot2::autoplot` does not exist, so nothing is needed.
5. The method is registered through an S7 external generic, with ggplot2 in Suggests. A trial passed `R CMD check` with CRAN's medfit and dispatched with S7 0.2.2 and 1.0.1, whichever package loads first. The class is never written as `medfit::SensitivityPlotData` in the code.

## 5. The legend of today's drawing

In the trace and range plots it moves to the right of the plot, in a margin as wide as its text. If that would leave less than half of the figure region (`par("fin")`) for the plot, it stays inside, as today, so that small devices still work.
The legend names only what is drawn, the crossing point included. Title, subtitle and notes shrink to the width of the figure. `par()` is restored, except inside `par(mfrow)`, where the next panel must follow as today.

## 6. Tests, written first

- **Data, without medfit:** the threshold line against an independent root search on the stored probability function, for a steep line, a coarse grid, a line that leaves the grid, one that misses it, one corner (threshold = the attainable end next to 0.5, for several parameter pairs),
  a threshold on the other side of 0.5 for both outcome orders, and a negative effect. The color limits and their note. All texts of section 2.
- **Object, medfit >= 0.28.0:** every number, end marker, role, label and note of the plot data is in the object, for all five combinations and for: flat results (no crossing point), an effect that is zero up to rounding and one of .0004 on the default grid, one `rho` value, one scenario row, crossings outside the grid, thresholds of .01 and .99, a very narrow class A range, integer grids. Each is built without a warning and drawn by `plot()` and `autoplot()` in the requested type (compared by data, since two titles are the same).
- **Choice of drawing:** no class; a class that refuses (warning once, one page, old drawing); a drawing error passes through; `autoplot()` messages.
- **Mistakes the tests must catch:** the threshold line from `@crossings`; open and closed ends swapped; rows reversed; `rho_m` and `rho_y` swapped; the sign for `"lower"` left out; a line for a threshold on the other side of 0.5; `type` ignored; the fallback also catching a drawing error.
- **Old drawing:** with the legend outside, no part of a curve lies under it, also in two 7 x 5 inch panels side by side; small devices still draw; each legend entry has the color, line and symbol of its item; the contour does not print the color note.
- One hosted job, `.github/workflows/plots-medfit.yaml`, on pull requests into `dev` and `main` that touch these files, installs medfit v0.28.0 and runs the plot test files with no skip allowed.

## 7. Files and documents

New `R/sensitivity-plot.R` with the plot code, moved out of `R/sensitivity-probability.R`; `R/zzz.R` only if registration needs it; `DESCRIPTION` (ggplot2 in Suggests); tests in a new `test-sensitivity-plot.R`; the two title checks in `test-sensitivity-probability.R` change to the new titles. `autoplot()` is documented on the existing plot page, so the reference index does not change.
The sensitivity article, `CLAUDE.md` and NEWS (new `autoplot()`; the look depends on the installed medfit; how to get medfit 0.28.0; new titles; the legend fix).

## 8. Not in this spec

A plot for `pmed()` results or `pmed_sensitivity()` (#195 stays open), pictures in the article, an option to choose the drawing by hand, and #248.

## 9. Adversarial review (2026-12-27)

Three reviewers (mathematics and texts, behavior, tests and scope), each with a second reviewer who tried to disprove the findings. 21 findings, several found by more than one; all held at least in part and are worked in above.
The largest: the threshold line lacked its sign condition; the color limits collapsed for very small effects; the color note would have been false in today's drawing. No decision of the author was contradicted.
