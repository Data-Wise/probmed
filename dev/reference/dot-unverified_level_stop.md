# Stop when only a refit could tell a factor level from an interaction

`G1:X` is level `1:X` of `G`, or with other contrasts column `G1` times
`X`. A refit that agrees settles it. Without one, the name counts as an
interaction (GitHub \#233).

## Usage

``` r
.unverified_level_stop(extract, check)
```

## Arguments

- extract:

  An additive extract that passed
  [`.check_supported_extract()`](https://data-wise.github.io/probmed/dev/reference/dot-check_supported_extract.md).

- check:

  The list from
  [`.refit_agreement()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md).
