# Core P_med Computation Dispatcher

`outcome_treatment` is `NULL` when the caller did not supply it. For an
extract carrying the `probmed_xm` marker the effective rule is the
supplied value, else the marker's, else `"x_value"`; the outcome-model
treatment level is resolved here from this call's contrast and recorded
in `@diagnostics$outcome_treatment_level`.

## Usage

``` r
.pmed_compute(
  extract,
  x_ref,
  x_value,
  method,
  n_boot,
  ci_level,
  seed,
  n_sim = 10000,
  outcome_treatment = NULL,
  evaluator = "exact",
  ...
)
```
