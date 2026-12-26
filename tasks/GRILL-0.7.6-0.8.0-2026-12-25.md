# Grill: 0.7.6 and 0.8.0 (2026-12-25)
1. After 0.7.5: a small 0.7.6 with stops for the wrong P_med cases of #247 (author).
Input, medfit session (opinion only): prototype the sensitivity plot class in probmed; move it to medfit when a second package uses it; data-only S7 class, base plot(), no ggplot2.
2. 0.7.6 = the stops of #247 (and `M1 ~ 0 + arm`) plus the parallel mbco intervals (#248) (author).
3. The sensitivity plot class is built in medfit (author; against the advice of both sessions).
4. medfit plot class: data-only, with base plot() and autoplot() (ggplot2 in Suggests) from the start; spec first (author).
5. probmed 0.8.0 does not wait for it: 0.8.0 = NIE, as.data.frame(), confint(). probmed's plots move over in the first release after medfit has the class.
6. 0.7.6 parallel mbco: exact indirect-effect limits; the one-mediator optimizer fix for P_med, checked against an independent solver. Short math spec and one review first.
Changed since the draft: the wider parallel residual check was withdrawn from 0.7.5; it needs the design, residuals and treatment contrast from medfit.
7. 0.7.6 also carries PR #245 (stop on recorded weights or an offset), updated for the released medfit; the record stays optional, so the minimum medfit version does not rise.
8. The 0.8.0 coverage run keeps its 48 cells x 2,000 data sets; it starts only after the review of the interval code is closed.
9. Review rule: after two rejected rounds on the same piece, simplify it to the previous behavior or move it out of the release, and tell the author what was dropped.
10. S1 also covers the Gaussian design (12 cells, 60 in all).
11. No cells with both paths 0 in S1; the report says so.
12. Printout: P_med first; the NIE leads the indirect-effect block. Replaces decision 9 of the first grill.
