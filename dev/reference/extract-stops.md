# Stops for models that `pmed()` would compute wrongly (#247)

An extract holds coefficients and their names. For five kinds of
[`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
model the numbers do not mean what the name suggests, or a term moves
with the mediator while
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
holds it fixed:

The record comes first. Without it, the `contrasts` attribute of a data
column counts, except when a level is not observed:
[`lm()`](https://rdrr.io/r/stats/lm.html) then drops the attribute.

Standardization rebuilds a column `G1` as the indicator of level `1`.
The mediator model matters, and the outcome model only for a binary
outcome: a covariate cancels in a Gaussian one. A saved design of the
formula interface is used as fitted, whatever its coding.

The mean of a level is its row of the contrast matrix times the
coefficients. So a coefficient is the difference between two levels
exactly when their rows differ by 1 in its column and nowhere else. That
holds for treatment contrasts, (-0.5, 0.5), centered treatment contrasts
and
[`MASS::contr.sdif()`](https://rdrr.io/pkg/MASS/man/contr.sdif.html).
The level with the larger row must be the later one, or the one that the
column marks as an indicator.

Without an intercept, such a coefficient is the mean of an arm, not a
difference. `0 + site + arm` has none for the reference arm and is
accepted.

Another spelling of the mediator, such as `factor(M)` for a binary one
or `d$M`, is accepted when an unweighted refit of the stored column
gives the extract.

Each data column that an outcome term uses, other than as itself, gets
the test of
[`.product_column()`](https://data-wise.github.io/probmed/dev/reference/product-column.md);
a factor is tested by the indicator of each level, the column it has in
a model.

`Z[, 2]` uses the second, and `Z[, "b"]` the one with that name. For any
other use, every column is tested.

From the recorded terms, or else from the coefficient names: the text of
a factor level is not a variable name, and `poly(XM, 2)1` names a column
of `poly(XM, 2)`.

## Usage

``` r
.extract_stops(extract, caller = "pmed()", additive = FALSE)

.equation_labels(extract, prefix)

.coded_factors(eq, data)

.coded_column(text, eq, data)

.covariate_coding(extract, eqs)

.treatment_coding(extract, eqs)

.is_level_difference(k, column)

.every_arm(extract, eqs)

.has_every_level(label, labels, eq, data)

.transformed_mediator(extract, eqs)

.hidden_product(extract, eq, additive = FALSE)

.matrix_columns(term, name, x)

.columns_in_terms(eq, labels, data)
```

## Arguments

- extract:

  A
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  or
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- caller:

  The function named in the message.

- additive:

  Is `extract` for
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
  which takes additive Gaussian models with one mediator only? The
  coding of factors does not matter there.

- prefix:

  The prefix of one equation's estimates, such as `"m1_"`.

- eq:

  One entry of
  [`.equation_record()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md).

- data:

  The stored data, or `NULL`.

- text:

  A coefficient name, or one of its components.

- eqs:

  The list from
  [`.equation_record()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md).

- k:

  A contrast matrix with a row per level.

- column:

  The number of the treatment's column.

- label:

  The coefficient name of one level.

- labels:

  The coefficient names of the equation.

- term:

  The text of a term.

- name, x:

  The name of the data column, and the column as a matrix.

## Value

`.extract_stops()`: `NULL`, invisibly, or an error.

`.equation_labels()`: the names of its estimated coefficients, without
the prefix.

`.coded_factors()`: a list with one entry per factor: `names` (as
written in a coefficient name), `levels`, and `coding`: `"indicators"`,
`"other"`, a contrast matrix with a row per level, or `NULL` when
unknown.

`.coded_column()`: the entry of `.coded_factors()` with `prefix` and
`column` (the text after the factor's name), or `NULL` when no factor or
more than one explains the name, or when it is the name of a numeric
variable.

`.covariate_coding()`, `.treatment_coding()`, `.every_arm()`,
`.transformed_mediator()` and `.hidden_product()`: what is wrong and
what to do, for the message, or `NULL`.

`.is_level_difference()`: is the coefficient of `column` the mean of one
level minus that of another?

`.has_every_level()`: does every level of the variable behind `label`
have a coefficient?

`.matrix_columns()`: column numbers.

`.columns_in_terms()`: a character vector with the term, named by the
data column.

## Details

- a factor covariate that is not coded by level indicators, when P_med
  is standardized over it;

- a stored product of the treatment and a mediator inside another
  outcome term, such as `poly(XM, 2)`;

- a mediator model fitted for a transformed mediator (`log(M) ~ ...`);

- in a parallel model, a factor treatment whose coefficient is not
  active minus reference;

- in a parallel model, a mediator model with a coefficient for every arm
  and no intercept.

The stops read medfit's record of each equation
([`.equation_record()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md))
and, without it, the coefficient names and the stored data. What neither
shows is unknown and does not stop. Names and recorded terms are read as
text and not evaluated, and no contrast function is called. The
exception is the treatment and mediator column of the product test,
which
[`.design_column()`](https://data-wise.github.io/probmed/dev/reference/dot-design_column.md)
rebuilds as in 0.7.5: it evaluates only a plain call of
`.label_functions`, such as `log(X)`.
