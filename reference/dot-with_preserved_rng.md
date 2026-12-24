# Evaluate an expression without moving the random-number stream

A model term may draw random numbers each time its design is rebuilt, so
a check that rebuilds a design would otherwise change an unseeded result
(GitHub \#223). `.Random.seed` (which also records the generator kind)
is restored on exit, also after an error; if there was none, none is
left.

## Usage

``` r
.with_preserved_rng(expr)
```

## Arguments

- expr:

  Expression to evaluate; its value is returned.
