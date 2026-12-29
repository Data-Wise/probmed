# Solve the separation program, and rule separation out where its optimum allows that

With separation the optimum is at least 1 for every allowance above the
rounding error. The optimum is concave in the allowance, so the line
through two of its values is an upper bound at allowance 0. The parts
that only the allowance adds, however many rows there are, cancel in it.

## Usage

``` r
.separation_bound(basis, s, slack)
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

A list with the `answer` (`"separated"` means not ruled out) and the
direction `beta`.
