# The treatment contrast `x_value - x_ref`

Adding 0 makes the difference double, because the difference of two
integers overflows beyond 2^31 - 1.

## Usage

``` r
.contrast(x_ref, x_value)
```

## Arguments

- x_ref, x_value:

  The two treatment levels.
