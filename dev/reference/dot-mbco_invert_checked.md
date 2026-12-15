# Likelihood-ratio inversion for the parallel MBCO interval, with failure handling.

Walks outward from `est` in steps of `step` until `excess` (the LR
statistic minus the cutoff) turns positive, then refines the crossing
with `uniroot`. Unlike
[`.mbco_invert()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_invert.md),
an `NA` from `excess` (a failed constrained fit) is never read as a
rejection: that endpoint is `NA` with status `"profile_failure"`. A
refined root is accepted only when the statistic is a sign change across
it and `|excess(root)|` is at most half of the smaller neighbor value
(`"root_check_failed"` otherwise), so a jump discontinuity or an
endpoint set by the optimizer instead of the likelihood ratio cannot
pass. When any endpoint fails both bounds are `NA`. An endpoint at the
domain edge has status `"truncated"`.

## Usage

``` r
.mbco_invert_checked(est, excess, domain, step, check_tol = 0.01)
```

## Value

A list with `bounds` (named `lower`, `upper`), `endpoint_status`,
`status` (`"ok"`, `"truncated"` or `"failed"`) and `verified`.
