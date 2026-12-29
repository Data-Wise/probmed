# Compute P_med: Probabilistic Effect Size for Mediation

Compute \\P\_{med}\\, a scale-free probabilistic effect size for
mediation analysis, along with the natural indirect effect on the
response scale and the product of coefficients (\\a \times b\\).
Provides point estimates and confidence intervals.

\\P\_{med}\\ represents \\P(Y(x, M(x)) \> Y(x, M(x^\*))) + \tfrac12
P(Y(x, M(x)) = Y(x, M(x^\*)))\\: the probability that the outcome under
treatment with the mediator at its treated level exceeds the outcome
under treatment with the mediator at its control level (a one-half
correction is added for ties). Both potential outcomes hold treatment at
\\x\\, so only the mediator input varies. The shared treatment term
cancels with an additive Gaussian outcome. With a binary outcome it can
change the risk difference and the score.

## Usage

``` r
pmed(object, ...)
```

## Arguments

- object:

  Either:

  - A `formula` for the outcome model (most common; see
    [`pmed-formula`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
    for its arguments and limits)

  - A
    [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
    object from
    [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)

  - A
    [`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
    object (treatment-by-mediator interaction; see
    [`pmed-InteractionMediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-InteractionMediationData.md))

  - A
    [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html)
    object (several mediators; see
    [`pmed-ParallelMediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-ParallelMediationData.md))

- ...:

  Additional arguments passed to methods (see method documentation)

## Value

`PmedResult` object containing:

- `estimate`: P_med point estimate

- `ci_lower`, `ci_upper`: Confidence interval bounds

- `nie_estimate`, `nie_ci_lower`, `nie_ci_upper`: natural indirect
  effect on the response scale (see Details) and its interval

- `ie_estimate`: coefficient product on the fitted scales

- `ie_ci_lower`, `ie_ci_upper`: IE confidence interval

- `boot_estimates`: Bootstrap distribution (if applicable)

- `method`: Inference method used

## Details

For additive Gaussian extracted models, the plug-in may use a latent
mediator without an observed mediator column. The nonparametric
bootstrap requires observed variables for refitting.

The natural indirect effect (NIE) is \\E\[Y(x, M(x))\] - E\[Y(x,
M(x^\*))\]\\, with treatment held at the same level as in \\P\_{med}\\:
a risk difference for a binary outcome, in the outcome's units for a
Gaussian one. (Some authors call it the total natural indirect effect.)
It is computed from the coefficients without simulation and averaged
over the observed covariate rows. For a binary outcome \\NIE = 2
P\_{med} - 1\\. \\P\_{med}\\ is computed without simulation too, unless
the call says `evaluator = "simulate"` (see
[`pmed-formula`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)).
Reading either as causal needs no unmeasured confounding of the
treatment-mediator, treatment-outcome and mediator-outcome relations,
and no mediator-outcome confounder that the treatment affects.
`method = "mbco"` with several mediators gives no NIE interval, because
its limits can be too narrow (GitHub \#248).

With a Gaussian mediator and a logistic outcome model, the NIE of every
bootstrap draw is integrated numerically for every row, so large data
take longer: with 1,000 draws, about 40 seconds for 50,000 rows on a
laptop. Fewer draws (`n_boot`) shorten it.

## Methods

Available inference methods via `method` argument:

- `"parametric_bootstrap"` (default): Draw coefficients from a fitted
  normal approximation

- `"nonparametric_bootstrap"`: Resample rows and refit both equations

- `"model_bootstrap"`: Simulate responses and refit both equations

- `"mbco"`: Invert a likelihood-ratio test for Gaussian models

- `"plugin"`: Point estimate only, no CI

## See also

[`pmed-formula`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
for the formula interface,
[`extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
for extracting from fitted models,
[`pmed-ParallelMediationData`](https://data-wise.github.io/probmed/dev/reference/pmed-ParallelMediationData.md)
for several mediators acting together, and
[`pmed_probability_sensitivity`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
for sensitivity analyses of the result

## Examples

``` r
# Basic example with formula interface
set.seed(123)
n <- 200
data <- data.frame(X = rnorm(n), C = rnorm(n))
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)

# Compute with parametric bootstrap
result <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = data,
  treatment = "X",
  mediator = "M",
  method = "parametric_bootstrap",
  n_boot = 500
)
print(result)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.551 
#> 95% CI: [ 0.531 ,  0.573 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.201 
#> 95% CI: [ 0.119 ,  0.296 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 500 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 

# View bootstrap distribution
summary(result)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.551 
#> 95% CI: [ 0.531 ,  0.573 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.201 
#> 95% CI: [ 0.119 ,  0.296 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 500 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 
#> Bootstrap Distribution:
#>    Min. 1st Qu.  Median    Mean 3rd Qu.    Max. 
#>  0.5197  0.5435  0.5499  0.5506  0.5569  0.5845 
#> 
#> Standard Error: 0.01064123 
#> 
#> Source: stats::glm 
#> Sample size: 200 
plot(result)

```
