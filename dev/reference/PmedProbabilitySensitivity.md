# Result class for probability-of-mediated-shift sensitivity

S7 class returned by
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md).
It holds the scenario grid, the reference value, the stored threshold
and contrast, closed-form crossings, attainable and evaluated ranges,
and diagnostics. Results are scenario analyses, not identified
estimates.

## Usage

``` r
PmedProbabilitySensitivity(
  scenarios = data.frame(),
  reference = list(),
  threshold = 0.5,
  contrast = list(),
  crossings = data.frame(),
  range_attainable = list(),
  range_evaluated = list(),
  diagnostics = list(),
  method = character(0),
  held_arm = integer(0),
  outcome_order = character(0),
  call = NULL
)
```

## Arguments

- scenarios:

  Data frame of evaluated scenarios (`rho` or `rho_m`, `rho_y`; `p_med`;
  `degenerate`).

- reference:

  List: `closed_form` (value at independence) and `fit_estimate`
  (informational).

- threshold:

  Numeric: probability level used for crossings and plots.

- contrast:

  List: `Delta` (treatment contrast) and `mu` (`a * b * Delta`).

- crossings:

  Data frame of verified roots (`rho` or `rho_m`/`rho_y`, `in_grid`,
  `crosses`). `in_grid` means the root lies inside the evaluated `rho`
  range (Method 1) or inside the range of the supplied `rho_y` values
  (Method 2). Method 2 roots are solved at the supplied `rho_m` values
  only.

- range_attainable, range_evaluated:

  Lists with `lower`, `upper` and endpoint-inclusion flags.

- diagnostics:

  List: method-specific notes and flags.

- method:

  Character: `"residual_correlation"` or `"gaussian_cross_world"`.

- held_arm:

  Integer: `1L` holds treatment at `x_value`, `0L` at `x_ref`.

- outcome_order:

  Character: `"higher"` or `"lower"` is favorable.

- call:

  Call object: original call.
