# Package index

## Core Functions

Primary functions for computing P_med and extracting mediation
structures from fitted statistical models.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  : Compute P_med: Probabilistic Effect Size for Mediation
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
  : Compute P_med from Formula
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed-MediationData.md)
  : Compute P_med from MediationData
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed-InteractionMediationData.md)
  : Compute P_med from InteractionMediationData
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed-ParallelMediationData.md)
  : Compute parallel (joint) P_med from a ParallelMediationData object
- [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  : Extract a Mediation Structure from Fitted Models

## Sensitivity analysis

Additive bias thresholds for mean-based shares and scenario analyses for
the probability of mediated shift under residual correlation or
cross-world coupling.

- [`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md)
  : Sensitivity Analyses in probmed
- [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  : Catalog of Sensitivity Analyses
- [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
  : Describe a Sensitivity Result
- [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
  : Additive Bias Sensitivity for an Indirect-to-Total Ratio
- [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  : Sensitivity of the Probability of Mediated Shift

## S7 Class Definitions

Formal class structures for mediation analysis objects. These classes
define the object-oriented architecture of the package.

- [`PmedResult()`](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  : P_med Result Class
- [`PmedSensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedSensitivity.md)
  : Sensitivity Result for an Indirect-to-Total Ratio
- [`PmedProbabilitySensitivity()`](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  : Result class for probability-of-mediated-shift sensitivity

## Methods and Utilities

Generic methods for working with probmed objects, including print,
summary, confidence intervals, tables and visualization.

- [`print()`](https://data-wise.github.io/probmed/dev/reference/print-PmedResult.md)
  : Print PmedResult
- [`summary()`](https://data-wise.github.io/probmed/dev/reference/summary-PmedResult.md)
  : Summary Method
- [`plot()`](https://data-wise.github.io/probmed/dev/reference/plot-PmedProbabilitySensitivity.md)
  : Plot a probability-sensitivity result
- [`plot()`](https://data-wise.github.io/probmed/dev/reference/plot-PmedResult.md)
  : Plot Bootstrap Distribution
- [`as.data.frame()`](https://data-wise.github.io/probmed/dev/reference/as.data.frame-PmedResult.md)
  : Estimates and intervals of a result as a data frame
- [`confint()`](https://data-wise.github.io/probmed/dev/reference/confint-PmedResult.md)
  : Confidence intervals of a result

## Datasets

Reference data shipped with the package.

- [`multilevel_designs`](https://data-wise.github.io/probmed/dev/reference/multilevel_designs.md)
  : Design metadata for candidate multilevel studies
