# Say that a standardized extract has its contrast in standard deviations

The default contrast, 0 to 1, is then one standard deviation of the
treatment, not one group against the other. Only medfit's record
(`residual_params`) tells.

## Usage

``` r
.standardized_units_message(extract)
```

## Arguments

- extract:

  An extract with one or several mediators.

## Value

`NULL`, after a message of the class `probmed_standardized_units` for a
standardized extract.
