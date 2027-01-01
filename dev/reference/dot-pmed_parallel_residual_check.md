# Record how the mediator residuals were treated, and warn where that matters

The user's model decides; the notes say what was assumed and what the
data show (tasks/SPEC-0.14.0-2027-01-01.md).

## Usage

``` r
.pmed_parallel_residual_check(
  res,
  extract,
  x_ref,
  x_value,
  from_data = .parallel_covariance(extract),
  used = from_data
)

.robust_se_warning(stated = FALSE)
```

## Arguments

- from_data:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).

- used:

  The covariance that the method used: `from_data`, or from
  [`.stated_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-stated_zero_covariance.md)
  or
  [`.model_covariance()`](https://data-wise.github.io/probmed/dev/reference/model-covariance.md).

## Details

- `"mbco"` assumes uncorrelated residuals. It warns when P_med with the
  correlation differs by more than 0.01, and when its interval is
  probably too narrow.

- A covariance stated as 0 is used. One warning, for either reason:
  P_med with the observed correlation differs by more than 0.01 and the
  correlation is beyond chance
  ([`.zero_test()`](https://data-wise.github.io/probmed/dev/reference/model-covariance.md));
  or the interval uses the 0 and is probably too narrow. The second
  happens also where P_med does not move, as without an effect of the
  treatment. A 0 that the data cannot confirm gives its own short
  warning.

- Without any covariance (`ok` is `FALSE`) every method takes the
  residuals as uncorrelated and warns (GitHub \#247).

- The default method warns when it keeps the robust standard errors of
  an SEM, or a matrix that assumes an unstated 0.
