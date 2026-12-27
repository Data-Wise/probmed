# GRILL: the release after probmed 0.9.0 (2026-12-27)

Answers by the author.

## Decisions

1. **Theme: the sensitivity plots,** drawn from medfit's class `SensitivityPlotData`.
2. **Use medfit's GitHub release** (v0.28.0 has the class; CRAN has 0.21.3, without it). This replaces decision 7 of `GRILL-release-0.9.0-2026-12-26.md`, which waited for CRAN.
3. **Require medfit >= 0.28.0 only for the plots.** The package minimum stays 0.21.3.
4. **With an older medfit, `plot()` keeps today's drawing.** Nobody loses a plot. The old drawing can go once CRAN has a medfit with the class and the class is no longer experimental, because decision 10 needs it until then.
5. **Only the three existing plots move:** trace, contour and range of `pmed_probability_sensitivity()`. They gain `autoplot()`. The histogram of `pmed()` results stays (the class has no histogram), and
   `pmed_sensitivity()` gets no plot. The `autoplot()` part of #195 stays open.
6. **The parallel MBCO limits (#248) go into the same release.** The recommendation was to leave them out, because two reviews rejected the draft.

### Plot details (asked with the three plots drawn both ways)

7. **Move the legend out of the plot in today's drawing too.** In the trace plot it can hide part of a curve. Users of CRAN's medfit keep that drawing for an unknown time.
8. **The new contour plot has no gray helper lines.** It has a color scale, which today's lacks, and the label of a helper line can hide the independence marker. The threshold line, the 0.5 line when it is in range, and the marker stay.
9. **Titles in plain words, the assumption number in the subtitle.** For example "P_med when the two potential outcomes are correlated", then "Relaxes assumption A5". The author approves the exact wording in the spec.
10. **If a later medfit refuses our data, `plot()` draws the old way and warns.** The tests treat that warning as a failure. `autoplot()` stops with a clear message.

## Facts checked


- The manuscript draws its residual-correlation figure with its own code, so a new look of probmed's plots does not touch it. Its numbers already have accuracy rows in `scripts/parity-manuscript.R`.
- medfit's class draws curves, bands, intervals and surfaces, with `plot()` (base) and `autoplot()` (ggplot2). It is experimental and may change without a deprecation period.

## Not raised again

The coverage results stay as reported (no second run). #47 stays held. The release is GitHub only; CRAN needs the author's word.
