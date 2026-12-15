# Validate the user-facing controls of `pmed_probability_sensitivity()`

`rho` and `scenarios` are `NULL` when not supplied. `rho` belongs to
Method 1 and `scenarios` to Method 2; the other method's argument is an
error.

## Usage

``` r
.pps_validate_args(
  method,
  held_arm = 1L,
  outcome_order = "higher",
  rho = NULL,
  scenarios = NULL,
  threshold = 0.5
)
```
