# GRILL: probmed 0.8.0 plan (2026-12-25)

Target: `plan-release-0.8.0.md` (then a draft). Answers by the author.

## Decisions

1. **Closed-form coverage is a gate, not a report.** Pass rule fixed before the run; all three bootstraps, N = 250 and 1000;
   Hopper, with a pilot through `sbatch`. A method that fails ships without the closed form. Null cells stay out (#47 held).
   Evidence: `docs/reports/CALIBRATION-2026-10-14.md`, T20: coverage 0.977 to 0.945, median width 0.0354 to 0.0296.
2. **Exact P_med for binary outcomes, opt-in.** `"auto"` and `"closed_form"` use (1 + NIE) / 2 when the outcome is binary.
   The default stays `"simulate"`. A binary mediator with a Gaussian outcome has no such identity: `"auto"` simulates and
   `"closed_form"` stops. SPEC-190 needs a revision and review; the work lands after E5.
3. **Split into two releases, NIE first.** 0.8.0: NIE (E) and result methods (F). 0.9.0: closed form (D), exact binary P_med
   and the coverage gate. This reverses the approved D-before-E order, which was a choice and not a need.
4. **The medfit `equations` PR waits for a medfit release.** It merges into probmed once a released medfit has the record and a
   hosted check installs that version. Evidence: medfit 0.26.0 (latest release) lacks it; probmed CI installs CRAN 0.21.3.
   This reverses the draft plan's recommendation.
5. **Coverage is simulated once on Hopper and reported; users decide.** No coverage simulation in the tests, the harness, the
   local checks or CI. One run per release, before the release PR, with the commit, seed and job number recorded, and every
   result published, good or bad. Nothing is withheld automatically: the proposed 0.925 floor was not taken up, so a poor
   result goes to the author before release. This replaces the pass/fail gate of decision 1, for 0.8.0 and 0.9.0.
6. **Manuscript parity: add the 8 classroom estimates, nothing more.** Evidence, 2026-12-25: probmed 0.4.2 (cited in the paper) and
   0.7.4 give the same values for the Psychological Methods plug-in, bootstrap limits, MBCO limits (within 3e-15), high-recall
   plug-in and all 8 classroom plug-ins. The script's "unexplained" 0.67776800 and 0.62684835 are the means of the bootstrap
   draws, which the paper used until 2026-11-29 (`docs/RENV-NOTES.md` in the manuscript repository); correct that note. JRSS-B
   (arXiv 2612.23807) has no probmed calls, so it gets no parity check.
7. **A changed printed digit is reported, not blocking.** The current rule stays: drift rows are listed in the release pull
   request and never stop a release.
8. **S1 design: the October (T22) binary designs plus zero-effect cells.** Designs 2 to 5 of `CALIBRATION-2026-10-14.md` at N = 50,
   250 and 1000 for the three bootstraps (36 cells), plus 12 zero-effect cells (designs 3 and 4, N = 250 and 1000, a = 0;
   the exact zero cells are fixed in the manifest). 2,000 datasets per cell. The author knows the zero-effect cells touch #47;
   the hold on #47 itself stands. Report coverage over all datasets and among complete intervals, as in October.
9. **Print the NIE first, with its unit; show the product of coefficients only where it differs.** Changes SPEC-191-195, which kept
   the label "Product of Coefficients" in every printout; the tests that pin it are edited in E2.

**Correction to decision 1's evidence.** The T20 figures (0.977 to 0.945) describe the model bootstrap before its repair (T21). The
rerun T22 no longer shows the inflation (Gaussian, N = 1000: 0.9345). The parametric and nonparametric bootstraps still
simulate each draw independently, so the closed form matters most there.
10. **0.9.0 gives the closed form to all three bootstraps, the model bootstrap last.** The order D2, D3, D4 stands.
11. **No `autoplot()` in 0.8.0.** It stays in #195, which stays open; ggplot2 is not added to Suggests. The deferred
    dichotomized-outcome helper can stay there too, so no separate issue is needed.

## Open questions

- None that block 0.8.0. Later idea: a tool that simulates coverage from the user's own fitted model.
