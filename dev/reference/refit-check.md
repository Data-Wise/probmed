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

A logical column `L` gives the coefficient `LTRUE` (or `LFALSE` without
an intercept). When the data also hold a numeric or logical column of
that name, the refit uses that column, which may be why it disagrees
(#223). An extract with a saved design does not rebuild its columns, so
it gets no hint. Only a plain logical column is recognized, not a term
such as `C > 0` or `factor(L)`.

## Usage

``` r
.refit_agreement(extract, strict = FALSE)

.refit_equation(extract, eq, strict = FALSE)

.refit_compare(extract, eq, fit, X, y, nm, strict = FALSE)

.refit_name_hint(extract, reason = "refitted", formula = FALSE)

.refit_stop(check, extract)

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

- fit:

  The unweighted refit from
  [`lm.fit()`](https://rdrr.io/r/stats/lmfit.html) or
  [`glm.fit()`](https://rdrr.io/r/stats/glm.html), or `NULL`.

- X, y, nm:

  The design, the response and the coefficient names of the refit.

- reason:

  The reason of the check; only a disagreement of the refitted
  coefficients or residual SDs can come from a wrong column.

- formula:

  Also offer the formula interface as a remedy.

- check:

  The list from `.refit_agreement()`.

## Value

A list: `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be
checked), `reason` (why not, for `FALSE` or `NA`) and `vcov_agrees`
(binary equations' model-based covariance; `NA` when not compared).

`.refit_compare()`: the list that `.refit_equation()` returns.

`.refit_name_hint()`: a sentence to append to a stop, or `""`.
