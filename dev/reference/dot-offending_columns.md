# Model-matrix columns that use the treatment or the mediator beyond a main effect

An extract holds coefficient names, not terms, and a name such as
`X:factor(G)b` is not R code (GitHub \#233). The names are read by
[`.label_parts()`](https://data-wise.github.io/probmed/dev/reference/label-parts.md),
so text from a factor level does not count as a variable. A name that
cannot be read, or that has two readings, is flagged when the treatment
or mediator label is one of its `:`-separated pieces, or when the text
after a `:` uses one of their variables. Another level of the
treatment's own factor is a main effect. Reading a name can evaluate a
term, so callers wrap this in
[`.with_preserved_rng()`](https://data-wise.github.io/probmed/dev/reference/dot-with_preserved_rng.md).

## Usage

``` r
.offending_columns(extract, labels)
```

## Arguments

- extract:

  A medfit extract with one mediator.

- labels:

  Coefficient names of one equation, without the `m_` or `y_` prefix.

## Value

The names in `labels` that are not supported.
