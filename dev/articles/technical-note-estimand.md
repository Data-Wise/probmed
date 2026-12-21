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
is varied, and its two draws are independent. This matches Definition 1
of the manuscript and is implemented in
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
with \\\theta_M(h) = b + d h\\ the mediator slope at treatment level
\\h\\. Hold treatment at \\h\\ in both potential outcomes. The two draws
differ only through the mediator, so with \\\Delta = x\_{value} -
x\_{ref}\\ the mediator contrast is \\M(x\_{value}) - M(x\_{ref}) \sim
N(a\Delta,\\ 2\sigma_m^2)\\ and

\\P\_{med}(h) = \Phi\\\left(\frac{a \Delta\\
\theta_M(h)}{\sqrt{2\\(\theta_M(h)^2 \sigma_m^2 +
\sigma_y^2)}}\right).\\

The two holds are

- \\h = x\_{value}\\ (Definition 1, the default `hold_at = "x_value"`):
  \\\theta_M = b + d\\x\_{value}\\.
- \\h = x\_{ref}\\ (`hold_at = "x_ref"`): \\\theta_M = b +
  d\\x\_{ref}\\.

The effective path is \\b\_{\mathrm{eff}} = b + d h\\, and the indirect
effect reported with the result is \\IE = a\\\theta_M(h)\\. With \\d =
0\\ both holds give the additive formula above.

For MBCO the interaction column is entered as \\(X - h) M\\. Since \\d X
M = d (X - h) M + d h M\\, the coefficient of \\M\\ in that
parameterization is \\b + d h = \theta_M(h)\\, so the outcome-path null
is \\\theta_M(h) = 0\\ and the b0 branch statistic of the composite null
tests it. Under the additive model it is the test of \\b = 0\\.

The manuscript states this result for a binary treatment. A continuous
treatment and a general contrast \\x\_{value} - x\_{ref}\\ are an
extension, and so is the named option `hold_at = "x_ref"`.

## Identification

The independent draws specify a joint distribution across scenarios.
Sequential ignorability alone does not determine that distribution.

Identification of the mediated shift requires the usual sequential
ignorability conditions, including no unmeasured mediator-outcome
confounding. That assumption is not testable.

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
