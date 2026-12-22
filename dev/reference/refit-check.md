# Refit agreement check for bare additive extracts (#209)

[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
records no weights, offset, row index or formula, so
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
refits each equation without weights on `extract@data`, using the design
that the computing methods use (the saved design of a formula-interface
extract, otherwise one rebuilt by
[`.design_column()`](https://data-wise.github.io/probmed/dev/reference/dot-design_column.md)),
and compares every coefficient (and, for a Gaussian equation, the
residual SD) with the extract. Agreement is not proof: weights or an
offset that leave every compared quantity unchanged pass (for example,
constant weights in a binary equation change only its covariance, which
is compared but only warns).

## Usage

``` r
.refit_agreement(extract, strict = FALSE)

.refit_equation(extract, eq, strict = FALSE)

.refit_stop(check)

.refit_warn(check)
```

## Arguments

- extract:

  A
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  (an `X:M` extract with the `probmed_xm` marker is checked with
  `strict = TRUE`).

- strict:

  Also require each equation's covariance block to equal the model-based
  one and a zero cross-equation block (the `X:M` path, \#211).

- eq:

  `"m"` (mediator equation) or `"y"` (outcome equation).

- check:

  The list from `.refit_agreement()`.

## Value

A list: `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be
checked), `reason` (why not, for `FALSE` or `NA`) and `vcov_agrees`
(binary equations' model-based covariance; `NA` when not compared).
