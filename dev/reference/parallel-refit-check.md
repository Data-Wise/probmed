# Refit agreement check for parallel extracts (#218)

A parallel extract is k single-mediator extracts that share one outcome
equation, so each mediator's view goes through
[`.refit_agreement()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md)
(#209). A mismatch in any view outranks an unverifiable one. The
parametric bootstrap draws from the aliases `a{j}` and `b{j}`, so these
and their covariance block must equal the structural coefficients they
copy.

## Usage

``` r
.parallel_refit_agreement(extract)

.parallel_view(extract, j)

.parallel_refit_stop(check, extract)

.parallel_refit_warn(check, extract)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- j:

  Index of the mediator.

- check:

  The list from `.parallel_refit_agreement()`.

## Value

A list with `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be
checked) and `reason`.
