# Solve the linear program of `.detect_separation()`

Solve the linear program of
[`.detect_separation()`](https://data-wise.github.io/probmed/dev/reference/dot-detect_separation.md)

## Usage

``` r
.separation_program(basis, s, slack)
```

## Arguments

- basis:

  The list from
  [`.separation_basis()`](https://data-wise.github.io/probmed/dev/reference/dot-separation_basis.md).

- s:

  The response as -1 and 1.

- slack:

  How far below 0 a margin may be.

## Value

A list with the `answer` and, when the solver finished, the `optimum`
and the direction `beta`.
