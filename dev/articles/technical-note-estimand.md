# Technical note: the P_med estimand

[Home](https://data-wise.github.io/probmed/dev/) › Technical note: the
P_med estimand

**Use this when:** you need the formal definition.

## Definition

For treatment contrast \\x\\ (treated) versus \\x^\*\\ (control),
mediator \\M\\ and outcome \\Y\\:

\\P\_{med} = P\\Y(x, M(x)) \> Y(x, M(x^\*))\\ + \tfrac12 P\\Y(x, M(x)) =
Y(x, M(x^\*))\\.\\

Treatment is held at \\x\\ in both potential outcomes. Only the mediator
is varied, and its two draws are independent. This is Definition 1.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
computes it in
[`.pmed_exact()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_exact.md)
(`R/evaluator.R`); `evaluator = "simulate"` uses
[`.pmed_core_simple()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_core_simple.md)
(`R/compute-core.R`).

## Consequences

- **Mediation only.** Treatment stays fixed. For additive Gaussian
  outcomes the shared treatment term cancels. For binary outcomes it can
  change the risk difference and the score.
- **Null value.** \\P\_{med} = 0.5\\ when the mediator shift has no
  effect, so values above 0.5 indicate positive mediation.
- **Ties.** The half weight for ties makes the estimand well defined for
  discrete outcomes.
- **Scale free and bounded.** It is a probability, so it lies in \[0,
  1\] regardless of units.

## Gaussian closed form

For a Gaussian mediator with path \\a\\, outcome path \\b\\, mediator
error SD \\\sigma_m\\ and outcome error SD \\\sigma_y\\, and a unit
treatment contrast,

\\P\_{med} = \Phi\\\left(\frac{a b}{\sqrt{2\\(b^2 \sigma_m^2 +
\sigma_y^2)}}\right),\\

which is about 0.563 at \\a = b = 0.5\\, \\\sigma_m = \sigma_y = 1\\.
`test-pmed-estimand.R` checks the implementation against this formula,
checks invariance to \\c'\\, and checks that the indirect effect equals
\\a b\\.

## With a treatment-by-mediator interaction

Let the outcome model be \\E\[Y \mid X, M\] = i + c' X + b M + d X M\\,
with a single residual variance \\\sigma_y^2\\ at every treatment level.
In the manuscript’s notation, \\a = \beta_1\\, \\b = \theta_2\\ and \\d
= \theta_3\\. When treatment is fixed at the outcome-model treatment
level \\h\\ in both potential outcomes, the mediator slope is
\\\theta_M(h) = b + d h\\. The estimand takes the two mediator values as
independent draws, with independent Gaussian outcome residuals with the
same pooled variance. With \\\Delta = x\_{value} - x\_{ref}\\, the
mediator contrast is \\M(x\_{value}) - M(x\_{ref}) \sim N(a\Delta,\\
2\sigma_m^2)\\, the mediated shift \\D_h\\ has variance
\\2\\(\theta_M(h)^2 \sigma_m^2 + \sigma_y^2)\\, and

\\P\_{med}(h) = \Phi\\\left(\frac{a \Delta\\
\theta_M(h)}{\sqrt{2\\(\theta_M(h)^2 \sigma_m^2 +
\sigma_y^2)}}\right).\\

The two outcome-model treatment levels are

- \\h = x\_{value}\\ (Definition 1, the default
  `outcome_treatment = "x_value"`): \\\theta_M = b + d\\x\_{value}\\.
- \\h = x\_{ref}\\ (`outcome_treatment = "x_ref"`): \\\theta_M = b +
  d\\x\_{ref}\\.

The result reports `ie_estimate`, the indirect effect per unit of
treatment, \\a\\\theta_M(h)\\; for the parametric bootstrap it is the
mean of the draw-wise products and for a complete nonparametric
bootstrap the mean of the valid products. The natural indirect effect
(NIE) for the contrast is \\\Delta\\ a\\\theta_M(h)\\, reported as
`nie_estimate`. With \\d = 0\\ both outcome-model treatment levels give
the additive formula above.

For \\x\_{ref} = 0\\ and \\x\_{value} = 1\\, \\\Delta = 1\\, and the two
expressions are the manuscript’s common-variance results for the
interaction model with treatment fixed at the treated level (\\h = 1\\)
and at the control level (\\h = 0\\). A continuous treatment and a
general contrast \\x\_{value} - x\_{ref}\\ extend these results. The
manuscript also allows the outcome residual variance to differ by arm,
\\\sigma\_{Y,x}^2\\;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
estimates one pooled residual variance, so it assumes a common variance
across arms.

For MBCO the interaction column is entered as \\(X - h) M\\. Since \\d X
M = d (X - h) M + d h M\\, the coefficient of \\M\\ in that
parameterization is \\b + d h = \theta_M(h)\\. MBCO inverts profile
likelihood-ratio tests over candidate values of \\P\_{med}\\; for a
nonzero contrast, the test of \\P\_{med} = 0.5\\ uses the union null \\a
= 0\\ or \\\theta_M(h) = 0\\, and the second branch statistic tests
\\\theta_M(h) = 0\\. Under the additive model this is the test of \\b =
0\\.

## Identification

The independent draws specify a joint distribution across scenarios.
Sequential ignorability alone does not determine that distribution.

Identification of the mediated shift requires the usual sequential
ignorability conditions, including no unmeasured mediator-outcome
confounding. That assumption is not testable.

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
