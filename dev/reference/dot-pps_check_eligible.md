# Eligibility checks (spec "Eligibility"); errors before any computation

Returns, invisibly, the refit agreement status of
[`.refit_agreement()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md):
`TRUE` (an unweighted refit of the design
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
uses reproduces the extract) or `NA` (cannot be checked; the analysis
runs unverified).

## Usage

``` r
.pps_check_eligible(extract)
```
