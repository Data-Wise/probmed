# Find a hand-built `X * M` column entered as a covariate (#219)

A column that equals the product of the treatment and a mediator,
entered under its own name, makes the model an interaction model, but
probmed would hold the column fixed while the mediator varies and lose
the interaction part of the mediated effect. `.product_column()` asks,
for each mediator and for one outcome-model column at a time, whether
the column equals `(X - mean(X)) * (M - mean(M))` up to a linear
function of the treatment and the mediators, so a rescaled or centered
product is found too. Testing one column at a time matters: a joint test
flags additive models with a few discrete covariates in small samples.

## Usage

``` r
.product_column(extract)

.product_design(extract)

.two_arms(label, data)

.product_match(z, main)

.product_column_text(extract, mediator, column, issue = TRUE)

.product_column_advice(treatment, mediator, column)

.product_term(treatment, mediator)

.takes_interaction(extract)

.product_column_stop(extract)
```

## Arguments

- extract:

  A
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  or
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- z:

  One column.

- main:

  The columns of the treatment (first) and the mediators.

- mediator, column:

  The mediator and the column found.

- issue:

  Name the GitHub issue?

- treatment:

  The treatment name.

## Value

`.product_column()`: `NULL`, or a list with `mediator` and `column`.
`.product_column_text()`: the first part of the message.
`.product_column_advice()`: what to write instead, for a supported
model. `.product_column_stop()`: `NULL`, invisibly, or an error.

`.product_design()`: `NULL` when the treatment or a mediator cannot be
rebuilt, or a list with `main` (their columns), `mediators` and
`column()`, which returns the column behind a label.

`.two_arms()`: for a treatment such as `factor(X)1`, or a factor with
contrasts such as (-0.5, 0.5), the 0/1 column of the two-valued variable
behind it, or `NULL`. Every coding of two arms gives the same product up
to a linear function, so the label is not evaluated.

`.product_match()`: the index of the mediator whose product with the
treatment `z` is, up to a linear function of `main`, or `NULL`.

`.takes_interaction()`: does the formula interface accept `X:M` for this
model?

## Details

The columns are those the computing methods use: the saved design of a
formula-interface extract, otherwise columns rebuilt by
[`.design_column()`](https://data-wise.github.io/probmed/dev/reference/dot-design_column.md).
A covariate that cannot be rebuilt is passed over. Each column is
compared on the rows where it, the treatment and the mediators are
observed. Not found: a rounded or noisy product, a nonlinear function of
the mediator, and the other cases listed under
[`?"pmed-formula"`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md).
