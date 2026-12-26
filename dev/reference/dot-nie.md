# Read an NIE property of a result

Results saved by versions before 0.8.0 lack the `nie_*` properties: give
the default (#191).

## Usage

``` r
.nie(x, name)

.is_parallel_result(x)

.result_gaussian(x, which)
```

## Arguments

- x:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md).

- name:

  Name of the property.

- which:

  `"family_m"` or `"family_y"`; a parallel extract has neither and is
  Gaussian.
