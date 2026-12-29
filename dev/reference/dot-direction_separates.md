# Does a direction separate the data?

The solver returns ties only up to its tolerance and the allowance. The
direction is therefore first made orthogonal to the rows that are nearly
tied, apart from what is only rounding error in them. If those rows
leave no direction, nothing remains to separate the data.

## Usage

``` r
.direction_separates(basis, s, beta)
```

## Arguments

- basis:

  The list from
  [`.separation_basis()`](https://data-wise.github.io/probmed/dev/reference/dot-separation_basis.md).

- s:

  The response as -1 and 1.

- beta:

  The direction.
