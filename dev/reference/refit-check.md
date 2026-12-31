# Refit agreement check for bare additive extracts (#209)

An extract may be edited, and one from medfit before 0.27.0 has no
record of weights or an offset (see `.recorded_fit()` for the record),
so [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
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

`.equation_record()` reads medfit's property `equations` (medfit 0.27.0
or later). The property is looked up in the object, not in the installed
medfit: an extract may have been saved under another version. The
attribute `probmed_equations` replaces it when
[`.xm_as_mediation()`](https://data-wise.github.io/probmed/dev/reference/dot-xm_as_mediation.md)
could not store it. What is not recorded is unknown, never "plain". The
record is not evaluated or checked against the data, and it does not see
later edits, so the refit check stays.

Without medfit's record of the mediator equation, only the refit tells
`M ~ X` from `log(M) ~ X`. When that cannot run either, the note names
each such mediator. An SEM names its response and needs no note.

## Usage

``` r
.refit_agreement(extract, strict = FALSE)

.refit_equation(extract, eq, strict = FALSE)

.refit_compare(extract, eq, fit, X, y, nm, strict = FALSE)

.refit_name_hint(extract, reason = "refitted", formula = FALSE)

.equation_record(extract)

.all_near(values, target, tol)

.recorded_fit(extract)

.recorded_fit_stop(extract, caller = "pmed()")

.refit_stop(check, extract)

.refit_warn(check, extract)

.response_note(extract)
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

- values:

  Numeric vector, or `NULL`.

- target, tol:

  Numbers.

- caller:

  The function named in the message.

- check:

  The list from `.refit_agreement()`.

## Value

A list: `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be
checked), `reason` (why not, for `FALSE` or `NA`) and `vcov_agrees`
(binary equations' model-based covariance; `NA` when not compared).

`.refit_compare()`: the list that `.refit_equation()` returns.

`.refit_name_hint()`: a sentence to append to a stop, or `""`.

`.equation_record()`: a list with one entry per equation, named `m` (or
`m1`, `m2`, ... for parallel mediators) and `y`. Each entry holds
`label` (a phrase that names the equation), `weighted` and `offset`
(`TRUE`, `FALSE`, or `NA` when unknown), `rows` (the number of fitted
rows, or `NA`), `design` (`TRUE` when the design is recorded), and
`terms`, `contrasts` and `xlevels`. With `design = TRUE`,
`contrasts = NULL` means that the equation has no factor; with
`design = FALSE` all three are `NULL` and unknown. Weights within 1e-8
of 1 count as none, because `n * w / sum(w)` rounds. An offset counts as
none only when it is exactly 0 in every row, because it has the units of
the response.

`.recorded_fit()`: a list with `found`, a phrase that names an equation
with weights or an offset, or `NULL`; and `plain`, `TRUE` only when
every equation is recorded without them.

`.response_note()`: a sentence that starts with a space, or `NULL`.
