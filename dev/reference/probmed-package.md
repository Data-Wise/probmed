# probmed: Probabilistic Effect Sizes for Causal Mediation Analysis

Let \\x\\ denote treatment and \\x^\*\\ control. Hold treatment fixed at
\\x\\ and compare \\A = Y(x, M(x))\\ with \\B = Y(x, M(x^\*))\\. The
comparison varies only the mediator input. The score is the probability
that A exceeds B plus half the probability of a tie. \$\$P\_{med} = P(A
\> B) + 0.5 P(A = B)\$\$ Scores above 0.5 mean that A exceeds B more
often than B exceeds A. Scores below 0.5 mean the reverse. A score of
0.5 can arise when all pairs tie or when increases and decreases are
equally likely.

## Key Features

- **Scale-free interpretation**: \\P\_{med} \in \[0, 1\]\\ is unchanged
  when the same strictly increasing transformation is applied to both
  outcomes

- **Flexible estimation**: Works with GLMs, SEM (via lavaan), and other
  fitted models

- **Comprehensive reporting**: Provides both \\P\_{med}\\ and the
  natural indirect effect on the response scale, with confidence
  intervals

- **Multiple mediators**: Supports parallel mediation structures

- **Bootstrap inference**: Parametric and nonparametric bootstrap for
  confidence intervals

- **S7 OOP architecture**: Modern, type-safe object system for
  extensibility

## Main Functions

- [`pmed`](https://data-wise.github.io/probmed/dev/reference/pmed.md):
  Compute \\P\_{med}\\ from formulas or extracted objects

- [`extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md):
  Extract mediation structure from fitted models

## Supported Model Types

- **lm/glm**: Native support for linear and generalized linear models

- **lavaan**: Structural Equation Models with FIML and robust estimators

- **mediation**: Direct integration with mediate() objects

## Getting Started

The basic workflow involves three steps:

1.  Specify your mediation model (outcome and mediator formulas)

2.  Choose an inference method (parametric bootstrap recommended)

3.  Interpret results (both \\P\_{med}\\ and the natural indirect
    effect)


    # Example workflow
    library(probmed)

    # Generate example data
    set.seed(123)
    n <- 200
    data <- data.frame(X = rnorm(n), C = rnorm(n))
    data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
    data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)

    # Compute P_med with bootstrap CI
    result <- pmed(
      Y ~ X + M + C,
      formula_m = M ~ X + C,
      data = data,
      treatment = "X",
      mediator = "M",
      method = "parametric_bootstrap",
      n_boot = 1000
    )

    print(result)

## Learn More

- [Package Website](https://data-wise.github.io/probmed/)

- [`vignette("introduction", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/introduction.md)

- [`vignette("lavaan-integration", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md)

- [`vignette("mediation-integration", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md)

## References

Imai, K., Keele, L., & Tingley, D. (2010). A general approach to causal
mediation analysis. *Psychological Methods*, 15(4), 309-334.

MacKinnon, D. P. (2008). *Introduction to Statistical Mediation
Analysis*. Lawrence Erlbaum Associates.

## See also

Useful links:

- <https://data-wise.github.io/probmed/>

- <https://github.com/data-wise/probmed>

- Report bugs at <https://github.com/data-wise/probmed/issues>

## Author

**Maintainer**: Davood Tofighi <dtofighi@gmail.com>
([ORCID](https://orcid.org/0000-0001-8523-7776)) \[copyright holder\]

Authors:

- Davood Tofighi <dtofighi@gmail.com>
  ([ORCID](https://orcid.org/0000-0001-8523-7776)) \[copyright holder\]
